const router = require("express").Router();
const db = require('../../config/database').promise();
const { success, failure, isAdmin } = require('../common/response');
const upload = require('../middleware/upload');
const { checkAndAutoCompleteAdoption } = require('../meetup/adoption.service');
router.use(require('../auth/token_validation').checkToken);

async function permitted(req,meetupId,write=false) {
  if (isAdmin(req)) return true;
  const [rows] = await db.query('SELECT donor_id,adopter_id FROM MeetupRequest WHERE meetup_id=?',[meetupId]);
  return rows.some(row => write ? String(row.adopter_id) === String(req.user.id) : [row.adopter_id,row.donor_id].map(String).includes(String(req.user.id)));
}

async function present(req,row) {
  const [meetups]=await db.query('SELECT meetup_id, donor_id, adopter_id, location, latitude, longitude, time FROM MeetupRequest WHERE meetup_id=?',[row.meetup_id]);
  const meetup = meetups[0] || {};
  const meetupLocation = meetup.location || row.location || null;
  const latitude = meetup.latitude ?? row.latitude ?? null;
  const longitude = meetup.longitude ?? row.longitude ?? null;
  const time = meetup.time || row.time || null;

  const linkedFields = {
    location: meetupLocation,
    location_name: meetupLocation,
    address: meetupLocation || row.current_address || null,
    latitude,
    longitude,
    time,
  };

  if(isAdmin(req) || String(meetup.adopter_id) === String(req.user.id)) {
    return { ...row, ...linkedFields };
  }
  return {
    secure_meetup_id: row.secure_meetup_id,
    meetup_id: row.meetup_id,
    approval: row.approval,
    rejection_reason: row.rejection_reason,
    ...linkedFields,
  };
}

const columns = ['phone_number','current_address','time'];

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
  const autoResult = await checkAndAutoCompleteAdoption(req.body.meetup_id);
  const presented = await present(req, rows[0]);
  if (autoResult?.newlyCompleted || autoResult?.completed) {
    presented.adoption_completed = true;
  }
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
  const [rows] = await db.query('SELECT s.* FROM SecureMeetup s JOIN MeetupRequest m ON m.meetup_id=s.meetup_id' + (isAdmin(req) ? '' : ' WHERE m.donor_id=? OR m.adopter_id=?'),isAdmin(req) ? [] : [req.user.id,req.user.id]);
  return success(res,await Promise.all(rows.map(row=>present(req,row))));
});

router.get('/meetup/:id',async (req,res) => {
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
