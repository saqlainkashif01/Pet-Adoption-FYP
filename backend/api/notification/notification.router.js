const router = require('express').Router();
const { checkToken } = require('../auth/token_validation');
const controller = require('./notification.controller');

router.use(checkToken);

router.get('/', controller.getNotifications);
router.patch('/read-all', controller.markAllRead);
router.patch('/:id/read', controller.markSingleRead);

module.exports = router;
