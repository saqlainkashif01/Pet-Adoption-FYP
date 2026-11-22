const router = require('express').Router();
const upload = require('../middleware/upload');
const { registerUser, checkAvailability } = require('../users/user.controller');
const { forgotPassword, resetPassword } = require('./password_reset');
const { addUserValdation } = require('../../validation/users/user.validation');
const { failure, success, fileUrl } = require('../common/response');

// Middleware to handle optional certificate upload during multipart registration
function maybeUploadDoc(req, res, next) {
  if (req.is('multipart/form-data')) {
    return upload.single('certificate')(req, res, (err) => {
      if (err) {
        // Try fallback field name 'image' or 'doc'
        return upload.single('image')(req, res, (err2) => {
          if (err2) return next(err2);
          if (req.file) {
            req.body.verification_doc_url = `/uploads/${req.file.filename}`;
          }
          next();
        });
      }
      if (req.file) {
        req.body.verification_doc_url = `/uploads/${req.file.filename}`;
      }
      next();
    });
  }
  return next();
}

// Admin accounts are seeded, never self-registered.
const blockAdminSignup = (req, res, next) =>
  String(req.body?.role || '').trim().toLowerCase() === 'admin'
    ? failure(res, 403, 'Admin accounts cannot be created through public sign up')
    : next();

// Dedicated certificate document upload endpoint for pre-registration uploads
router.post('/upload-doc', upload.single('certificate'), (req, res) => {
  if (!req.file) {
    return upload.single('image')(req, res, (err) => {
      if (err || !req.file) return failure(res, 400, 'Choose a certificate image to upload');
      const relative = `/uploads/${req.file.filename}`;
      return success(res, { url: relative, full_url: fileUrl(req, relative) });
    });
  }
  const relative = `/uploads/${req.file.filename}`;
  return success(res, { url: relative, full_url: fileUrl(req, relative) });
});

router.post('/check-availability', checkAvailability);
router.post('/forgot-password', forgotPassword);
router.post('/reset-password', resetPassword);
router.post('/register', maybeUploadDoc, blockAdminSignup, addUserValdation, registerUser);
router.post('/signup', maybeUploadDoc, blockAdminSignup, addUserValdation, registerUser);

module.exports = router;
