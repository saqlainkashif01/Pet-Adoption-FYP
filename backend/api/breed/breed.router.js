const router = require("express").Router();
const auth = require('../auth/token_validation');
const { adminWrites } = require('../auth/permissions');
router.use(auth.checkToken);
const { addBreed, getAllBreeds, getBreedById, updateBreed, deleteBreed, bulkBreedInsert } = require("./breed.controller");

router.post("/", addBreed);
router.get("/", getAllBreeds);
router.get('/animal/:id', async (req, res) => {
  const [rows] = await require('../../config/database').promise().query(`SELECT b.breed_id,
    b.type_id AS animal_id, b.breed_name AS name, a.type_name AS animal
    FROM breeds b JOIN animaltypes a ON a.type_id=b.type_id
    WHERE b.type_id=?
    ORDER BY
      CASE
        WHEN LOWER(a.type_name) IN ('dog', 'cat') AND LOWER(b.breed_name) = 'mixed breed' THEN 0
        ELSE 1
      END ASC,
      b.breed_name ASC`, [req.params.id]);
  return require('../common/response').success(res, rows);
});
router.get("/:id", getBreedById);
router.patch("/", adminWrites, updateBreed);
router.delete("/:id", adminWrites, deleteBreed);
router.post("/bulk", adminWrites, bulkBreedInsert);

module.exports = router;
