const router = require("express").Router();
const db = require('../../config/database').promise();
const { success, failure, isAdmin } = require('../common/response');
const upload = require('../middleware/upload');
const { checkAndAutoCompleteAdoption, finalizeAdoptionForMeetup, isPaymentVerifiedForMeetup, ensureMeetupVerificationColumns, ensureSecureMeetupColumns } = require('../meetup/adoption.service');
router.use(require('../auth/token_validation').checkToken);

async function permitted(req,meetupId,write=false) {
  if (isAdmin(req)) return true;
  const [rows] = await db.query('SELECT donor_id,adopter_id FROM MeetupRequest WHERE meetup_id=?',[meetupId]);
  return rows.some(row => [row.adopter_id,row.donor_id].map(String).includes(String(req.user.id)));
}

async function present(req,row) {
  const [meetups]=await db.query('SELECT meetup_id, donor_id, adopter_id, location, latitude, longitude, time FROM MeetupRequest WHERE meetup_id=?',[row.meetup_id]);
  const meetup = meetups[0] || {};
  const meetupLocation = row.current_address || meetup.location || row.location || null;
  const latitude = row.latitude ?? meetup.latitude ?? null;
  const longitude = row.longitude ?? meetup.longitude ?? null;
  const time = meetup.time || row.time || null;

  const linkedFields = {
    location: meetupLocation,
    location_name: meetupLocation,
    address: meetupLocation,
    current_address: row.current_address || meetupLocation,
    latitude,
    longitude,
    time,
    donor_confirmed: Boolean(row.donor_confirmed),
    adopter_confirmed: Boolean(row.adopter_confirmed),
  };

  if(isAdmin(req) || String(meetup.adopter_id) === String(req.user.id)) {
    return { ...row, ...linkedFields };
  }
  return {
    secure_meetup_id: row.secure_meetup_id,
    meetup_id: row.meetup_id,
    proof_pic_url: row.proof_pic_url || null,
    phone_number: row.phone_number || null,
    submitted_by: row.submitted_by || null,
    approval: row.approval,
    rejection_reason: row.rejection_reason,
    ...linkedFields,
  };
}

const columns = ['phone_number','current_address','time','latitude','longitude'];

