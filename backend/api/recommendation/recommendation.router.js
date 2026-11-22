const router = require('express').Router();
const db = require('../../config/database').promise();
const pets = require('../pet/pet.store');
const { success, failure } = require('../common/response');
const { rank, match } = require('./matching');

router.use(require('../auth/token_validation').checkToken);

router.get('/', async (req, res) => {
  if (!['adopter', 'donor', 'ngo'].includes(String(req.user.role).toLowerCase())) {
    return failure(res, 403, 'Recommendations are for adopters and donors');
  }

  const [preferences] = await db.query(
    'SELECT * FROM adopter_preferences WHERE user_id=? AND is_completed=1 LIMIT 1',
    [req.user.id]
  );
  if (!preferences.length) {
    return success(res, { questionnaire_required: true, items: [] });
  }

  // Fetch adopter's existing favorites for behavioral re-ranking
  const [favorites] = await db.query(
    'SELECT f.pet_id, p.category, COALESCE(a.type_name, p.category) AS animal, p.breed, p.care_profile ' +
      'FROM favorites f JOIN pets p ON f.pet_id=p.pet_id LEFT JOIN animaltypes a ON a.type_id=p.type_id WHERE f.user_id=?',
    [req.user.id]
  );

  const [rows] = await db.query(
    pets.select +
      " WHERE p.is_approved='Approved' AND p.is_live=1 AND LOWER(COALESCE(p.status, 'available')) NOT IN ('adopted') AND COALESCE(p.is_adopted, 0) = 0 AND p.user_id<>?",
    [req.user.id]
  );

  const limit = Math.min(50, Math.max(1, Number.parseInt(req.query.limit, 10) || 12));
  const ranked = rank(preferences[0], rows, favorites);

  return success(res, {
    questionnaire_required: false,
    algorithm: 'hybrid-cosine-behavioral-v2',
    items: ranked.slice(0, limit).map(row => ({
      ...row,
      pet: pets.present(req, row.pet),
    })),
  });
});

router.get('/:petId', async (req, res) => {
  if (!['adopter', 'donor', 'ngo'].includes(String(req.user.role).toLowerCase())) {
    return failure(res, 403, 'Recommendations are for adopters and donors');
  }

  const petId = req.params.petId;
  const petRow = await pets.find(petId);
  if (!petRow) {
    return failure(res, 404, 'Pet not found');
  }

  const [preferences] = await db.query(
    'SELECT * FROM adopter_preferences WHERE user_id=? AND is_completed=1 LIMIT 1',
    [req.user.id]
  );
  if (!preferences.length) {
    return success(res, {
      questionnaire_required: true,
      pet: pets.present(req, petRow),
      match: null,
    });
  }

  const [favorites] = await db.query(
    'SELECT f.pet_id, p.category, COALESCE(a.type_name, p.category) AS animal, p.breed, p.care_profile ' +
      'FROM favorites f JOIN pets p ON f.pet_id=p.pet_id LEFT JOIN animaltypes a ON a.type_id=p.type_id WHERE f.user_id=?',
    [req.user.id]
  );

  const matchResult = match(preferences[0], petRow, favorites);

  return success(res, {
    questionnaire_required: false,
    pet: pets.present(req, petRow),
    match: matchResult,
  });
});

module.exports = router;
