const router = require("express").Router();
const auth = require('../auth/token_validation');
router.use(auth.checkToken, require('../auth/permissions').adminWrites);
const { checkToken } = require("../auth/token_validation");
const { create, findAll, findOne, update, remove,bulkInsert } = require("./vaccination.controller");

router.post("/", checkToken,create);
router.get("/", checkToken, findAll);
router.get('/animal/:id', checkToken, async (req, res) => {
  const [rows] = await require('../../config/database')
    .promise()
    .query(
      `SELECT v.*, COALESCE(at.type_name, 'General') AS animal
       FROM vaccinations v
       LEFT JOIN animaltypes at ON v.animal_id = at.type_id
       WHERE v.animal_id = ? OR v.animal_id IS NULL
       ORDER BY v.animal_id IS NULL ASC, v.name ASC`,
      [req.params.id]
    );
  return require('../common/response').success(res, rows);
});
router.get("/:id", checkToken, findOne);
router.patch("/", checkToken, update);
router.delete("/:id", checkToken, remove);
router.post("/bulk", checkToken, bulkInsert);

module.exports = router;