router.post('/upload', upload.fields([{ name: 'proof_pic', maxCount: 1 }, { name: 'adopter_id_front', maxCount: 1 }, { name: 'adopter_id_back', maxCount: 1 }]), async (req, res) => {
  await ensureSecureMeetupColumns(db);
  const [meetups] = await db.query('SELECT * FROM MeetupRequest WHERE meetup_id=?', [req.body.meetup_id]);
  if (!meetups.length) return failure(res, 404, 'Meetup not found');
  if (!isAdmin(req) && ![meetups[0].donor_id, meetups[0].adopter_id].map(String).includes(String(req.user.id))) return failure(res, 403, 'This meetup is private');
  const data = {};
  for (const [field, column] of [['proof_pic','proof_pic_url'], ['adopter_id_front','adopter_id_front_url'], ['adopter_id_back','adopter_id_back_url']]) {
    if (req.files?.[field]?.[0]) data[column] = `/uploads/${req.files[field][0].filename}`;
  }
  if (!Object.keys(data).length) return failure(res, 400, 'Choose proof images to upload');
  for (const key of ['current_address', 'phone_number', 'latitude', 'longitude']) {
    if (req.body[key] != null && String(req.body[key]).trim() !== '') {
      data[key] = req.body[key];
    }
  }
  if (!isAdmin(req)) data.approval = 'Pending';
  const [existing] = await db.query('SELECT secure_meetup_id FROM SecureMeetup WHERE meetup_id=? LIMIT 1', [req.body.meetup_id]);
  if (existing.length) await db.query('UPDATE SecureMeetup SET ? WHERE secure_meetup_id=?', [data, existing[0].secure_meetup_id]);
  else await db.query('INSERT INTO SecureMeetup SET ?', { ...data, meetup_id: req.body.meetup_id, submitted_by: req.user.id });
  const [rows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=? LIMIT 1', [req.body.meetup_id]);
  await ensureMeetupVerificationColumns(db);
  const autoResult = await checkAndAutoCompleteAdoption(req.body.meetup_id);
  const presented = await present(req, rows[0]);
  presented.handover_completed = Boolean(autoResult?.handoverConfirmed);
  presented.awaiting_admin = Boolean(autoResult?.handoverConfirmed && !autoResult?.adminApproved);
  if (autoResult?.newlyCompleted || autoResult?.completed) {
    presented.adoption_completed = true;
  }
  return success(res, presented);
});

router.post(['/confirm', '/:id/confirm'], async (req, res) => {
  await ensureSecureMeetupColumns(db);
  await ensureMeetupVerificationColumns(db);

  let meetupId = req.body?.meetup_id;
  if (!meetupId && req.params.id) {
    const [bySec] = await db.query('SELECT meetup_id FROM SecureMeetup WHERE secure_meetup_id=? LIMIT 1', [req.params.id]);
    meetupId = bySec.length ? bySec[0].meetup_id : req.params.id;
  }
  if (!meetupId) return failure(res, 400, 'Meetup ID is required');

  const [meetups] = await db.query(
    'SELECT m.*, p.name AS pet_name, p.is_free AS pet_is_free, p.adoption_fee_pkr AS pet_adoption_fee_pkr FROM MeetupRequest m LEFT JOIN pets p ON p.pet_id = m.pet_id WHERE m.meetup_id=?',
    [meetupId]
  );
  if (!meetups.length) return failure(res, 404, 'Meetup not found');
  const meetup = meetups[0];

  const isDonorUser = String(meetup.donor_id) === String(req.user.id);
  const isAdopterUser = String(meetup.adopter_id) === String(req.user.id);
  if (!isAdmin(req) && !isDonorUser && !isAdopterUser) {
    return failure(res, 403, 'This meetup is private');
  }

  let actorRole = isDonorUser ? 'donor' : (isAdopterUser ? 'adopter' : String(req.body?.role || '').toLowerCase());
  if (!['donor', 'adopter'].includes(actorRole)) {
    return failure(res, 400, 'Specify confirmation role (donor or adopter)');
  }

  const paymentCheck = await isPaymentVerifiedForMeetup(meetupId, meetup);
  if (!paymentCheck.isFreePet && !paymentCheck.paymentApproved) {
    return failure(
      res,
      400,
      'Care fee payment must be completed and verified before completing Secure Meetup handover.'
    );
  }

  const [secRows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=? ORDER BY secure_meetup_id DESC LIMIT 1', [meetupId]);
  let sec = secRows[0];

  const patchData = {};
  for (const key of ['current_address', 'phone_number', 'latitude', 'longitude']) {
    if (req.body?.[key] != null && String(req.body[key]).trim() !== '') {
      patchData[key] = req.body[key];
    }
  }

  if (actorRole === 'donor') {
    const hasProof = Boolean(sec?.proof_pic_url && String(sec.proof_pic_url).trim().length > 0);
    if (!hasProof) {
      return failure(res, 400, 'Please upload a Proof Picture before marking handover done.');
    }
    patchData.donor_confirmed = 1;
  } else {
    if (!sec || !sec.donor_confirmed) {
      return failure(res, 400, 'Waiting for Donor to upload proof and mark handover done first.');
    }
    patchData.adopter_confirmed = 1;
  }

  if (sec) {
    await db.query('UPDATE SecureMeetup SET ? WHERE secure_meetup_id=?', [patchData, sec.secure_meetup_id]);
  } else {
    await db.query('INSERT INTO SecureMeetup SET ?', {
      ...patchData,
      meetup_id: meetupId,
      submitted_by: req.user.id,
      approval: 'Pending',
    });
  }

  const [updatedRows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=? ORDER BY secure_meetup_id DESC LIMIT 1', [meetupId]);
  let updated = updatedRows[0];
  const bothConfirmed = Boolean(updated?.donor_confirmed) && Boolean(updated?.adopter_confirmed);

  const finalizeResult = bothConfirmed ? await finalizeAdoptionForMeetup(meetupId, meetup) : null;
  if (bothConfirmed) {
    const [refreshedRows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=? ORDER BY secure_meetup_id DESC LIMIT 1', [meetupId]);
    if (refreshedRows.length) updated = refreshedRows[0];
  }

  try {
    const { sendNotification, notifyAdmins } = require('../notification/notification.service');
    const petName = meetup.pet_name || 'Pet';
    if (actorRole === 'donor' && !bothConfirmed) {
      sendNotification({
        userId: meetup.adopter_id,
        targetRole: 'adopter',
        title: 'Confirm Secure Meetup Handover',
        message: `The donor marked handover done for ${petName}. Please review the proof photo & location and confirm Secure Meetup.`,
        type: 'meetup',
        referenceId: meetupId,
      }).catch(() => {});
    } else if (bothConfirmed) {
      notifyAdmins({
        title: 'Secure Meetup & Adoption Completed',
        message: `Both Donor and Adopter confirmed handover for ${petName} (Meetup #${meetupId}). Pet marked as Adopted.`,
        type: 'meetup',
        referenceId: meetupId,
      }).catch(() => {});
      sendNotification({
        userId: meetup.donor_id,
        targetRole: 'donor',
        title: 'Adoption Completed!',
        message: `Adopter confirmed the handover for ${petName}. The adoption is now finalized and marked as Adopted.`,
        type: 'meetup',
        referenceId: meetupId,
      }).catch(() => {});
      sendNotification({
        userId: meetup.adopter_id,
        targetRole: 'adopter',
        title: 'Adoption Completed!',
        message: `Congratulations! Secure Meetup for ${petName} is completed and the pet is now marked as Adopted.`,
        type: 'meetup',
        referenceId: meetupId,
      }).catch(() => {});
    }
  } catch (_) {}

  const presented = await present(req, updated);
  presented.handover_completed = bothConfirmed;
  presented.awaiting_admin = false;
  presented.adoption_completed = Boolean(finalizeResult?.completed);
  presented.message = bothConfirmed
    ? 'Secure Meetup completed! Pet marked as Adopted.'
    : 'Waiting for Adopter to confirm handover';
  return success(res, presented);
});

router.post('/', async (req, res) => {
  const [meetups] = await db.query('SELECT * FROM MeetupRequest WHERE meetup_id=?', [req.body.meetup_id]);
  if (!meetups.length) return failure(res, 404, 'Meetup not found');
  if (!isAdmin(req) && ![meetups[0].donor_id, meetups[0].adopter_id].map(String).includes(String(req.user.id))) return failure(res, 403, 'This meetup is private');
  if (!await permitted(req,req.body.meetup_id,true)) return failure(res,403,'Only the adopter can submit verification details');
  const data = Object.fromEntries(columns.filter(key => req.body[key] != null).map(key => [key, req.body[key]]));
  data.meetup_id = req.body.meetup_id; data.submitted_by = meetups[0].adopter_id;
  if (isAdmin(req) && req.body.approval != null) {
    if (!['Pending','Valid','Invalid','Approved','Rejected'].includes(req.body.approval)) return failure(res,400,'Invalid approval status');
    data.approval = req.body.approval;
  }
  if (!isAdmin(req)) data.approval = 'Pending';
  const update = Object.keys(data).filter(key => !['meetup_id','submitted_by'].includes(key)).map(key => `${key}=VALUES(${key})`).join(',') || 'meetup_id=VALUES(meetup_id)';
  await db.query(`INSERT INTO SecureMeetup SET ? ON DUPLICATE KEY UPDATE ${update}`, data);
  await checkAndAutoCompleteAdoption(req.body.meetup_id);
  const [rows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=?', [req.body.meetup_id]);
  return success(res, await present(req,rows[0]), 201);
});

router.get('/',async (req,res) => {
  await ensureSecureMeetupColumns(db);
  const [rows] = await db.query('SELECT s.* FROM SecureMeetup s JOIN MeetupRequest m ON m.meetup_id=s.meetup_id' + (isAdmin(req) ? '' : ' WHERE m.donor_id=? OR m.adopter_id=?'),isAdmin(req) ? [] : [req.user.id,req.user.id]);
  return success(res,await Promise.all(rows.map(row=>present(req,row))));
});

router.get('/meetup/:id',async (req,res) => {
  await ensureSecureMeetupColumns(db);
  if (!await permitted(req,req.params.id)) return failure(res,403,'This verification is private');
  const [rows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=? ORDER BY secure_meetup_id DESC LIMIT 1',[req.params.id]);
  if (!rows.length) return failure(res,404,'Secure meetup not found');
  return success(res,await present(req,rows[0]));
});

async function find(req,res,id,write=false) {
  let rows = [];
  if (id && id !== 'null' && id !== 'undefined') {
    [rows] = await db.query('SELECT * FROM SecureMeetup WHERE secure_meetup_id=?',[id]);
  }
  if (!rows.length && req.body?.meetup_id) {
    [rows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=?',[req.body.meetup_id]);
  }
  if (!rows.length && id && id !== 'null' && id !== 'undefined') {
    [rows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=?',[id]);
  }
  if (!rows.length) { failure(res,404,'Secure meetup not found'); return null; }
  if (!await permitted(req,rows[0].meetup_id,write)) { failure(res,403,'This verification is private'); return null; }
  return rows[0];
}

router.get('/:id',async (req,res) => {
  const row = await find(req,res,req.params.id); if (row) return success(res,await present(req,row));
});

router.patch(['/', '/:id'], async (req,res) => {
  const targetId = req.params.id || req.body.secure_meetup_id;
  let row = await find(req,res,targetId,true);
  if (!row) {
    if (res.headersSent) return;
    if (req.body.meetup_id) {
      const [meetups] = await db.query('SELECT * FROM MeetupRequest WHERE meetup_id=?', [req.body.meetup_id]);
      if (!meetups.length) return failure(res, 404, 'Meetup not found');
      if (!isAdmin(req) && ![meetups[0].donor_id, meetups[0].adopter_id].map(String).includes(String(req.user.id))) return failure(res, 403, 'This meetup is private');
      if (!await permitted(req, req.body.meetup_id, true)) return failure(res, 403, 'Only the adopter can submit verification details');
      const data = Object.fromEntries(columns.filter(key => req.body[key] != null).map(key => [key, req.body[key]]));
      data.meetup_id = req.body.meetup_id;
      data.submitted_by = meetups[0].adopter_id;
      data.approval = (isAdmin(req) && req.body.approval) ? req.body.approval : 'Pending';
      const update = Object.keys(data).filter(key => !['meetup_id','submitted_by'].includes(key)).map(key => `${key}=VALUES(${key})`).join(',') || 'meetup_id=VALUES(meetup_id)';
      await db.query(`INSERT INTO SecureMeetup SET ? ON DUPLICATE KEY UPDATE ${update}`, data);
      const [rows] = await db.query('SELECT * FROM SecureMeetup WHERE meetup_id=?', [req.body.meetup_id]);
      return success(res, await present(req, rows[0]));
    }
    return;
  }
  const allowed = isAdmin(req) ? [...columns,'approval','rejection_reason'] : columns;
  if (req.body.approval != null && isAdmin(req) && !['Pending','Valid','Invalid','Approved','Rejected'].includes(req.body.approval)) return failure(res,400,'Invalid approval status');
  const data = Object.fromEntries(allowed.filter(key => req.body[key] !== undefined).map(key => [key,req.body[key]]));
  if (!Object.keys(data).length) return failure(res,400,'No changes supplied');
  if (!isAdmin(req)) data.approval = 'Pending';
  await db.query('UPDATE SecureMeetup SET ? WHERE secure_meetup_id=?',[data,row.secure_meetup_id]);
  const autoResult = await checkAndAutoCompleteAdoption(row.meetup_id);
  const presented = await present(req,{ ...row,...data });
  presented.handover_completed = Boolean(autoResult?.handoverConfirmed);
  presented.awaiting_admin = Boolean(autoResult?.handoverConfirmed && !autoResult?.adminApproved);
  if (autoResult?.newlyCompleted || autoResult?.completed) {
    presented.adoption_completed = true;
  }
  return success(res, presented);
});

router.delete('/:id',async (req,res) => {
  const row = await find(req,res,req.params.id,true); if (!row) return;
  await db.query('DELETE FROM SecureMeetup WHERE secure_meetup_id=?',[row.secure_meetup_id]);
  return success(res,{ secure_meetup_id: row.secure_meetup_id });
});

module.exports = router;
