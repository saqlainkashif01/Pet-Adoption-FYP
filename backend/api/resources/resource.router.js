const express = require('express');
const db = require('../../config/database').promise();
const { checkToken } = require('../auth/token_validation');
const { success, failure, isAdmin } = require('../common/response');
const { ensureMeetupVerificationColumns, ensureSecureMeetupColumns, evaluateMeetupStatus, checkAndAutoCompleteAdoption } = require('../meetup/adoption.service');

const MEETUP_VERIFICATION_SELECT = `
  SELECT COALESCE(mv.meetup_id, m.meetup_id) AS meetup_id,
         mv.adopter_verification_status,
         mv.admin_verification_status,
         mv.payment_status,
         mv.application_id,
         mv.payment_id,
         mv.verification_id,
         mv.payment_amount,
         m.time,
         m.location,
         m.latitude AS meetup_latitude,
         m.longitude AS meetup_longitude,
         m.pet_id,
         m.adopter_id,
         m.donor_id,
         m.status AS meetup_status,
         m.is_accepted_by_donor,
         m.is_accepted_by_adopter,
         m.payment_status AS meetup_payment_status,
         m.payment_amount AS meetup_payment_amount,
         p.name AS pet_name,
         p.is_free AS pet_is_free,
         p.adoption_fee_pkr AS pet_adoption_fee_pkr,
         adopter.name AS adopter_name,
         adopter.email AS adopter_email,
         donor.name AS donor_name,
         donor.email AS donor_email,
         COALESCE(aa.application_id, mv.application_id) AS resolved_application_id,
         COALESCE(aa.status, app.verification_status) AS raw_application_status,
         uv.verification_status AS kyc_verification_status,
         sm.secure_meetup_id,
         sm.approval AS secure_meetup_approval,
         sm.proof_pic_url AS secure_meetup_proof_pic_url,
         sm.adopter_id_front_url AS secure_adopter_id_front_url,
         sm.adopter_id_back_url AS secure_adopter_id_back_url,
         sm.phone_number AS secure_phone_number,
         sm.current_address AS secure_current_address,
         sm.donor_confirmed AS donor_confirmed,
         sm.adopter_confirmed AS adopter_confirmed,
         sm.latitude AS secure_latitude,
         sm.longitude AS secure_longitude
  FROM MeetupRequest m
  INNER JOIN pets p ON p.pet_id = m.pet_id
  INNER JOIN users adopter ON adopter.user_id = m.adopter_id
  INNER JOIN users donor ON donor.user_id = m.donor_id
  LEFT JOIN meetup_verifications mv ON mv.meetup_id = m.meetup_id
  LEFT JOIN adoption_applications aa
    ON aa.application_id = COALESCE(
      (SELECT aa_id.application_id FROM adoption_applications aa_id WHERE aa_id.application_id = mv.application_id LIMIT 1),
      (SELECT aa_pair.application_id FROM adoption_applications aa_pair WHERE aa_pair.pet_id = m.pet_id AND aa_pair.adopter_id = m.adopter_id ORDER BY aa_pair.application_id DESC LIMIT 1)
    )
  LEFT JOIN applications app ON app.application_id = mv.application_id
  LEFT JOIN user_verifications uv ON uv.user_id = m.adopter_id
  LEFT JOIN SecureMeetup sm ON sm.secure_meetup_id = (
    SELECT sm2.secure_meetup_id FROM SecureMeetup sm2 WHERE sm2.meetup_id = m.meetup_id ORDER BY sm2.secure_meetup_id DESC LIMIT 1
  )
`;

