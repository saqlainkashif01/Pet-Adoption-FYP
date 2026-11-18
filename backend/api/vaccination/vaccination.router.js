const router = require("express").Router();
const auth = require('../auth/token_validation');
router.use(auth.checkToken, require('../auth/permissions').adminWrites);
const { checkToken } = require("../auth/token_validation");
const { create, findAll, findOne, update, remove,bulkInsert } = require("./vaccination.controller");

router.post("/", checkToken,create);
router.get("/", checkToken, findAll);
router.get('/animal/:id', checkToken, async (req, res) => {
  const [rows] = await require('../../config/database').promise().query('SELECT * FROM vaccinations WHERE animal_id=?', [req.params.id]);
  return require('../common/response').success(res, rows);
});
router.get("/:id", checkToken, findOne);
router.patch("/", checkToken, update);
router.delete("/:id", checkToken, remove);
router.post("/bulk", checkToken, bulkInsert);

module.exports = router;
