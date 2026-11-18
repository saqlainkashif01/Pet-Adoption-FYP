const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const db = require('../../config/database').promise();
const { failure,success } = require('../common/response');
const digest = token => crypto.createHash('sha256').update(token).digest('hex');
const generateAccessToken = user => jwt.sign(user,process.env.ACCESS_TOKEN_SECRET,{ expiresIn:'1h',algorithm:'HS256' });
async function generateRefreshToken(user,connection=db) {
  await connection.query('DELETE FROM refresh_sessions WHERE expires_at<=NOW()');
  const token = jwt.sign(user,process.env.REFRESH_TOKEN_SECRET,{ expiresIn:'30d',algorithm:'HS256',jwtid:crypto.randomUUID() });
  await connection.query('INSERT INTO refresh_sessions (token_hash,user_id,expires_at) VALUES (?,?,DATE_ADD(NOW(),INTERVAL 30 DAY))',[digest(token),user.id]);
  return token;
}
async function refreshTokenHandler(req,res) {
  const token = req.body.RefreshToken || req.body.refreshToken;
  if (typeof token !== 'string' || !token) return failure(res,401,'Refresh token required');
  let payload;
  try { payload = jwt.verify(token,process.env.REFRESH_TOKEN_SECRET,{ algorithms:['HS256'] }); }
  catch { return failure(res,401,'Invalid refresh token'); }
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();
    const [sessions] = await connection.query('SELECT user_id FROM refresh_sessions WHERE token_hash=? AND expires_at>NOW() FOR UPDATE',[digest(token)]);
    if (!sessions.length) { await connection.rollback(); return failure(res,401,'Session expired; sign in again'); }
    const [users] = await connection.query('SELECT user_id,email,role FROM users WHERE user_id=?',[sessions[0].user_id]);
    if (!users.length) { await connection.rollback(); return failure(res,401,'Account unavailable'); }
    const user = { id:users[0].user_id,email:users[0].email,role:users[0].role };
    await connection.query('DELETE FROM refresh_sessions WHERE token_hash=?',[digest(token)]);
    const refreshToken = await generateRefreshToken(user,connection);
    const accessToken = generateAccessToken(user);
    await connection.commit();
    return success(res,{ accessToken,refreshToken,expiresIn:'3600' });
  } catch (error) { await connection.rollback(); throw error; }
  finally { connection.release(); }
}
async function logout(req,res) {
  const token = req.body.token || req.body.RefreshToken || req.body.refreshToken;
  if (typeof token === 'string' && token) await db.query('DELETE FROM refresh_sessions WHERE token_hash=?',[digest(token)]);
  return success(res,{ logged_out:true });
}
module.exports = { generateAccessToken,generateRefreshToken,refreshTokenHandler,logout };