function enrichMeetupVerificationRow(row) {
  const hasPet = row.pet_id != null;
  const isFreePet = hasPet && (
    Number(row.pet_is_free) === 1 ||
    row.pet_is_free === true ||
    Number(row.pet_adoption_fee_pkr || 0) <= 0
  );
  const numericMvAmount = Number(row.payment_amount ?? row.meetup_payment_amount ?? 0);
  const rawPaymentAmount = isFreePet
    ? 0
    : (numericMvAmount > 0 ? numericMvAmount : Number(row.pet_adoption_fee_pkr || 0));
  const paymentAmount = Number.isFinite(rawPaymentAmount) && rawPaymentAmount > 0 ? rawPaymentAmount : 0;
  const rawPayStatus = String(row.payment_status || row.meetup_payment_status || '').trim();
  const isFreeAdoption = paymentAmount <= 0 || rawPayStatus.toLowerCase() === 'waived';

  const rawAppStatus = String(row.raw_application_status || '').trim();
  const applicationStatus = rawAppStatus
    ? rawAppStatus.charAt(0).toUpperCase() + rawAppStatus.slice(1)
    : 'Pending';

  const meetupStatus = String(row.meetup_status || '').trim().toLowerCase();
  const secureApproval = String(row.secure_meetup_approval || '').trim().toLowerCase();
  const donorConfirmed = Boolean(row.donor_confirmed);
  const adopterConfirmed = Boolean(row.adopter_confirmed);
  const dualConfirmed = donorConfirmed && adopterConfirmed;
  const rawAdopterStatus = String(row.adopter_verification_status || '').trim().toLowerCase();
  const rawAdminStatus = String(row.admin_verification_status || '').trim().toLowerCase();

  // Stage 1 & 2: Scheduled/confirmed meetups stay Pending until both Donor & Adopter confirm handover.
  // Stage 3: Dual-party handover confirmed -> Handover Verification = Done.
  const userHandoverDone =
    meetupStatus === 'completed' ||
    dualConfirmed ||
    ['approved', 'valid'].includes(secureApproval) ||
    ['approved', 'verified', 'valid', 'done'].includes(rawAdopterStatus);

  const userVerificationStatus = userHandoverDone
    ? 'Done'
    : (rawAdopterStatus === 'rejected' ? 'Rejected' : 'Pending');

  // Stage 4: Admin Verification remains Pending until Admin explicitly approves (or meetup is completed).
  const adminVerificationStatus =
    rawAdminStatus === 'rejected'
      ? 'Rejected'
      : (['approved', 'verified'].includes(rawAdminStatus) || meetupStatus === 'completed'
          ? 'Approved'
          : 'Pending');

  const resolvedAppId = row.resolved_application_id ?? row.application_id ?? null;
  const effectivePaymentStatus =
    isFreeAdoption && (!rawPayStatus || ['pending', 'not paid'].includes(rawPayStatus.toLowerCase()))
      ? 'waived'
      : (rawPayStatus || 'Pending');

  return {
    ...row,
    application_id: resolvedAppId,
    applicationId: resolvedAppId,
    payment_amount: paymentAmount,
    paymentAmount,
    payment_status: effectivePaymentStatus,
    isFreeAdoption,
    is_free_adoption: isFreeAdoption,
    petName: row.pet_name || 'Unknown Pet',
    adopterName: row.adopter_name || row.adopter_email || 'Unknown Adopter',
    donorName: row.donor_name || row.donor_email || 'Unknown Donor',
    applicationStatus,
    application_status: applicationStatus,
    userVerificationStatus,
    user_verification_status: userVerificationStatus,
    adminVerificationStatus,
    admin_verification_status: adminVerificationStatus,
    adopter_verification_status: adminVerificationStatus,
    secure_meetup_id: row.secure_meetup_id ?? null,
    secure_meetup_approval: row.secure_meetup_approval ?? null,
    secure_meetup_proof_pic_url: row.secure_meetup_proof_pic_url ?? null,
    secure_adopter_id_front_url: row.secure_adopter_id_front_url ?? null,
    secure_adopter_id_back_url: row.secure_adopter_id_back_url ?? null,
    secure_phone_number: row.secure_phone_number ?? null,
    secure_current_address: row.secure_current_address ?? null,
    donor_confirmed: donorConfirmed,
    adopter_confirmed: adopterConfirmed,
    secure_latitude: row.secure_latitude ?? row.meetup_latitude ?? null,
    secure_longitude: row.secure_longitude ?? row.meetup_longitude ?? null,
  };
}

