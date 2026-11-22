const router = require("express").Router();
const db = require('../../config/database').promise();
const pets = require('../pet/pet.store');
const { failure,isAdmin } = require('../common/response');
router.use(require('../auth/token_validation').checkToken);
router.use(async (req,res,next) => {
  if (req.method === 'GET' && req.path === '/') {
    if (!isAdmin(req)) return failure(res,403,'Only administrators can list all health records');
    return next();
  }
  let petId = req.body?.pet_id;
  const petMatch = req.path.match(/^\/pet\/([^/]+)$/);
  if (petMatch) petId = petMatch[1];
  else if (req.method !== 'POST') {
    const healthId = req.body?.health_id || req.path.split('/')[1];
    const [rows] = await db.query('SELECT pet_id FROM healthinfo WHERE health_id=?',[healthId]);
    if (!rows.length) return failure(res,404,'Health record not found');
    if (petId != null && String(petId) !== String(rows[0].pet_id)) return failure(res,400,'A health record cannot be moved to another pet');
    petId = rows[0].pet_id;
  }
  const pet = await pets.find(petId);
  if (!pet) return failure(res,404,'Pet not found');
  const owns = isAdmin(req) || String(pet.user_id || pet.donor_id) === String(req.user.id);
  if (req.method !== 'GET' && !owns) return failure(res,403,'You can only change health records for your own pets');
  if (req.method === 'GET' && !owns && String(pet.is_approved || '').toLowerCase() !== 'approved') return failure(res,404,'Pet not found');
  req.healthPet = pet;
  next();
});
const {createHealthInfo,getHealthInfoByPetId,getHealthInfoById,getAllHealthInfo,updateHealthInfo,deleteHealthInfo} = require("./healthinfo.controller");

router.post("/", createHealthInfo);
router.get("/", getAllHealthInfo);
router.get("/:id", getHealthInfoById);
router.patch("/", updateHealthInfo);
router.delete("/:id", deleteHealthInfo);
router.get("/pet/:pet_id",getHealthInfoByPetId);
module.exports = router;
