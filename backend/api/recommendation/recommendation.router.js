const router = require('express').Router();
const db = require('../../config/database').promise();
const pets = require('../pet/pet.store');
const { success, failure } = require('../common/response');
const { rank } = require('./matching');
router.use(require('../auth/token_validation').checkToken);
router.get('/', async (req, res) => {
  if (!['adopter', 'donor'].includes(String(req.user.role).toLowerCase())) return failure(res, 403, 'Recommendations are for adopters and donors');
  const [preferences] = await db.query('SELECT * FROM adopter_preferences WHERE user_id=? AND is_completed=1 LIMIT 1', [req.user.id]);
  if (!preferences.length) return success(res, { questionnaire_required: true, items: [] });
  const [rows] = await db.query(
    pets.select +
    " WHERE p.is_approved='Approved' AND p.is_live=1 AND LOWER(COALESCE(p.status, 'available')) NOT IN ('adopted') AND COALESCE(p.is_adopted, 0) = 0 AND p.user_id<>?",
    [req.user.id]
  );
  const limit = Math.min(50, Math.max(1, Number.parseInt(req.query.limit, 10) || 12));
  return success(res, { questionnaire_required: false, algorithm: 'lifestyle-v1', items: rank(preferences[0], rows).slice(0, limit).map(row => ({ ...row, pet: pets.present(req, row.pet) })) });
});
module.exports = router;
