const router = require('express').Router();
const { checkToken } = require('../auth/token_validation');
const controller = require('./admin.controller');

router.use(checkToken);

router.get('/ngos', controller.getNgos);
router.patch('/verify-ngo/:id', controller.verifyNgo);

module.exports = router;
