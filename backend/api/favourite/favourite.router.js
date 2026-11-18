const router = require('express').Router();
const db = require('../../config/database').promise();
const pets = require('../pet/pet.store');
const { checkToken } = require('../auth/token_validation');
const { success, failure, isAdmin } = require('../common/response');
router.use(checkToken);
async function present(req, rows) {
  const result = [];
  for (const row of rows) {
    const pet = await pets.find(row.pet_id);
    if (pet && (isAdmin(req) || String(pet.user_id) === String(req.user.id) || (pet.is_approved === 'Approved' && Boolean(pet.is_live)))) result.push({ ...row, fav_id: row.favorite_id, pet: pets.present(req, pet) });
  }
  return result;
}
router.get('/', async (req, res) => {
  const [rows] = await db.query('SELECT * FROM favorites' + (isAdmin(req) ? '' : ' WHERE user_id=?'), isAdmin(req) ? [] : [req.user.id]);
  return success(res, await present(req, rows));
});
router.get('/user/:id', async (req, res) => {
  if (!isAdmin(req) && String(req.user.id) !== req.params.id) return failure(res, 403, 'Favourites are private');
  const [rows] = await db.query('SELECT * FROM favorites WHERE user_id=?', [req.params.id]);
  return success(res, await present(req, rows));
});
router.post('/', async (req, res) => {
  const pet = await pets.find(req.body.pet_id);
  if (!pet || ((pet.is_approved !== 'Approved' || !pet.is_live) && String(pet.user_id) !== String(req.user.id) && !isAdmin(req))) return failure(res, 404, 'Pet not found');
  if (!isAdmin(req) && (String(pet.user_id) === String(req.user.id) || String(pet.donor_id) === String(req.user.id))) return failure(res, 400, 'Cannot favorite your own listing');
  const [existing] = await db.query('SELECT * FROM favorites WHERE user_id=? AND pet_id=? LIMIT 1', [req.user.id, req.body.pet_id]);
  if (existing.length) return success(res, (await present(req, existing))[0]);
  const [result] = await db.query('INSERT INTO favorites (user_id,pet_id) VALUES (?,?) ON DUPLICATE KEY UPDATE favorite_id=LAST_INSERT_ID(favorite_id)', [req.user.id, req.body.pet_id]);
  const [rows] = await db.query('SELECT * FROM favorites WHERE favorite_id=?', [result.insertId]);
  return success(res, (await present(req, rows))[0], 201);
});
router.delete('/pet/:id', async (req, res) => {
  await db.query('DELETE FROM favorites WHERE user_id=? AND pet_id=?', [req.user.id, req.params.id]);
  return success(res, { pet_id: req.params.id });
});
router.get('/:id', async (req, res) => {
  const [rows] = await db.query('SELECT * FROM favorites WHERE favorite_id=?', [req.params.id]);
  if (!rows.length) return failure(res, 404, 'Favourite not found');
  if (!isAdmin(req) && String(rows[0].user_id) !== String(req.user.id)) return failure(res, 403, 'Favourites are private');
  return success(res, (await present(req, rows))[0]);
});
router.delete('/:id', async (req, res) => {
  await db.query('DELETE FROM favorites WHERE favorite_id=?' + (isAdmin(req) ? '' : ' AND user_id=?'), isAdmin(req) ? [req.params.id] : [req.params.id, req.user.id]);
  return success(res, { fav_id: req.params.id });
});
module.exports = router;
