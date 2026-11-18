const express = require('express');
const router = express.Router();
const preferenceController = require('./preference.controller');

// 1. Correctly import the validation file from the auth folder
// Note: We are importing 'checkToken' which is the standard function name for this file
const { checkToken } = require('../auth/token_validation');

// 2. Secure the routes using checkToken
router.post('/', checkToken, preferenceController.savePreference);
router.get('/', checkToken, preferenceController.getPreference);
router.delete('/', checkToken, preferenceController.deletePreference);

module.exports = router;