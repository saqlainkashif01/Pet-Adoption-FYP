const router = require("express").Router();
const auth = require('../auth/token_validation');
router.use(auth.checkToken, require('../auth/permissions').adminWrites);
const {
  addAnimal,
  getAnimals,
  getAnimal,
  editAnimal,
  removeAnimal,
  addAnimalsBulk
} = require("./animal.controller");

const { checkToken } = require("../auth/token_validation");

router.post("/", checkToken, addAnimal);
router.get("/", checkToken, getAnimals);
router.get("/:id", checkToken, getAnimal);
router.patch("/", checkToken, editAnimal);
router.delete("/:id", checkToken, removeAnimal);
router.post("/bulk", checkToken, addAnimalsBulk);

module.exports = router;
