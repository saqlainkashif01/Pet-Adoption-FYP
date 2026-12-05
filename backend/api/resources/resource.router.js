const express = require('express');
const db = require('../../config/database').promise();
const { checkToken } = require('../auth/token_validation');
const { success, failure, isAdmin } = require('../common/response');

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
        if (data[key] == null) continue;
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
      sql = `SELECT mv.*, m.time, m.location, m.pet_id FROM meetup_verifications mv LEFT JOIN MeetupRequest m ON m.meetup_id=mv.meetup_id ORDER BY mv.meetup_id DESC`;
    }
    const [rows] = await db.query(sql);
    const result = [];
    for (const row of rows) {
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
      sql = `SELECT mv.*, m.time, m.location, m.pet_id FROM meetup_verifications mv LEFT JOIN MeetupRequest m ON m.meetup_id=mv.meetup_id WHERE mv.meetup_id=?`;
    }
    const [rows] = await db.query(sql, [req.params.id]);
    if (!rows.length) return failure(res, 404, 'Record not found');
    if (!await permitted(req, rows[0])) return failure(res, 403, 'This record is private');
    return success(res, rows[0]);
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
    const [rows] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`, [req.params.id]);
    if (!rows.length) return failure(res, 404, 'Record not found');
    if (!await permitted(req, rows[0], true)) return failure(res, 403, 'You can only update your own record');
    const allowed = fields.filter(key => ![id, 'user_id', 'meetup_id','cnic_pic','proof_of_residence','payment_status'].includes(key) && req.body[key] !== undefined);
    const keys = isAdmin(req) ? allowed : allowed.filter(key => !['verification_status','adopter_verification_status','payment_status','payment_id'].includes(key));
    if (!keys.length) return failure(res, 400, 'No changes supplied');
    if (table === 'applications' && !isAdmin(req)) {
      req.body.verification_status = 'Pending';
      keys.push('verification_status');
    }
    if (table === 'meetup_verifications' && !isAdmin(req)) {
      req.body.adopter_verification_status = 'Pending';
      keys.push('adopter_verification_status');
    }
    const changes = Object.fromEntries(keys.map(key => [key,req.body[key]]));
    if (!await validLinks(req,res,{ ...rows[0],...changes, payment_status: changes.payment_status })) return;
    await db.query(`UPDATE ${table} SET ${keys.map(key => `${key}=?`).join(',')} WHERE ${id}=?`, [...keys.map(key => req.body[key]), req.params.id]);
    const [updated] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`, [req.params.id]);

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
    try {
      const meetupId = table === 'meetup_verifications' ? req.params.id : updated[0]?.meetup_id;
      if (meetupId) {
        await require('../meetup/adoption.service').checkAndAutoCompleteAdoption(meetupId);
      }
    } catch (_) {}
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
