const db = require('../../config/database').promise();
const { success, failure, isAdmin } = require('../common/response');
const upload = require('../middleware/upload');
const { checkToken } = require('../auth/token_validation');
const { checkAndAutoCompleteAdoption, evaluateMeetupStatus } = require('./adoption.service');
const router = require("express").Router();
router.use(checkToken);
const meetupSelect = `SELECT m.*, m.location AS location_name, m.location AS address, donor.name AS donor_name, adopter.name AS adopter_name,
  donor.email AS donor_email, adopter.email AS adopter_email, p.name AS pet_name,
  p.status AS pet_status, p.is_adopted AS pet_is_adopted,
  p.is_free AS pet_is_free, p.adoption_fee_pkr AS pet_adoption_fee_pkr,
  CASE WHEN (p.is_free = 1 OR p.adoption_fee_pkr = 0) AND COALESCE(m.payment_status, mv.payment_status, 'Pending') IN ('Pending', 'Not Paid', '') THEN 'waived' ELSE COALESCE(m.payment_status, mv.payment_status, 'Pending') END AS payment_status,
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
router.post('/',async (req,res) => {
  const body = req.body;
  const [pets] = await db.query('SELECT * FROM pets WHERE pet_id=?',[body.pet_id]);
  if (!pets.length) return failure(res,404,'Pet not found');
  const pet = pets[0];
  const donor = pet.user_id || pet.donor_id;
  const isPetOwner = String(donor) === String(req.user.id);
  if (!isAdmin(req) && (isPetOwner || String(pet.user_id) === String(req.user.id)) && (body.adopter_id == null || String(body.adopter_id) === String(req.user.id))) {
    return failure(res, 400, 'Cannot request a meetup on your own pet listing');
  }
  const adopter = isAdmin(req) ? body.adopter_id : (isPetOwner && body.adopter_id != null ? body.adopter_id : req.user.id);
  if (!isAdmin(req) && ['donor'].includes(String(req.user.role).toLowerCase()) && !isPetOwner && body.adopter_id != null && String(body.adopter_id) !== String(req.user.id)) return failure(res,403,'Choose your own listing');
  if (body.donor_id != null && String(body.donor_id) !== String(donor)) return failure(res,400,'Donor must own the pet');
  if (!isPetOwner && body.adopter_id != null && String(body.adopter_id) !== String(req.user.id)) return failure(res,403,'You cannot request a meetup for another adopter');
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
  if (!await require('../preference/require-completed')(res, adopter)) return;
  if (pet.status !== 'available' || String(pet.status).toLowerCase() === 'adopted' || pet.is_adopted) {
    return failure(res, 409, 'This pet is already adopted and no longer available');
  }
  if (!isAdmin(req)) {
    const isDonorScheduling = isPetOwner || String(donor) === String(req.user.id) || ['donor', 'ngo'].includes(String(req.user.role).toLowerCase());
    if (isDonorScheduling) {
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
  }
  if (typeof body.location !== 'string' || !body.location.trim() || body.location.length > 255 || !body.time || !Number.isFinite(Date.parse(body.time))) return failure(res,400,'Enter a location and valid meetup time');
  const verification = body.add_verification || 'Pending';
  if (!['Pending','Applied'].includes(verification)) return failure(res,400,'Choose Pending or Applied for verification');
  const latitude = body.latitude === '' || body.latitude == null ? null : Number(body.latitude);
  const longitude = body.longitude === '' || body.longitude == null ? null : Number(body.longitude);
  if ((latitude != null && (!Number.isFinite(latitude) || Math.abs(latitude)>90)) || (longitude != null && (!Number.isFinite(longitude) || Math.abs(longitude)>180))) return failure(res,400,'Invalid meetup coordinates');
  const accepted={};
  for(const [key,owner] of [['is_accepted_by_donor',donor],['is_accepted_by_adopter',adopter]]) {
    if(body[key]!==undefined && ![true,false,0,1].includes(body[key]))return failure(res,400,'Invalid acceptance value');
    if(!isAdmin(req)&&String(owner)!==String(req.user.id)&&Boolean(body[key]))return failure(res,403,'You can only confirm your own acceptance');
    accepted[key]=(isAdmin(req)||String(owner)===String(req.user.id))&&Boolean(body[key]);
  }
  const isFreePet = Number(pet.is_free) === 1 || pet.is_free === true || Number(pet.adoption_fee_pkr) === 0;
  const [result] = await db.query(
    'INSERT INTO MeetupRequest (pet_id,donor_id,adopter_id,location,time,latitude,longitude,add_verification,is_accepted_by_donor,is_accepted_by_adopter,payment_status,payment_amount) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)',
    [body.pet_id,donor,adopter,body.location.trim(),new Date(body.time),latitude,longitude,verification,accepted.is_accepted_by_donor,accepted.is_accepted_by_adopter,isFreePet ? 'waived' : 'Pending',0]
  );

  // Dispatch cross-role notifications
  try {
    const { sendNotification, notifyAdmins } = require('../notification/notification.service');
    const otherUserId = String(donor) === String(req.user.id) ? adopter : donor;
    const isAdopterInitiator = String(req.user.id) === String(adopter);

    // Notify the other participant
    sendNotification({
      userId: otherUserId,
      targetRole: isAdopterInitiator ? 'donor' : 'adopter',
      title: isAdopterInitiator ? 'New Adoption Request' : 'New Meetup Scheduled',
      message: isAdopterInitiator
        ? `An adopter requested to meet and adopt ${pet.name || 'your pet'} at ${body.location.trim()}.`
        : `A meetup for ${pet.name || 'pet'} has been scheduled at ${body.location.trim()} for ${new Date(body.time).toLocaleDateString()}.`,
      type: isAdopterInitiator ? 'adoption' : 'meetup',
      referenceId: result.insertId
    }).catch(() => {});

    // Notify Admins
    notifyAdmins({
      title: 'New Meetup Proposed',
      message: `Meetup #${result.insertId} scheduled for pet "${pet.name || 'Pet'}" between user #${donor} and user #${adopter}.`,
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
  if (!isAdmin(req) && String(meetups[0].adopter_id) !== String(req.user.id)) return failure(res,403,'Only the adopter can upload verification documents');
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
router.get('/between/:user_id/:receiver_id', async (req, res) => {
  if (!isAdmin(req) && ![req.params.user_id, req.params.receiver_id].includes(String(req.user.id))) return failure(res, 403, 'This conversation is private');
  const [rows] = await db.query(meetupSelect+' WHERE (m.donor_id=? AND m.adopter_id=?) OR (m.donor_id=? AND m.adopter_id=?) ORDER BY m.meetup_id DESC', [req.params.user_id, req.params.receiver_id, req.params.receiver_id, req.params.user_id]);
  return success(res, rows);
});
router.get('/', async (req,res) => {
  const [rows] = await db.query(meetupSelect + (isAdmin(req) ? '' : ' WHERE m.donor_id=? OR m.adopter_id=?')+' ORDER BY m.meetup_id DESC',isAdmin(req) ? [] : [req.user.id,req.user.id]);
  return success(res,rows);
});
router.get('/user/:user_id',async (req,res) => {
  if (!isAdmin(req) && String(req.user.id) !== req.params.user_id) return failure(res,403,'These meetups are private');
  const [rows] = await db.query(meetupSelect+' WHERE m.donor_id=? OR m.adopter_id=? ORDER BY m.meetup_id DESC',[req.params.user_id,req.params.user_id]);
  return success(res,rows);
});
router.get('/pet/:pet_id',async (req,res) => {
  const [rows] = await db.query(meetupSelect+' WHERE m.pet_id=? ORDER BY m.meetup_id DESC',[req.params.pet_id]);
  return success(res,rows.filter(row => participant(req,row)));
});
router.get('/:meetup_id',async (req,res) => {
  const row = await find(req,res,req.params.meetup_id); if (row) return success(res,[row]);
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

  const allowed = ['location', 'time', 'latitude', 'longitude', 'add_verification'];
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
      if (req.body.is_accepted_by_adopter === undefined) data.is_accepted_by_adopter = false;
    } else if (String(row.adopter_id) === String(req.user.id)) {
      if (req.body.is_accepted_by_donor === undefined) data.is_accepted_by_donor = false;
    } else if (!isAdmin(req)) {
      if (req.body.is_accepted_by_donor === undefined) data.is_accepted_by_donor = false;
      if (req.body.is_accepted_by_adopter === undefined) data.is_accepted_by_adopter = false;
    }
  }

  await db.query('UPDATE MeetupRequest SET ? WHERE meetup_id=?', [data, row.meetup_id]);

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

  await checkAndAutoCompleteAdoption(row.meetup_id);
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

  if (!evalResult.isAllGreen && !isAdmin(req)) {
    return failure(
      res,
      400,
      `Cannot mark as adopted yet. Pending verifications: ${evalResult.pendingReasons.join(', ')}`
    );
  }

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
