const controller = require('../api/stray/stray.controller');
const router = require('../api/stray/stray.router');

// Explicit route registrations for compatibility
router.post('/:id/cancel-claim', controller.cancelClaim);
router.patch('/:id/cancel-claim', controller.cancelClaim);
router.put('/:id/cancel-claim', controller.cancelClaim);

router.post('/:id/release-claim', controller.cancelClaim);
router.patch('/:id/release-claim', controller.cancelClaim);
router.put('/:id/release-claim', controller.cancelClaim);

module.exports = router;
