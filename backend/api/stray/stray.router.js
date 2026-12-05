const router = require('express').Router();
const { checkToken } = require('../auth/token_validation');
const upload = require('../middleware/upload');
const controller = require('./stray.controller');

function maybeUploadImage(req, res, next) {
  if (req.is('multipart/form-data')) {
    return upload.single('image')(req, res, (err) => {
      if (err) return next(err);
      next();
    });
  }
  return next();
}

router.use(checkToken);

// Proximity feed & report creation
router.get('/', controller.getReports);
router.post('/', maybeUploadImage, controller.createReport);
router.get('/:id', controller.getReportById);

// Custody claiming & rescue verification
router.patch('/:id/claim', controller.claimReport);
router.post('/:id/claim', controller.claimReport);
router.put('/:id/claim', controller.claimReport);

router.post('/:id/cancel-claim', controller.cancelClaim);
router.patch('/:id/cancel-claim', controller.cancelClaim);
router.put('/:id/cancel-claim', controller.cancelClaim);
router.delete('/:id/cancel-claim', controller.cancelClaim);

router.post('/:id/release-claim', controller.cancelClaim);
router.patch('/:id/release-claim', controller.cancelClaim);
router.put('/:id/release-claim', controller.cancelClaim);

router.post('/:id/reopen', controller.reopenReport);

router.patch('/:id/rescue', maybeUploadImage, controller.markRescued);
router.post('/:id/rescue', maybeUploadImage, controller.markRescued);
router.put('/:id/rescue', maybeUploadImage, controller.markRescued);

// Conversion to standard pet adoption listing
router.post('/:id/convert-to-adoption', controller.convertToAdoption);
router.post('/:id/convert-to-pet', controller.convertToAdoption);

// Admin Moderation
router.patch('/:id/admin-close', controller.adminClose);
router.patch('/:id/dismiss', controller.dismissReport);

module.exports = router;
