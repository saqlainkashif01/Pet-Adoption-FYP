const jwt = require('jsonwebtoken');
function issue(result, userId) {
  return jwt.sign({ purpose: 'pet-recognition', owner: String(userId), result }, process.env.ACCESS_TOKEN_SECRET, { algorithm: 'HS256', expiresIn: '2h', audience: 'pet-recognition' });
}
function read(token, userId) {
  if (!token) return null;
  try {
    const data = jwt.verify(token, process.env.ACCESS_TOKEN_SECRET, { algorithms: ['HS256'], audience: 'pet-recognition' });
    return data.purpose === 'pet-recognition' && data.owner === String(userId) ? data.result : null;
  } catch { return null; }
}
module.exports = { issue, read };