module.exports = function resourceRouter({ table, id, fields, required = [], upsert = false, meetup = false, adminWrite = false }) {
  const router = express.Router();
  router.use(checkToken);
  async function permitted(req, row, write = false) {
    if (isAdmin(req)) return true;
    if (write && adminWrite) return false;
    if (meetup) {
      const [rows] = await db.query('SELECT donor_id,adopter_id FROM MeetupRequest WHERE meetup_id=?', [row.meetup_id]);
      return rows.some(item => [item.donor_id,item.adopter_id].map(String).includes(String(req.user.id)));
    }
    if (String(row.user_id) === String(req.user.id)) return true;
    if (!write && table === 'applications' && row.meetup_id) {
      const [rows] = await db.query('SELECT donor_id FROM MeetupRequest WHERE meetup_id=? AND adopter_id=?',[row.meetup_id,row.user_id]);
      return rows.some(item => String(item.donor_id) === String(req.user.id));
    }
    if (!write && table === 'payments' && row.meetup_id) {
      const [rows] = await db.query('SELECT donor_id FROM MeetupRequest WHERE meetup_id=?',[row.meetup_id]);
      return rows.some(item => String(item.donor_id) === String(req.user.id));
    }
    return false;
  }
  async function validLinks(req,res,data) {
    if (table === 'applications') {
      for (const [field,max] of [['profession',255],['reason',5000]]) {
        if (data[field] !== undefined) {
          if (typeof data[field] !== 'string' || !data[field].trim() || data[field].trim().length > max) { failure(res,400,`Enter a valid ${field} (up to ${max} characters)`); return false; }
          data[field] = data[field].trim();
        }
      }
    }
    if (table === 'applications' && data.meetup_id != null) {
      const [rows] = await db.query('SELECT adopter_id FROM MeetupRequest WHERE meetup_id=?',[data.meetup_id]);
      if (!rows.length || String(rows[0].adopter_id) !== String(data.user_id)) { failure(res,400,'Application must belong to the meetup adopter'); return false; }
    }
    if (meetup) {
      const [rows] = await db.query('SELECT adopter_id FROM MeetupRequest WHERE meetup_id=?',[data.meetup_id]);
      if (!rows.length) { failure(res,404,'Meetup not found'); return false; }
      if (!isAdmin(req) && String(rows[0].adopter_id) !== String(req.user.id) && ['application_id','verification_id','payment_id'].some(key => data[key] != null)) { failure(res,403,'Only the adopter can link verification records'); return false; }
      for (const [key,target,targetId] of [['application_id','applications','application_id'],['verification_id','user_verifications','verification_id'],['payment_id','payments','payment_id']]) {
        if (data[key] == null || data[key] === '') continue;
        if (isAdmin(req)) continue;
        const [linked] = await db.query(`SELECT * FROM ${target} WHERE ${targetId}=?`,[data[key]]);
        if (!linked.length || String(linked[0].user_id) !== String(rows[0].adopter_id) || (linked[0].meetup_id != null && String(linked[0].meetup_id) !== String(data.meetup_id))) {
          failure(res,400,'Linked record does not belong to this adopter and meetup'); return false;
        }
      }
    }
    for (const key of ['verification_status','adopter_verification_status']) if (data[key] != null && !['Pending','Approved','Rejected'].includes(data[key])) { failure(res,400,'Invalid verification status'); return false; }
    // Paid status is written exclusively after server-side provider confirmation.
    if (data.payment_status != null && !isAdmin(req) && !['Pending','Not Paid'].includes(data.payment_status)) { failure(res,400,'Payment status is managed by the payment provider'); return false; }
    return true;
  }
  router.get('/', async (req, res) => {
    let sql = `SELECT * FROM ${table} ORDER BY ${id} DESC`;
    if (table === 'applications') {
      sql = `SELECT a.*,
                    u.role AS user_role,
                    u.verification_status AS user_verification_status,
                    uv.verification_status AS cnic_verification_status,
                    COALESCE(m.pet_id, (SELECT pet_id FROM adoption_applications WHERE adopter_id = a.user_id ORDER BY application_id DESC LIMIT 1)) AS pet_id,
                    COALESCE(p.name, (SELECT name FROM pets WHERE pet_id = (SELECT pet_id FROM adoption_applications WHERE adopter_id = a.user_id ORDER BY application_id DESC LIMIT 1)), 'Pet') AS pet_name,
                    COALESCE(p.image_url, (SELECT image_url FROM pets WHERE pet_id = (SELECT pet_id FROM adoption_applications WHERE adopter_id = a.user_id ORDER BY application_id DESC LIMIT 1))) AS pet_image,
                    COALESCE((SELECT living_environment FROM adoption_applications WHERE adopter_id = a.user_id ORDER BY application_id DESC LIMIT 1), 'Verified Shelter Facility / Residential') AS living_environment,
                    COALESCE((SELECT experience FROM adoption_applications WHERE adopter_id = a.user_id ORDER BY application_id DESC LIMIT 1), 'Experienced / Caregiver') AS experience,
                    COALESCE((SELECT status FROM adoption_applications WHERE adopter_id = a.user_id ORDER BY application_id DESC LIMIT 1), a.verification_status) AS adoption_status
             FROM applications a
             LEFT JOIN users u ON u.user_id = a.user_id
             LEFT JOIN user_verifications uv ON uv.user_id = a.user_id
             LEFT JOIN MeetupRequest m ON m.meetup_id = a.meetup_id
             LEFT JOIN pets p ON p.pet_id = m.pet_id
             ORDER BY a.application_id DESC`;
    }
    if (table === 'meetup_verifications') {
      await ensureMeetupVerificationColumns(db);
      await ensureSecureMeetupColumns(db);
      sql = `${MEETUP_VERIFICATION_SELECT} ORDER BY m.meetup_id DESC`;
    }
    const [rows] = await db.query(sql);
    const result = [];
    for (const rawRow of rows) {
      const row = table === 'meetup_verifications' ? enrichMeetupVerificationRow(rawRow) : rawRow;
      if (await permitted(req, row)) {
        if (table === 'applications') {
          const isVerified =
            String(row.user_role || '').toLowerCase() === 'ngo' ||
            ['verified', 'approved', 'valid', 'done'].includes(String(row.user_verification_status || '').toLowerCase()) ||
            ['verified', 'approved', 'valid', 'done'].includes(String(row.cnic_verification_status || '').toLowerCase());
          const s = String(row.verification_status || '').toLowerCase();
          if (isVerified && (s === 'pending_verification' || s === 'pending_identity_verification' || s === 'pending identity verification')) {
            row.verification_status = 'pending';
            try {
              await db.query("UPDATE applications SET verification_status='pending' WHERE application_id=?", [row.application_id]);
            } catch (_) {}
          }
        }
        result.push(row);
      }
    }
    return success(res, result);
  });
  if (!meetup) router.get('/user/:user_id', async (req, res) => {
    const scoped = ['payments','applications'].includes(table) && req.query.meetup_id != null;
    if (scoped && !/^\d+$/.test(String(req.query.meetup_id))) return failure(res,400,'Invalid meetup');
    const [rows] = await db.query(`SELECT * FROM ${table} WHERE user_id=?${scoped ? ' AND meetup_id=?' : ''} ORDER BY ${id} DESC LIMIT 1`, scoped ? [req.params.user_id,req.query.meetup_id] : [req.params.user_id]);
    if (!rows.length) return failure(res, 404, 'Record not found');
    if (!await permitted(req, rows[0])) return failure(res,403,'This record is private');
    return success(res, rows[0]);
  });
  router.get('/:id', async (req, res) => {
    let sql = `SELECT * FROM ${table} WHERE ${id}=?`;
    if (table === 'meetup_verifications') {
      await ensureMeetupVerificationColumns(db);
      await ensureSecureMeetupColumns(db);
      sql = `${MEETUP_VERIFICATION_SELECT} WHERE m.meetup_id=?`;
    }
    const [rows] = await db.query(sql, [req.params.id]);
    if (!rows.length) return failure(res, 404, 'Record not found');
    const row = table === 'meetup_verifications' ? enrichMeetupVerificationRow(rows[0]) : rows[0];
    if (!await permitted(req, row)) return failure(res, 403, 'This record is private');
    return success(res, row);
  });
  router.post('/', async (req, res) => {
    const data = Object.fromEntries(fields.filter(key => !['cnic_pic','proof_of_residence'].includes(key) && req.body[key] !== undefined).map(key => [key, req.body[key]]));
    if (!meetup && !isAdmin(req)) data.user_id = req.user.id;
    if (!await permitted(req, data, true)) return failure(res, 403, 'This operation is not permitted');
    for (const key of required) if (data[key] == null || data[key] === '') return failure(res, 400, `${key} is required`);
    if (!isAdmin(req)) {
      if ('verification_status' in data) data.verification_status = 'Pending';
      if ('adopter_verification_status' in data || table === 'meetup_verifications') data.adopter_verification_status = 'Pending';
      if ('payment_status' in data) data.payment_status = 'Pending';
      delete data.payment_id;
    }
    if (!await validLinks(req,res,data)) return;
    if (table === 'applications' && !await require('../preference/require-completed')(res, data.user_id)) return;
    if (table === 'applications') {
      const result = await require('./application.store')(db,req,data);
      if (result.status) return failure(res,result.status,result.message);
      return success(res,result.application,201);
    }
    const keys = Object.keys(data);
    if (meetup) {
      const [existing] = await db.query(`SELECT ${id} FROM ${table} WHERE ${id}=?`,[data.meetup_id]);
      if (existing.length) {
        const [rows] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`,[data.meetup_id]);
        return success(res,rows[0],201);
      }
    }
    const upsertSql = upsert ? ` ON DUPLICATE KEY UPDATE ${id}=LAST_INSERT_ID(${id}),${keys.filter(key => key !== id).map(key => `${key}=VALUES(${key})`).join(',')}` : '';
    const [result] = await db.query(`INSERT INTO ${table} (${keys.join(',')}) VALUES (${keys.map(() => '?').join(',')})${upsertSql}`, Object.values(data));
    const [rows] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`, [meetup ? data.meetup_id : result.insertId]);
    return success(res, rows[0], 201);
  });
  router.put('/:id', async (req, res) => {
    let mvCols = null;
    let resolvedMeetupId = req.params.id;
    if (table === 'meetup_verifications') {
      await ensureMeetupVerificationColumns(db);
      try {
        const [colRows] = await db.query('SHOW COLUMNS FROM meetup_verifications');
        mvCols = new Set(colRows.map((c) => c.Field));
      } catch (_) {}
    }
    let [rows] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`, [req.params.id]);
    if (!rows.length && table === 'meetup_verifications') {
      const [byVer] = await db.query('SELECT * FROM meetup_verifications WHERE verification_id = ? LIMIT 1', [req.params.id]);
      if (byVer.length) {
        rows = byVer;
        resolvedMeetupId = byVer[0].meetup_id;
      } else if (req.body.meetup_id) {
        resolvedMeetupId = req.body.meetup_id;
        [rows] = await db.query('SELECT * FROM meetup_verifications WHERE meetup_id = ? LIMIT 1', [resolvedMeetupId]);
      }
    } else if (rows.length && table === 'meetup_verifications') {
      resolvedMeetupId = rows[0].meetup_id;
    }
    if (!rows.length && table === 'meetup_verifications') {
      const [mRows] = await db.query(
        'SELECT m.meetup_id, p.is_free, p.adoption_fee_pkr FROM MeetupRequest m LEFT JOIN pets p ON p.pet_id = m.pet_id WHERE m.meetup_id = ? LIMIT 1',
        [resolvedMeetupId]
      );
      if (mRows.length) {
        const isFreePet = Number(mRows[0].is_free) === 1 || mRows[0].is_free === true || Number(mRows[0].adoption_fee_pkr || 0) <= 0;
        const feePkr = isFreePet ? 0 : Math.max(0, Math.trunc(Number(mRows[0].adoption_fee_pkr || 0)));
        const insCols = ['meetup_id'];
        const insVals = [resolvedMeetupId];
        if (!mvCols || mvCols.has('adopter_verification_status')) { insCols.push('adopter_verification_status'); insVals.push('Pending'); }
        if (!mvCols || mvCols.has('admin_verification_status')) { insCols.push('admin_verification_status'); insVals.push('Pending'); }
        if (!mvCols || mvCols.has('payment_status')) { insCols.push('payment_status'); insVals.push(isFreePet ? 'waived' : 'Pending'); }
        if (!mvCols || mvCols.has('payment_amount')) { insCols.push('payment_amount'); insVals.push(feePkr); }
        await db.query(
          `INSERT INTO meetup_verifications (${insCols.join(', ')})
           VALUES (${insCols.map(() => '?').join(', ')})
           ON DUPLICATE KEY UPDATE meetup_id = meetup_id`,
          insVals
        );
        [rows] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`, [resolvedMeetupId]);
      }
    }
    if (!rows.length) return failure(res, 404, 'Record not found');
    if (!await permitted(req, rows[0], true)) return failure(res, 403, 'You can only update your own record');
    const allowed = fields.filter(key => ![id, 'user_id', 'meetup_id','cnic_pic','proof_of_residence','payment_status'].includes(key) && req.body[key] !== undefined);
    if (table === 'meetup_verifications' && isAdmin(req) && req.body.admin_verification_status !== undefined && !allowed.includes('admin_verification_status')) {
      allowed.push('admin_verification_status');
    }
    let keys = isAdmin(req) ? allowed : allowed.filter(key => !['verification_status','adopter_verification_status','admin_verification_status','payment_status','payment_id'].includes(key));
    if (table === 'meetup_verifications') {
      keys = keys.filter(key => !['application_id', 'verification_id', 'payment_id'].includes(key) || (req.body[key] !== null && req.body[key] !== ''));
      if (mvCols) {
        keys = keys.filter(key => mvCols.has(key));
      }
    }
    if (!keys.length) return failure(res, 400, 'No changes supplied');
    if (table === 'applications' && !isAdmin(req)) {
      req.body.verification_status = 'Pending';
      keys.push('verification_status');
    }
    if (table === 'meetup_verifications' && !isAdmin(req)) {
      req.body.adopter_verification_status = 'Pending';
      if (!keys.includes('adopter_verification_status')) keys.push('adopter_verification_status');
    }
    let approvedEval = null;
    if (table === 'meetup_verifications' && isAdmin(req)) {
      const requestedAdmin = req.body.admin_verification_status ?? req.body.adopter_verification_status;
      if (requestedAdmin != null) {
        if (!['Pending', 'Approved', 'Rejected'].includes(requestedAdmin)) {
          return failure(res, 400, 'Invalid verification status');
        }
        if (requestedAdmin === 'Approved') {
          approvedEval = await evaluateMeetupStatus(resolvedMeetupId);
          if (!approvedEval) return failure(res, 404, 'Meetup not found');
          if (!approvedEval.handoverConfirmed) {
            return failure(res, 400, 'Cannot approve yet: Handover Verification must be Done first.');
          }
          if (!approvedEval.isFreePet && !approvedEval.paymentApproved) {
            return failure(res, 400, 'Cannot approve yet: Payment confirmation is required for paid adoptions.');
          }
          req.body.adopter_verification_status = 'Approved';
          if ((!mvCols || mvCols.has('adopter_verification_status')) && !keys.includes('adopter_verification_status')) {
            keys.push('adopter_verification_status');
          }
          try {
            await db.query("UPDATE SecureMeetup SET approval = 'Approved' WHERE meetup_id = ?", [resolvedMeetupId]);
          } catch (_) {}
        } else if (req.body.adopter_verification_status !== undefined && !req.body.admin_verification_status) {
          // Admin UI sends adopter_verification_status; do not overwrite Done handover if rejecting/pending
          const idx = keys.indexOf('adopter_verification_status');
          if (idx !== -1 && String(rows[0].adopter_verification_status || '').toLowerCase() === 'approved') {
            keys.splice(idx, 1);
          }
        }
        req.body.admin_verification_status = requestedAdmin;
        if ((!mvCols || mvCols.has('admin_verification_status')) && !keys.includes('admin_verification_status')) {
          keys.push('admin_verification_status');
        }
      }
    }
    const changes = Object.fromEntries(keys.map(key => [key,req.body[key]]));
    if (!await validLinks(req,res,{ ...rows[0],...changes, payment_status: changes.payment_status })) return;
    const targetId = table === 'meetup_verifications' ? resolvedMeetupId : req.params.id;
    await db.query(`UPDATE ${table} SET ${keys.map(key => `${key}=?`).join(',')} WHERE ${id}=?`, [...keys.map(key => req.body[key]), targetId]);
    const [updated] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`, [targetId]);

    if (table === 'applications' && req.body.verification_status && updated[0]?.user_id) {
      try {
        const { sendNotification } = require('../notification/notification.service');
        const st = String(req.body.verification_status).toLowerCase();
        if (st === 'approved' || st === 'accepted') {
          sendNotification({
            userId: updated[0].user_id,
            targetRole: 'adopter',
            title: 'Adoption Request Approved',
            message: 'Your adoption application has been approved!',
            type: 'adoption',
            referenceId: updated[0].application_id
          }).catch(() => {});
        } else if (st === 'rejected') {
          sendNotification({
            userId: updated[0].user_id,
            targetRole: 'adopter',
            title: 'Adoption Request Rejected',
            message: 'Your adoption application was reviewed and not approved at this time.',
            type: 'adoption',
            referenceId: updated[0].application_id
          }).catch(() => {});
        }
      } catch (_) {}
    }
    let autoResult = null;
    try {
      const meetupId = table === 'meetup_verifications' ? resolvedMeetupId : updated[0]?.meetup_id;
      if (meetupId) {
        autoResult = await checkAndAutoCompleteAdoption(meetupId);
      }
    } catch (_) {}
    if (table === 'meetup_verifications' && req.body.admin_verification_status === 'Approved') {
      try {
        const mInfo = approvedEval?.meetup || autoResult?.meetup;
        await db.query("UPDATE MeetupRequest SET status = 'completed' WHERE meetup_id = ?", [resolvedMeetupId]);
        if (mInfo?.pet_id) {
          await db.query("UPDATE pets SET status = 'Adopted' WHERE pet_id = ?", [mInfo.pet_id]);
          await db.query(
            "UPDATE adoption_applications SET status = 'Completed' WHERE pet_id = ? AND adopter_id = ?",
            [mInfo.pet_id, mInfo.adopter_id]
          );
          const { recordCompletedAdoption } = require('../meetup/adoption.service');
          await recordCompletedAdoption(db, mInfo, approvedEval?.applicationId ?? autoResult?.applicationId ?? null);
        }
      } catch (_) {}
    }
    if (table === 'meetup_verifications') {
      let enriched = updated[0];
      try {
        const [enrichedRows] = await db.query(`${MEETUP_VERIFICATION_SELECT} WHERE m.meetup_id=?`, [resolvedMeetupId]);
        if (enrichedRows.length) enriched = enrichMeetupVerificationRow(enrichedRows[0]);
      } catch (_) {}
      const awaitingPayment = Boolean(autoResult && !autoResult.isFreePet && !autoResult.paymentApproved && autoResult.handoverConfirmed);
      const msg = awaitingPayment
        ? 'Handover verification is done, but payment confirmation is still required before marking the pet as Adopted.'
        : 'Meetup verification updated';
      return res.status(200).json({
        success: true,
        responseStatusCode: 200,
        errorCode: 'PA0004',
        message: msg,
        data: {
          ...enriched,
          adoption_completed: Boolean(autoResult?.completed),
          awaiting_payment: awaitingPayment,
          message: msg,
        },
      });
    }
    return success(res, updated[0]);
  });
  router.delete('/:id', async (req, res) => {
    const [rows] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`, [req.params.id]);
    if (!rows.length) return failure(res, 404, 'Record not found');
    if (!await permitted(req, rows[0], true)) return failure(res, 403, 'You can only delete your own record');
    if (meetup && !isAdmin(req)) return failure(res,403,'Only administrators can remove verification decisions');
    await db.query(`DELETE FROM ${table} WHERE ${id}=?`, [req.params.id]);
    return success(res, { [id]: req.params.id });
  });
  return router;
};
