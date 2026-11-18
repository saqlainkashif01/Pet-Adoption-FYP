const { verify } = require('jsonwebtoken');
const db = require('../../config/database').promise();
const { failure } = require('../common/response');

async function checkToken(req, res, next) {
  const match = /^Bearer ([^\s]+)$/i.exec(req.get('authorization') || '');
  if (!match) return failure(res, 401, 'Sign in to continue');
  let payload;
  try { payload = verify(match[1], process.env.ACCESS_TOKEN_SECRET, { algorithms: ['HS256'] }); }
  catch { return failure(res, 401, 'Your session has expired. Sign in again'); }
  if (!payload.id) return failure(res, 401, 'Invalid session');
  try {
    // Resolve current roles and reject tokens belonging to deleted accounts.
    const [rows] = await db.query(`SELECT u.user_id,u.email,u.role,CASE WHEN u.role='Adopter' THEN a.is_active WHEN u.role='Donor' THEN d.is_active ELSE 1 END AS active FROM users u LEFT JOIN adopters a ON a.adopter_id=u.user_id LEFT JOIN donors d ON d.donor_id=u.user_id WHERE u.user_id=?`, [payload.id]);
    if (!rows.length) return failure(res, 401, 'Your account is no longer available');
    if (rows[0].active === 0) return failure(res,403,'This account has been disabled; contact support');
    req.user = { id: rows[0].user_id, email: rows[0].email, role: rows[0].role };
    next();
  } catch (error) { next(error); }
}
module.exports = { checkToken };
