const db = require('../../config/database').promise();
async function requireCompleted(res, userId) {
  const [rows] = await db.query('SELECT preference_id FROM adopter_preferences WHERE user_id=? AND is_completed=1 LIMIT 1', [userId]);
  if (rows.length) return true;
  res.status(409).json({ success: false, errorCode: 'QUESTIONNAIRE_REQUIRED', message: 'Complete your lifestyle questionnaire before requesting adoption or a meetup.' });
  return false;
}
module.exports = requireCompleted;
