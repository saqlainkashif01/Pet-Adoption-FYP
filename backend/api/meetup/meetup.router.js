const db = require('../../config/database').promise();
const { success, failure, isAdmin } = require('../common/response');
const upload = require('../middleware/upload');
const { checkToken } = require('../auth/token_validation');
const { checkAndAutoCompleteAdoption, evaluateMeetupStatus, recordCompletedAdoption, ensureMeetupVerificationColumns, finalizeAdoptionForMeetup, isPaymentVerifiedForMeetup } = require('./adoption.service');
const router = require("express").Router();

const VALID_VENUE_TYPES = ['vet_clinic', 'shelter', 'public_place', 'home_visit'];

// Safely ensure new two-party scheduling columns exist on MeetupRequest
(async function ensureMeetupColumns() {
  const columns = [
    ['venue_type', 'VARCHAR(64) NULL'],
    ['notes', 'TEXT NULL'],
    ['reschedule_note', 'TEXT NULL'],
    ['proposed_time', 'DATETIME NULL'],
  ];
  for (const [col, def] of columns) {
    try {
      const [rows] = await db.query(
        `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
         WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'MeetupRequest' AND COLUMN_NAME = ?`,
        [col]
      );
      if (!rows.length) {
        await db.query(`ALTER TABLE MeetupRequest ADD COLUMN ${col} ${def}`);
      }
    } catch (_) {
      // Ignore if table doesn't exist yet or column already added concurrently
    }
  }

  // Safely ensure composite index on (pet_id, donor_id, adopter_id) for fast uniqueness lookups
  try {
    const [idxRows] = await db.query(
      `SELECT INDEX_NAME FROM INFORMATION_SCHEMA.STATISTICS
       WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'MeetupRequest'
         AND INDEX_NAME = 'idx_meetup_pet_donor_adopter'`
    );
    if (!idxRows.length) {
      await db.query(
        `CREATE INDEX idx_meetup_pet_donor_adopter ON MeetupRequest (pet_id, donor_id, adopter_id)`
      );
    }
  } catch (_) {
    // Ignore if table doesn't exist yet or index already created concurrently
  }
})();

router.use(checkToken);
const meetupSelect = `SELECT m.*, m.location AS location_name, m.location AS address, donor.name AS donor_name, adopter.name AS adopter_name,
  donor.email AS donor_email, adopter.email AS adopter_email, adopter.role AS adopter_role,
  COALESCE(adopter.trust_status, 'trusted') AS adopter_trust_status,
  p.name AS pet_name, p.image_url AS pet_image,
  p.status AS pet_status, p.is_adopted AS pet_is_adopted,
  COALESCE(
    p.adopted_by,
    (SELECT ad.adopter_id FROM adoptions ad WHERE ad.pet_id = p.pet_id ORDER BY ad.adoption_id DESC LIMIT 1),
    (SELECT a.adopter_id FROM adoption_applications a WHERE a.pet_id = p.pet_id AND LOWER(a.status) = 'completed' ORDER BY a.application_id DESC LIMIT 1)
  ) AS adopted_by_user_id,
  p.is_free AS pet_is_free, p.adoption_fee_pkr AS pet_adoption_fee_pkr,
  CASE WHEN (p.is_free = 1 OR COALESCE(p.adoption_fee_pkr, 0) <= 0) AND COALESCE(m.payment_status, mv.payment_status, 'Pending') IN ('Pending', 'Not Paid', '') THEN 'waived' ELSE COALESCE(m.payment_status, mv.payment_status, 'Pending') END AS payment_status,
  COALESCE(m.payment_amount, mv.payment_amount, 0) AS payment_amount,
  COALESCE(mv.adopter_verification_status, m.add_verification, 'Pending') AS adopter_verification_status,
  mv.payment_id, mv.application_id, mv.verification_id,
  uv.verification_status AS adopter_user_verification_status
  FROM MeetupRequest m LEFT JOIN users donor ON donor.user_id=m.donor_id
  LEFT JOIN users adopter ON adopter.user_id=m.adopter_id LEFT JOIN pets p ON p.pet_id=m.pet_id
  LEFT JOIN meetup_verifications mv ON mv.meetup_id=m.meetup_id
  LEFT JOIN user_verifications uv ON uv.user_id=m.adopter_id`;
const participant = (req,row) => isAdmin(req) || [row.donor_id,row.adopter_id].map(String).includes(String(req.user.id));
async function find(req,res,id) {
  const [rows] = await db.query(meetupSelect+' WHERE m.meetup_id=?',[id]);
  if (!rows.length) { failure(res,404,'Meetup not found'); return null; }
  if (!participant(req,rows[0])) { failure(res,403,'This meetup is private'); return null; }
  return rows[0];
}
async function ensureMeetupVerificationRow(meetupId, { isFree, feePkr = 0, applicationId = null } = {}) {
  try {
    const payStatus = isFree ? 'waived' : 'Pending';
    const payAmount = isFree ? 0 : Math.max(0, Math.trunc(Number(feePkr || 0)));
    await db.query(
      `INSERT INTO meetup_verifications (meetup_id, adopter_verification_status, payment_status, payment_amount, application_id)
       VALUES (?, 'Pending', ?, ?, ?)
       ON DUPLICATE KEY UPDATE
         application_id = COALESCE(application_id, VALUES(application_id)),
         payment_status = IF(VALUES(payment_status) = 'waived', 'waived', COALESCE(payment_status, VALUES(payment_status))),
         payment_amount = IF(VALUES(payment_status) = 'waived', 0, IF(COALESCE(payment_amount, 0) > 0, payment_amount, VALUES(payment_amount)))`,
      [meetupId, payStatus, payAmount, applicationId ?? null]
    );
  } catch (_) {}
}

