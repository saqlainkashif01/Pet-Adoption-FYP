const pool = require("../../config/database");
const { attachAdopterTrustSummaries } = require("../common/adopter_trust");

module.exports = {
  // 1. Create User (Signup)
  createUser: (data, callBack) => {
    (async () => {
      const connection = await pool.promise().getConnection();
      try {
        await connection.beginTransaction();
        const roleLower = String(data.role || '').toLowerCase();
        const isNgo = roleLower === 'ngo';
        const verificationStatus = isNgo ? 'Pending' : (data.verification_status || 'Not Required');
        const isRescuer = isNgo ? 1 : (data.is_rescuer ? 1 : 0);
        const orgName = data.org_name || data.organization_name || null;
        const regNumber = data.registration_number || null;
        const docUrl = data.verification_doc_url || null;

        const [result] = await connection.query(
          `INSERT INTO users (name, email, phone_number, password, role, device_id, firebase_uid, is_rescuer, organization_name, org_name, registration_number, verification_doc_url, verification_status)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
          [
            data.name,
            data.email,
            data.phone_number || null,
            data.password,
            data.role,
            data.device_id || null,
            data.firebase_uid || null,
            isRescuer,
            orgName,
            orgName,
            regNumber,
            docUrl,
            verificationStatus
          ]
        );
        if (data.role === 'Adopter' || data.role === 'Donor' || roleLower === 'user') {
          const table = (data.role === 'Donor') ? 'donors' : 'adopters';
          const id = (data.role === 'Donor') ? 'donor_id' : 'adopter_id';
          await connection.query(`INSERT INTO ${table} (${id},name,location,is_active) VALUES (?,?,'',1)`,[result.insertId,data.name]);
        } else if (isNgo) {
          await connection.query(`INSERT IGNORE INTO donors (donor_id,name,location,is_active) VALUES (?,?,'',1)`,[result.insertId,orgName || data.name]);
          await connection.query(`INSERT IGNORE INTO adopters (adopter_id,name,location,is_active) VALUES (?,?,'',1)`,[result.insertId,orgName || data.name]);
        }
        await connection.commit();
        return result;
      } catch (error) { await connection.rollback(); throw error; }
      finally { connection.release(); }
    })().then(result => callBack(null,result),error => callBack(error));
  },

  // 2. Get User by Email (Login / Duplicate Check)
  getUserByEmail: (email, callBack) => {
    pool.query(
      `SELECT * FROM users WHERE email = ?`,
      [email],
      (error, results) => {
        if (error) {
          console.error("SQL Error in getUserByEmail:", error.sqlMessage);
          return callBack(error);
        }
        return callBack(null, results[0]);
      }
    );
  },

  // 3. Get User by Phone (Duplicate Check)
  getUserByPhone: (phone, callBack) => {
    pool.query(
      `SELECT * FROM users WHERE phone_number = ?`,
      [phone],
      (error, results) => {
        if (error) {
          console.error("SQL Error in getUserByPhone:", error.sqlMessage);
          return callBack(error);
        }
        return callBack(null, results[0]);
      }
    );
  },

  // 4. Get User by ID (Profile)
  getUserById: (id, callBack) => {
    pool.query(
      `SELECT u.user_id, u.name, u.email, u.phone_number, u.role, u.profile_image, u.device_id, u.is_rescuer, u.organization_name, u.org_name, u.registration_number, u.verification_doc_url, u.verification_status, uv.verification_status AS kyc_status, u.trust_status, u.is_adoption_restricted, u.trust_flag_reason, u.created_at
       FROM users u
       LEFT JOIN user_verifications uv ON uv.user_id = u.user_id
       WHERE u.user_id = ?`,
      [id],
      async (error, results) => {
        if (error) {
          console.error("SQL Error in getUserById:", error.sqlMessage);
          return callBack(error);
        }
        if (!results || !results.length) {
          return callBack(null, undefined);
        }
        try {
          const enriched = await attachAdopterTrustSummaries(pool.promise(), [results[0]], 'user_id');
          return callBack(null, enriched[0]);
        } catch (err) {
          return callBack(null, results[0]);
        }
      }
    );
  },

  // 5. Get All Users
  getUsers: (callBack) => {
    pool.query(
      `SELECT u.user_id, u.name, u.email, u.phone_number, u.role, u.profile_image, u.is_rescuer, u.organization_name, COALESCE(u.verification_status, uv.verification_status) AS verification_status, uv.verification_status AS kyc_status, u.trust_status, u.is_adoption_restricted, u.trust_flag_reason, u.created_at
       FROM users u
       LEFT JOIN user_verifications uv ON uv.user_id = u.user_id`,
      [],
      async (error, results) => {
        if (error) {
          console.error("SQL Error in getUsers:", error.sqlMessage);
          return callBack(error);
        }
        try {
          const enriched = await attachAdopterTrustSummaries(pool.promise(), results, 'user_id');
          return callBack(null, enriched);
        } catch (err) {
          return callBack(null, results);
        }
      }
    );
  },

  // 6. Update User
  updateUser: (data, callBack) => {
    (async () => {
      const keys = ['name','email','phone_number','role','device_id','is_rescuer','organization_name'].filter(key => data[key] != null);
      if (!keys.length) { const error = new Error('No changes supplied'); error.status=400; throw error; }
      const connection = await pool.promise().getConnection();
      try {
        await connection.beginTransaction();
        const [rows] = await connection.query('SELECT * FROM users WHERE user_id=? FOR UPDATE',[data.user_id]);
        if (!rows.length) { const error=new Error('User not found'); error.status=404; throw error; }
        const previous = rows[0];
        if (previous.firebase_uid && data.email != null && data.email.toLowerCase() !== previous.email.toLowerCase()) {
          const error=new Error('Changing the email of a Firebase-linked account requires a verified email-change flow'); error.status=409; throw error;
        }
        if (previous.role === 'Admin' && data.role != null && data.role !== 'Admin') {
          const [admins] = await connection.query("SELECT user_id FROM users WHERE role='Admin' FOR UPDATE");
          if (admins.length<=1) { const error=new Error('Keep at least one administrator account'); error.status=409; throw error; }
        }
        await connection.query(`UPDATE users SET ${keys.map(key => `${key}=?`).join(',')} WHERE user_id=?`,[...keys.map(key => data[key]),data.user_id]);
        const role = data.role ?? previous.role;
        if (['Adopter','Donor'].includes(role)) {
          const table = role === 'Adopter' ? 'adopters' : 'donors';
          const id = role === 'Adopter' ? 'adopter_id' : 'donor_id';
          await connection.query(`INSERT INTO ${table} (${id},name,location,is_active) VALUES (?,?,'',1) ON DUPLICATE KEY UPDATE name=VALUES(name)`,[data.user_id,data.name ?? previous.name]);
        }
        if (data.role != null && data.role !== previous.role) await connection.query('DELETE FROM refresh_sessions WHERE user_id=?',[data.user_id]);
        await connection.commit();
        return { affectedRows:1 };
      } catch (error) { await connection.rollback(); throw error; }
      finally { connection.release(); }
    })().then(result=>callBack(null,result),error=>callBack(error));
  },

  deleteUser: (data, callBack) => {
    (async () => {
      const connection=await pool.promise().getConnection();
      try {
        await connection.beginTransaction();
        const [users]=await connection.query('SELECT role FROM users WHERE user_id=? FOR UPDATE',[data.user_id]);
        if (!users.length) { const error=new Error('User not found'); error.status=404; throw error; }
        if (users[0].role === 'Admin') {
          const [admins]=await connection.query("SELECT user_id FROM users WHERE role='Admin' FOR UPDATE");
          if (admins.length<=1) { const error=new Error('Keep at least one administrator account'); error.status=409; throw error; }
        }
        const [linked]=await connection.query(`SELECT pet_id AS id FROM pets WHERE user_id=? OR donor_id=?
          UNION ALL SELECT meetup_id AS id FROM MeetupRequest WHERE adopter_id=? OR donor_id=?
          UNION ALL SELECT payment_id AS id FROM payments WHERE user_id=?
          UNION ALL SELECT request_id AS id FROM transfer_payment_requests WHERE donor_id=? OR adopter_id=? LIMIT 1`,Array(7).fill(data.user_id));
        if (linked.length) { const error=new Error('This account has pet, meetup or payment records. Disable its profile instead of deleting its history.'); error.status=409; throw error; }
        await connection.query('DELETE FROM Message WHERE sender_id=? OR receiver_id=?',[data.user_id,data.user_id]);
        for (const table of ['favorites','user_verifications','applications','adopter_preferences','refresh_sessions']) await connection.query(`DELETE FROM ${table} WHERE user_id=?`,[data.user_id]);
        await connection.query('DELETE FROM adopters WHERE adopter_id=?',[data.user_id]);
        await connection.query('DELETE FROM donors WHERE donor_id=?',[data.user_id]);
        await connection.query('DELETE FROM users WHERE user_id=?',[data.user_id]);
        await connection.commit();
        return { affectedRows:1 };
      } catch (error) { await connection.rollback(); throw error; }
      finally { connection.release(); }
    })().then(result=>callBack(null,result),error=>callBack(error));
  }
};