router.post('/',async (req,res) => {
  const body = req.body;
  const [pets] = await db.query('SELECT * FROM pets WHERE pet_id=?',[body.pet_id]);
  if (!pets.length) return failure(res,404,'Pet not found');
  const pet = pets[0];
  const donor = pet.owner_id ?? pet.user_id ?? pet.donor_id;
  const isPetOwner = String(donor) === String(req.user.id);

  const adopter = body.adopter_id;
  if (adopter == null || String(adopter).trim() === '') {
    return failure(res, 400, 'Please select an approved adopter');
  }
  if (!isAdmin(req) && String(req.user.id) === String(adopter)) {
    return failure(res, 403, "Only the pet's listing owner can schedule a meetup.");
  }

  // Application-Gated Two-Party Scheduling: only the pet's listing owner (or admin) can initiate a meetup
  if (!isAdmin(req) && !isPetOwner) {
    return failure(res, 403, "Only the pet's listing owner can schedule a meetup.");
  }
  if (body.donor_id != null && String(body.donor_id) !== String(donor)) {
    return failure(res, 400, 'Donor must own the pet');
  }
  if (String(adopter) === String(donor)) {
    return failure(res, 400, 'Cannot schedule a meetup with yourself');
  }

  // Enforce Approved-Application Prerequisite
  const [approvedApps] = await db.query(
    `SELECT * FROM adoption_applications
     WHERE pet_id = ? AND adopter_id = ? AND LOWER(status) = 'approved'
     ORDER BY application_id DESC LIMIT 1`,
    [body.pet_id, adopter]
  );
  if (!approvedApps.length) {
    return failure(res, 403, "A meetup can only be scheduled after approving the adopter's application.");
  }

  // Enforce unique meetup per (pet_id, donor_id, adopter_id) triplet
  const [existingMeetups] = await db.query(
    `SELECT meetup_id FROM MeetupRequest
     WHERE pet_id = ? AND donor_id = ? AND adopter_id = ?
       AND LOWER(COALESCE(status, 'proposed')) NOT IN ('declined', 'cancelled')
     LIMIT 1`,
    [body.pet_id, donor, adopter]
  );
  if (existingMeetups.length) {
    return res.status(409).json({
      success: false,
      message: 'A meetup already exists for this adopter, donor, and pet. Please update or reschedule the existing meetup.',
      existingMeetupId: existingMeetups[0].meetup_id,
    });
  }

  if (!isAdmin(req) && (pet.is_approved !== 'Approved' || !pet.is_live)) return failure(res,400,'This pet is not available for meetups');
  const [adopters] = await db.query(
    `SELECT u.user_id, u.role, u.verification_status, uv.verification_status AS kyc_status,
            u.trust_status, u.is_adoption_restricted
     FROM users u
     LEFT JOIN user_verifications uv ON uv.user_id = u.user_id
     WHERE u.user_id=? AND LOWER(u.role) IN ('adopter','donor','ngo')`,
    [adopter]
  );
  if (!adopters.length || String(adopter) === String(donor)) return failure(res,400,'Choose a valid adopter');
  if (!isAdmin(req)) {
    const { attachAdopterTrustSummaries } = require('../common/adopter_trust');
    const [adopterSummary] = await attachAdopterTrustSummaries(db, [adopters[0]], 'user_id');
    if (adopterSummary.trust_tier === 'restricted_30d' || adopterSummary.trust_tier === 'less_trusted_7d') {
      return failure(
        res,
        403,
        adopterSummary.trust_tier === 'restricted_30d'
          ? 'Adoption requests are restricted due to a post-adoption check-in overdue by 30+ days.'
          : 'Adoption requests are restricted because this account is marked Less Trusted due to a post-adoption check-in overdue by 7+ days.'
      );
    }
  }
  if (pet.status !== 'available' || String(pet.status).toLowerCase() === 'adopted' || pet.is_adopted) {
    return failure(res, 409, 'This pet is already adopted and no longer available');
  }
  if (!isAdmin(req)) {
    const [donorVerifications] = await db.query(
      'SELECT verification_status FROM user_verifications WHERE user_id=? LIMIT 1',
      [donor]
    );
    let donorStatus = (donorVerifications[0]?.verification_status || '').trim().toLowerCase();
    if (!['approved', 'verified', 'valid', 'done'].includes(donorStatus)) {
      const [u] = await db.query('SELECT verification_status FROM users WHERE user_id=? LIMIT 1', [donor]);
      if (u.length && u[0].verification_status) {
        donorStatus = u[0].verification_status.trim().toLowerCase();
      }
    }
    const isDonorVerified = ['approved', 'verified', 'valid', 'done'].includes(donorStatus);
    if (!isDonorVerified) {
      return failure(res, 403, 'Donor identity must be verified before scheduling a meetup');
    }
  }

  const rawTime = body.scheduled_time ?? body.time;
  if (typeof body.location !== 'string' || !body.location.trim() || body.location.length > 255 || !rawTime || !Number.isFinite(Date.parse(rawTime))) {
    return failure(res,400,'Enter a location and valid meetup time');
  }
  const scheduledDate = new Date(rawTime);
  if (scheduledDate.getTime() <= Date.now()) {
    return failure(res, 400, 'Meetup date and time must be in the future.');
  }

  const venueType = body.venue_type != null && String(body.venue_type).trim() !== ''
    ? String(body.venue_type).trim().toLowerCase()
    : null;
  if (venueType != null && !VALID_VENUE_TYPES.includes(venueType)) {
    return failure(res, 400, 'Choose a valid venue type (vet_clinic, shelter, public_place, home_visit)');
  }
  const notes = typeof body.notes === 'string' && body.notes.trim() ? body.notes.trim().slice(0, 2000) : null;

  const verification = body.add_verification || 'Pending';
  if (!['Pending','Applied'].includes(verification)) return failure(res,400,'Choose Pending or Applied for verification');
  const latitude = body.latitude === '' || body.latitude == null ? null : Number(body.latitude);
  const longitude = body.longitude === '' || body.longitude == null ? null : Number(body.longitude);
  if ((latitude != null && (!Number.isFinite(latitude) || Math.abs(latitude)>90)) || (longitude != null && (!Number.isFinite(longitude) || Math.abs(longitude)>180))) return failure(res,400,'Invalid meetup coordinates');

  // Donor/NGO confirms on creation; Adopter must respond to confirm
  const isDonorAccepted = true;
  const isAdopterAccepted = false;
  const initialStatus = 'proposed';

  const isFreePet = Number(pet.is_free) === 1 || pet.is_free === true || Number(pet.adoption_fee_pkr || 0) <= 0;
  const petFeePkr = isFreePet ? 0 : Math.max(0, Math.trunc(Number(pet.adoption_fee_pkr || 0)));
  const [result] = await db.query(
    'INSERT INTO MeetupRequest (pet_id,donor_id,adopter_id,location,time,latitude,longitude,add_verification,is_accepted_by_donor,is_accepted_by_adopter,status,venue_type,notes,payment_status,payment_amount) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
    [body.pet_id,donor,adopter,body.location.trim(),scheduledDate,latitude,longitude,verification,isDonorAccepted,isAdopterAccepted,initialStatus,venueType,notes,isFreePet ? 'waived' : 'Pending',petFeePkr]
  );
  await ensureMeetupVerificationRow(result.insertId, {
    isFree: isFreePet,
    feePkr: petFeePkr,
    applicationId: approvedApps[0]?.application_id ?? null,
  });

  // Dispatch cross-role notifications
  try {
    const { sendNotification, notifyAdmins } = require('../notification/notification.service');

    // Notify Adopter of Meetup Invite
    sendNotification({
      userId: adopter,
      targetRole: 'adopter',
      title: 'New Meetup Invite',
      message: `A meetup for ${pet.name || 'pet'} has been proposed at ${body.location.trim()} for ${scheduledDate.toLocaleDateString()}. Please accept, request a new time, or decline.`,
      type: 'meetup',
      referenceId: result.insertId
    }).catch(() => {});

    // Notify Admins
    notifyAdmins({
      title: 'New Meetup Proposed',
      message: `Meetup #${result.insertId} proposed for pet "${pet.name || 'Pet'}" between user #${donor} and user #${adopter}.`,
      type: 'meetup',
      referenceId: result.insertId
    }).catch(() => {});
  } catch (_) {}

  const [rows] = await db.query(meetupSelect+' WHERE m.meetup_id=?',[result.insertId]);
  return success(res,rows[0],201);
});
router.post('/upload', upload.fields([{ name: 'proof_pic', maxCount: 1 }, { name: 'adopter_id_front', maxCount: 1 }, { name: 'adopter_id_back', maxCount: 1 }]), async (req, res) => {
  const [meetups] = await db.query('SELECT * FROM MeetupRequest WHERE meetup_id=?', [req.body.meetup_id]);
  if (!meetups.length) return failure(res, 404, 'Meetup not found');
  if (!isAdmin(req) && ![meetups[0].donor_id, meetups[0].adopter_id].map(String).includes(String(req.user.id))) return failure(res, 403, 'This meetup is private');
  const data = {};
  for (const [field, column] of [['proof_pic','proof_pic_url'], ['adopter_id_front','adopter_id_front_url'], ['adopter_id_back','adopter_id_back_url']]) {
    if (req.files?.[field]?.[0]) data[column] = `/uploads/${req.files[field][0].filename}`;
  }
  if (!Object.keys(data).length) return failure(res, 400, 'Choose proof images to upload');
  if (!isAdmin(req)) data.approval = 'Pending';
  const [existing] = await db.query('SELECT secure_meetup_id FROM SecureMeetup WHERE meetup_id=? LIMIT 1', [req.body.meetup_id]);
  if (existing.length) await db.query('UPDATE SecureMeetup SET ? WHERE secure_meetup_id=?', [data, existing[0].secure_meetup_id]);
  else await db.query('INSERT INTO SecureMeetup SET ?', { ...data, meetup_id: req.body.meetup_id, submitted_by: req.user.id });
  const [rows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=? LIMIT 1', [req.body.meetup_id]);
  return success(res, rows[0]);
});
async function syncAndPresentMeetupRows(rows) {
  if (!Array.isArray(rows) || !rows.length) return rows;
  const candidateIds = rows
    .filter((r) => String(r.status || '').trim().toLowerCase() !== 'completed' && r.meetup_id)
    .map((r) => r.meetup_id);
  if (!candidateIds.length) return rows;

  try {
    const [secRows] = await db.query(
      'SELECT meetup_id, donor_confirmed, adopter_confirmed, approval FROM SecureMeetup WHERE meetup_id IN (?) ORDER BY secure_meetup_id DESC',
      [candidateIds]
    );
    const secByMeetup = new Map();
    for (const s of secRows) {
      if (!secByMeetup.has(String(s.meetup_id))) {
        secByMeetup.set(String(s.meetup_id), s);
      }
    }
    for (const r of rows) {
      if (String(r.status || '').trim().toLowerCase() === 'completed') continue;
      const sec = secByMeetup.get(String(r.meetup_id));
      const secConfirmed = Boolean(sec) &&
        ((Boolean(sec.donor_confirmed) && Boolean(sec.adopter_confirmed)) ||
          String(sec.approval || '').trim().toLowerCase() === 'approved');
      if (!secConfirmed) continue;
      const payCheck = await isPaymentVerifiedForMeetup(r.meetup_id, r);
      if (payCheck.isFreePet || payCheck.paymentApproved) {
        await finalizeAdoptionForMeetup(r.meetup_id, r);
        r.status = 'completed';
        r.pet_status = 'Adopted';
        r.pet_is_adopted = 1;
        r.adopter_verification_status = 'Approved';
      }
    }
  } catch (_) {}
  return rows;
}

router.get('/between/:user_id/:receiver_id', async (req, res) => {
  if (!isAdmin(req) && ![req.params.user_id, req.params.receiver_id].includes(String(req.user.id))) return failure(res, 403, 'This conversation is private');
  const [rows] = await db.query(meetupSelect+' WHERE (m.donor_id=? AND m.adopter_id=?) OR (m.donor_id=? AND m.adopter_id=?) ORDER BY m.meetup_id DESC', [req.params.user_id, req.params.receiver_id, req.params.receiver_id, req.params.user_id]);
  return success(res, await syncAndPresentMeetupRows(rows));
});
router.get('/', async (req,res) => {
  const [rows] = await db.query(meetupSelect + (isAdmin(req) ? '' : ' WHERE m.donor_id=? OR m.adopter_id=?')+' ORDER BY m.meetup_id DESC',isAdmin(req) ? [] : [req.user.id,req.user.id]);
  return success(res, await syncAndPresentMeetupRows(rows));
});
router.get('/user/:user_id',async (req,res) => {
  if (!isAdmin(req) && String(req.user.id) !== req.params.user_id) return failure(res,403,'These meetups are private');
  const [rows] = await db.query(meetupSelect+' WHERE m.donor_id=? OR m.adopter_id=? ORDER BY m.meetup_id DESC',[req.params.user_id,req.params.user_id]);
  return success(res, await syncAndPresentMeetupRows(rows));
});
router.get('/pet/:pet_id',async (req,res) => {
  const [rows] = await db.query(meetupSelect+' WHERE m.pet_id=? ORDER BY m.meetup_id DESC',[req.params.pet_id]);
  return success(res, await syncAndPresentMeetupRows(rows.filter(row => participant(req,row))));
});
router.get('/:meetup_id',async (req,res) => {
  const row = await find(req,res,req.params.meetup_id);
  if (row) {
    await syncAndPresentMeetupRows([row]);
    return success(res,[row]);
  }
});
async function update(req, res) {
  const meetupId = req.params.meetup_id || req.params.id || req.body?.meetup_id;
  if (!meetupId) return failure(res, 400, 'Meetup ID is required');
  const row = await find(req, res, meetupId);
  if (!row) return;

  for (const key of ['pet_id', 'donor_id', 'adopter_id']) {
    if (req.body[key] != null && String(req.body[key]) !== String(row[key])) {
      return failure(res, 400, 'Meetup participants and pet cannot be changed');
    }
  }

  // Support payload field aliases:
  // 1. time / date
  if (req.body.date !== undefined && req.body.time === undefined) {
    req.body.time = req.body.date;
  }

  // 2. accepted_by_donor / is_accepted_by_donor
  if (req.body.accepted_by_donor !== undefined && req.body.is_accepted_by_donor === undefined) {
    req.body.is_accepted_by_donor = req.body.accepted_by_donor;
  }

  // 3. accepted_by_adopter / is_accepted_by_adopter
  if (req.body.accepted_by_adopter !== undefined && req.body.is_accepted_by_adopter === undefined) {
    req.body.is_accepted_by_adopter = req.body.accepted_by_adopter;
  }

  // 4. verification status aliases
  if (req.body.verification_status !== undefined && req.body.add_verification === undefined) {
    req.body.add_verification = req.body.verification_status;
  } else if (req.body.verification !== undefined && req.body.add_verification === undefined) {
    req.body.add_verification = req.body.verification;
  }

  // Normalize acceptance boolean/truthy values
  for (const key of ['is_accepted_by_donor', 'is_accepted_by_adopter']) {
    if (req.body[key] !== undefined) {
      if (typeof req.body[key] === 'string') {
        const lower = req.body[key].toLowerCase().trim();
        if (['true', '1'].includes(lower)) req.body[key] = true;
        else if (['false', '0'].includes(lower)) req.body[key] = false;
      } else if (req.body[key] === 1) {
        req.body[key] = true;
      } else if (req.body[key] === 0) {
        req.body[key] = false;
      }
    }
  }

  // Normalize verification status if provided
  if (req.body.add_verification != null) {
    const raw = String(req.body.add_verification).trim();
    const titleCased = raw.charAt(0).toUpperCase() + raw.slice(1).toLowerCase();
    const validStatuses = ['Pending', 'Applied', 'Accepted', 'Rejected', 'Approved', 'Valid'];
    if (validStatuses.includes(titleCased)) {
      req.body.add_verification = titleCased;
    } else {
      req.body.add_verification = raw.slice(0, 20);
    }
  }

  const allowed = ['location', 'time', 'latitude', 'longitude', 'add_verification', 'venue_type', 'notes'];
  if (isAdmin(req)) allowed.push('payment_status', 'payment_amount');

  for (const [key, owner] of [['is_accepted_by_donor', row.donor_id], ['is_accepted_by_adopter', row.adopter_id]]) {
    if (req.body[key] !== undefined && !isAdmin(req) && String(owner) !== String(req.user.id) && Boolean(req.body[key]) !== Boolean(row[key])) {
      return failure(res, 403, 'You can only confirm your own acceptance');
    }
    if (isAdmin(req) || String(owner) === String(req.user.id)) {
      allowed.push(key);
    }
  }

  const keys = allowed.filter(key => req.body[key] !== undefined);
  if (!keys.length) return failure(res, 400, 'No changes supplied');

  if (keys.includes('location') && (typeof req.body.location !== 'string' || !req.body.location.trim() || req.body.location.length > 255)) {
    return failure(res, 400, 'Enter a valid location');
  }

  if (keys.includes('time')) {
    const parsedTime = Date.parse(req.body.time);
    if (!Number.isFinite(parsedTime) && !(req.body.time instanceof Date && !isNaN(req.body.time.getTime()))) {
      return failure(res, 400, 'Enter a valid meetup time');
    }
    if (new Date(req.body.time).getTime() <= Date.now()) {
      return failure(res, 400, 'Meetup date and time must be in the future.');
    }
  }

  if (keys.includes('venue_type') && req.body.venue_type != null && String(req.body.venue_type).trim() !== '') {
    const vt = String(req.body.venue_type).trim().toLowerCase();
    if (!VALID_VENUE_TYPES.includes(vt)) {
      return failure(res, 400, 'Choose a valid venue type (vet_clinic, shelter, public_place, home_visit)');
    }
    req.body.venue_type = vt;
  }

  for (const key of keys.filter(key => key.startsWith('is_'))) {
    if (![true, false, 0, 1].includes(req.body[key])) {
      return failure(res, 400, 'Invalid acceptance value');
    }
  }

  for (const [key, limit] of [['latitude', 90], ['longitude', 180]]) {
    if (req.body[key] != null && req.body[key] !== '' && (!Number.isFinite(Number(req.body[key])) || Math.abs(Number(req.body[key])) > limit)) {
      return failure(res, 400, 'Invalid meetup coordinates');
    }
  }

  for (const key of ['latitude', 'longitude']) {
    if (req.body[key] === '') req.body[key] = null;
  }

  const data = Object.fromEntries(keys.map(key => [key, key === 'time' ? new Date(req.body[key]) : (key === 'location' ? req.body.location.trim() : req.body[key])]));

  // Rescheduling requires the other participant to confirm the revised arrangement.
  const locationChanged = data.location !== undefined && data.location !== row.location;
  const timeChanged = data.time !== undefined && data.time.getTime() !== new Date(row.time).getTime();
  if (locationChanged || timeChanged) {
    if (String(row.donor_id) === String(req.user.id)) {
      data.is_accepted_by_donor = true;
      data.is_accepted_by_adopter = false;
      data.status = 'proposed';
      data.proposed_time = null;
      data.reschedule_note = null;
    } else if (String(row.adopter_id) === String(req.user.id)) {
      if (req.body.is_accepted_by_donor === undefined) data.is_accepted_by_donor = false;
    } else if (!isAdmin(req)) {
      if (req.body.is_accepted_by_donor === undefined) data.is_accepted_by_donor = false;
      if (req.body.is_accepted_by_adopter === undefined) data.is_accepted_by_adopter = false;
    }
  } else {
    const nextDonorAccepted = data.is_accepted_by_donor !== undefined ? Boolean(data.is_accepted_by_donor) : Boolean(row.is_accepted_by_donor);
    const nextAdopterAccepted = data.is_accepted_by_adopter !== undefined ? Boolean(data.is_accepted_by_adopter) : Boolean(row.is_accepted_by_adopter);
    const currentStatus = String(row.status || 'proposed').trim().toLowerCase();
    if (nextDonorAccepted && nextAdopterAccepted && ['proposed', 'reschedule_requested', ''].includes(currentStatus)) {
      data.status = 'scheduled';
    }
  }

  const isFreePetRow = Number(row.pet_is_free) === 1 || row.pet_is_free === true || Number(row.pet_adoption_fee_pkr || 0) <= 0;
  if (isFreePetRow) {
    data.payment_status = 'waived';
    data.payment_amount = 0;
  }

  await db.query('UPDATE MeetupRequest SET ? WHERE meetup_id=?', [data, row.meetup_id]);
  await ensureMeetupVerificationRow(row.meetup_id, {
    isFree: isFreePetRow,
    feePkr: isFreePetRow ? 0 : Number(row.pet_adoption_fee_pkr || 0),
    applicationId: row.application_id ?? null,
  });

  // Notify other participant and admins on changes
  try {
    const { sendNotification, notifyAdmins } = require('../notification/notification.service');
    const otherUserId = String(row.donor_id) === String(req.user.id) ? row.adopter_id : row.donor_id;
    const otherUserRole = String(row.donor_id) === String(req.user.id) ? 'adopter' : 'donor';

    if (locationChanged || timeChanged) {
      sendNotification({
        userId: otherUserId,
        targetRole: otherUserRole,
        title: 'Meetup Rescheduled',
        message: `The meetup arrangement was updated to ${data.location || row.location} on ${new Date(data.time || row.time).toLocaleDateString()}. Please confirm.`,
        type: 'meetup',
        referenceId: row.meetup_id
      }).catch(() => {});

      notifyAdmins({
        title: 'Meetup Rescheduled',
        message: `Meetup #${row.meetup_id} was rescheduled to ${data.location || row.location}.`,
        type: 'meetup',
        referenceId: row.meetup_id
      }).catch(() => {});
    }

    if (data.is_accepted_by_donor === true || data.is_accepted_by_donor === 1) {
      sendNotification({
        userId: row.adopter_id,
        targetRole: 'adopter',
        title: 'Adoption Request Approved',
        message: 'The donor approved your meetup & adoption request!',
        type: 'adoption',
        referenceId: row.meetup_id
      }).catch(() => {});
    } else if (data.is_accepted_by_adopter === true || data.is_accepted_by_adopter === 1) {
      sendNotification({
        userId: row.donor_id,
        targetRole: 'donor',
        title: 'Meetup Confirmed',
        message: 'The adopter confirmed the meetup arrangement.',
        type: 'meetup',
        referenceId: row.meetup_id
      }).catch(() => {});
    } else if (data.status === 'rejected' || data.is_accepted_by_donor === false || data.is_accepted_by_donor === -1) {
      sendNotification({
        userId: row.adopter_id,
        targetRole: 'adopter',
        title: 'Adoption Request Rejected',
        message: 'Your meetup / adoption request was not accepted.',
        type: 'adoption',
        referenceId: row.meetup_id
      }).catch(() => {});
    }
  } catch (_) {}

  if (data.payment_status != null) {
    try {
      await checkAndAutoCompleteAdoption(row.meetup_id);
    } catch (_) {}
  }

  const [updatedRows] = await db.query(meetupSelect + ' WHERE m.meetup_id=?', [row.meetup_id]);
  return success(res, updatedRows[0] || { ...row, ...data });
}

router.post(['/:meetup_id/complete', '/complete/:meetup_id', '/complete'], async (req, res) => {
  const meetupId = req.params.meetup_id || req.body?.meetup_id;
  if (!meetupId) return failure(res, 400, 'Meetup ID is required');
  const [meetups] = await db.query(meetupSelect + ' WHERE m.meetup_id=?', [meetupId]);
  if (!meetups.length) return failure(res, 404, 'Meetup not found');
  const meetup = meetups[0];
  if (!isAdmin(req) && String(meetup.donor_id) !== String(req.user.id)) {
    return failure(res, 403, 'Only the donor or administrator can mark the adoption as completed');
  }

  const evalResult = await evaluateMeetupStatus(meetupId);
  if (!evalResult) return failure(res, 404, 'Meetup details unavailable');

  const nonPaymentReady =
    evalResult.applicationApproved &&
    evalResult.cnicVerified &&
    (evalResult.mutualAccepted || evalResult.handoverConfirmed);

  if (!nonPaymentReady && !isAdmin(req)) {
    const manualPending = [];
    if (!evalResult.applicationApproved) manualPending.push('Adoption application review');
    if (!evalResult.cnicVerified) manualPending.push('Adopter identity (CNIC) verification');
    if (!evalResult.paymentApproved) manualPending.push('Payment confirmation');
    if (!evalResult.mutualAccepted && !evalResult.handoverConfirmed) {
      manualPending.push('Mutual meetup confirmation or handover verification proof');
    }
    return failure(
      res,
      400,
      `Cannot mark as adopted yet. Pending verifications: ${manualPending.join(', ')}`
    );
  }

  // Stage 3: Non-admin (donor) confirms handover -> Handover Verification becomes Done, Admin Verification stays Pending.
  // Stage 4: Only Admin approval can finalize pets.status = 'Adopted'.
  if (!isAdmin(req)) {
    await ensureMeetupVerificationColumns(db);
    try {
      await db.query(
        "INSERT INTO meetup_verifications (meetup_id, adopter_verification_status, admin_verification_status) VALUES (?, 'Approved', 'Pending') ON DUPLICATE KEY UPDATE adopter_verification_status = 'Approved'",
        [meetupId]
      );
    } catch (_) {}
    const [updatedRows] = await db.query(meetupSelect + ' WHERE m.meetup_id=?', [meetupId]);
    return success(res, {
      meetup: updatedRows[0],
      meetup_id: meetupId,
      pet_id: meetup.pet_id,
      status: updatedRows[0]?.status || meetup.status,
      pet_status: updatedRows[0]?.pet_status || meetup.pet_status,
      handover_completed: true,
      awaiting_admin: true,
      awaiting_payment: !evalResult.isFreePet && !evalResult.paymentApproved,
      message: 'Handover confirmed! Waiting for Admin Verification to finalize adoption.',
    });
  }

  // Strict payment gate for paid care-fee adoptions (fee > 0):
  // Never transition pets.status = 'Adopted', adoption_applications.status = 'Completed',
  // or insert into adoptions until payment is confirmed.
  if (!evalResult.isFreePet && !evalResult.paymentApproved) {
    await ensureMeetupVerificationColumns(db);
    try {
      await db.query(
        "INSERT INTO meetup_verifications (meetup_id, adopter_verification_status, admin_verification_status) VALUES (?, 'Approved', 'Pending') ON DUPLICATE KEY UPDATE adopter_verification_status = 'Approved'",
        [meetupId]
      );
    } catch (_) {}
    const [updatedRows] = await db.query(meetupSelect + ' WHERE m.meetup_id=?', [meetupId]);
    return success(res, {
      meetup: updatedRows[0],
      meetup_id: meetupId,
      pet_id: meetup.pet_id,
      status: updatedRows[0]?.status || meetup.status,
      pet_status: updatedRows[0]?.pet_status || meetup.pet_status,
      handover_completed: true,
      awaiting_payment: true,
      message: 'Handover verification is done, but payment confirmation is still required before marking the pet as Adopted.',
    });
  }

  await ensureMeetupVerificationColumns(db);
  try {
    await db.query(
      "INSERT INTO meetup_verifications (meetup_id, adopter_verification_status, admin_verification_status) VALUES (?, 'Approved', 'Approved') ON DUPLICATE KEY UPDATE adopter_verification_status = 'Approved', admin_verification_status = 'Approved'",
      [meetupId]
    );
  } catch (_) {}

  if (evalResult.isFreePet) {
    await db.query("UPDATE MeetupRequest SET status = 'completed', payment_status = 'waived', payment_amount = 0 WHERE meetup_id = ?", [meetupId]);
    try {
      await db.query(
        "INSERT INTO meetup_verifications (meetup_id, payment_status, payment_amount) VALUES (?, 'waived', 0) ON DUPLICATE KEY UPDATE payment_status = 'waived', payment_amount = 0",
        [meetupId]
      );
    } catch (_) {}
  } else {
    await db.query("UPDATE MeetupRequest SET status = 'completed' WHERE meetup_id = ?", [meetupId]);
  }
  if (meetup.pet_id) {
    await db.query(
      "UPDATE pets SET status = 'Adopted', is_adopted = 1, adopted_by = ? WHERE pet_id = ?",
      [meetup.adopter_id, meetup.pet_id]
    );
    try {
      await db.query(
        "UPDATE adoption_applications SET status = 'Completed' WHERE pet_id = ? AND adopter_id = ?",
        [meetup.pet_id, meetup.adopter_id]
      );
    } catch (_) {}
    await recordCompletedAdoption(db, meetup, evalResult.applicationId);
    try {
      const { scheduleAdoptionCheckups } = require('../../routes/welfareRoutes');
      await scheduleAdoptionCheckups(meetupId, meetup.pet_id, meetup.adopter_id);
    } catch (err) {
      // Non-blocking
    }
  }

  const [updatedRows] = await db.query(meetupSelect + ' WHERE m.meetup_id=?', [meetupId]);
  return success(res, {
    meetup: updatedRows[0],
    meetup_id: meetupId,
    pet_id: meetup.pet_id,
    status: 'completed',
    pet_status: 'Adopted',
    message: `Adoption confirmed successfully! ${meetup.pet_name || 'Pet'} is now marked as Adopted.`,
  });
});

router.patch('/:id/respond', async (req, res) => {
  const meetupId = req.params.id;
  const row = await find(req, res, meetupId);
  if (!row) return;

  const action = String(req.body.action || '').trim().toLowerCase();
  if (!['accept', 'reschedule', 'decline', 'approve_reschedule'].includes(action)) {
    return failure(res, 400, "Action must be 'accept', 'reschedule', 'decline', or 'approve_reschedule'");
  }

  const isAdopter = String(row.adopter_id) === String(req.user.id);
  const isDonor = String(row.donor_id) === String(req.user.id);
  const isFreePetRow = Number(row.pet_is_free) === 1 || row.pet_is_free === true || Number(row.pet_adoption_fee_pkr || 0) <= 0;

  if (action === 'accept') {
    if (!isAdmin(req) && !isAdopter) {
      return failure(res, 403, 'Only the adopter can accept this meetup invite');
    }
    if (isFreePetRow) {
      await db.query(
        "UPDATE MeetupRequest SET is_accepted_by_adopter = 1, status = 'scheduled', payment_status = 'waived', payment_amount = 0 WHERE meetup_id = ?",
        [row.meetup_id]
      );
    } else {
      await db.query(
        "UPDATE MeetupRequest SET is_accepted_by_adopter = 1, status = 'scheduled' WHERE meetup_id = ?",
        [row.meetup_id]
      );
    }
    await ensureMeetupVerificationRow(row.meetup_id, {
      isFree: isFreePetRow,
      feePkr: isFreePetRow ? 0 : Number(row.pet_adoption_fee_pkr || 0),
      applicationId: row.application_id ?? null,
    });
    try {
      const { sendNotification } = require('../notification/notification.service');
      sendNotification({
        userId: row.donor_id,
        targetRole: 'donor',
        title: 'Meetup Confirmed',
        message: `${row.adopter_name || 'The adopter'} accepted the meetup for ${row.pet_name || 'your pet'}.`,
        type: 'meetup',
        referenceId: row.meetup_id,
      }).catch(() => {});
    } catch (_) {}
  } else if (action === 'reschedule') {
    if (!isAdmin(req) && !isAdopter) {
      return failure(res, 403, 'Only the adopter can request a reschedule');
    }
    const rawProposed = req.body.proposed_time ?? req.body.scheduled_time ?? req.body.time;
    if (!rawProposed || !Number.isFinite(Date.parse(rawProposed))) {
      return failure(res, 400, 'Enter a valid proposed date and time');
    }
    const proposedDate = new Date(rawProposed);
    if (proposedDate.getTime() <= Date.now()) {
      return failure(res, 400, 'Meetup date and time must be in the future.');
    }
    const rescheduleNote = typeof (req.body.reschedule_note ?? req.body.note ?? req.body.reason) === 'string'
      ? String(req.body.reschedule_note ?? req.body.note ?? req.body.reason).trim().slice(0, 1000)
      : null;
    await db.query(
      "UPDATE MeetupRequest SET proposed_time = ?, reschedule_note = ?, status = 'reschedule_requested', is_accepted_by_adopter = 0 WHERE meetup_id = ?",
      [proposedDate, rescheduleNote || null, row.meetup_id]
    );
    try {
      const { sendNotification } = require('../notification/notification.service');
      sendNotification({
        userId: row.donor_id,
        targetRole: 'donor',
        title: 'Meetup Reschedule Requested',
        message: `${row.adopter_name || 'The adopter'} requested a new meetup time (${proposedDate.toLocaleDateString()}) for ${row.pet_name || 'your pet'}.`,
        type: 'meetup',
        referenceId: row.meetup_id,
      }).catch(() => {});
    } catch (_) {}
  } else if (action === 'decline') {
    if (!isAdmin(req) && !isAdopter) {
      return failure(res, 403, 'Only the adopter can decline this meetup invite');
    }
    await db.query(
      "UPDATE MeetupRequest SET status = 'declined', is_accepted_by_adopter = 0 WHERE meetup_id = ?",
      [row.meetup_id]
    );
    try {
      const { sendNotification } = require('../notification/notification.service');
      sendNotification({
        userId: row.donor_id,
        targetRole: 'donor',
        title: 'Meetup Declined',
        message: `${row.adopter_name || 'The adopter'} declined the proposed meetup slot for ${row.pet_name || 'your pet'}. You can propose a new schedule.`,
        type: 'meetup',
        referenceId: row.meetup_id,
      }).catch(() => {});
    } catch (_) {}
  } else if (action === 'approve_reschedule') {
    if (!isAdmin(req) && !isDonor) {
      return failure(res, 403, 'Only the pet owner or NGO can approve the requested time');
    }
    const nextTime = row.proposed_time ? new Date(row.proposed_time) : (req.body.time ? new Date(req.body.time) : null);
    if (!nextTime || !Number.isFinite(nextTime.getTime()) || nextTime.getTime() <= Date.now()) {
      return failure(res, 400, 'Meetup date and time must be in the future.');
    }
    if (isFreePetRow) {
      await db.query(
        "UPDATE MeetupRequest SET time = ?, proposed_time = NULL, reschedule_note = NULL, is_accepted_by_donor = 1, is_accepted_by_adopter = 1, status = 'scheduled', payment_status = 'waived', payment_amount = 0 WHERE meetup_id = ?",
        [nextTime, row.meetup_id]
      );
    } else {
      await db.query(
        "UPDATE MeetupRequest SET time = ?, proposed_time = NULL, reschedule_note = NULL, is_accepted_by_donor = 1, is_accepted_by_adopter = 1, status = 'scheduled' WHERE meetup_id = ?",
        [nextTime, row.meetup_id]
      );
    }
    await ensureMeetupVerificationRow(row.meetup_id, {
      isFree: isFreePetRow,
      feePkr: isFreePetRow ? 0 : Number(row.pet_adoption_fee_pkr || 0),
      applicationId: row.application_id ?? null,
    });
    try {
      const { sendNotification } = require('../notification/notification.service');
      sendNotification({
        userId: row.adopter_id,
        targetRole: 'adopter',
        title: 'New Meetup Time Approved',
        message: `The donor approved your requested meetup time (${nextTime.toLocaleDateString()}) for ${row.pet_name || 'the pet'}.`,
        type: 'meetup',
        referenceId: row.meetup_id,
      }).catch(() => {});
    } catch (_) {}
  }

  if (data.payment_status != null) {
    try {
      await checkAndAutoCompleteAdoption(row.meetup_id);
    } catch (_) {}
  }

  const [updatedRows] = await db.query(meetupSelect + ' WHERE m.meetup_id=?', [row.meetup_id]);
  return success(res, updatedRows[0]);
});

router.put(['/', '/:meetup_id', '/:id'], update);
router.patch(['/', '/:meetup_id', '/:id'], update);
router.delete('/:meetup_id',async (req,res) => {
  const row = await find(req,res,req.params.meetup_id); if (!row) return;
  const [linked] = await db.query('SELECT payment_id FROM payments WHERE meetup_id=? LIMIT 1',[row.meetup_id]);
  if (linked.length) return failure(res,409,'A paid meetup cannot be deleted');
  const [requests]=await db.query('SELECT request_id FROM transfer_payment_requests WHERE meetup_id=? LIMIT 1',[row.meetup_id]);
  if(requests.length)return failure(res,409,'A meetup with a payment request cannot be deleted; retain its payment history');
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();
    for (const table of ['meetup_verifications','SecureMeetup','applications','payment_intents']) await connection.query(`DELETE FROM ${table} WHERE meetup_id=?`,[row.meetup_id]);
    await connection.query('DELETE FROM MeetupRequest WHERE meetup_id=?',[row.meetup_id]);
    await connection.commit();
  } catch (error) { await connection.rollback(); throw error; }
  finally { connection.release(); }
  return success(res,{ meetup_id: row.meetup_id });
});
module.exports = router;
