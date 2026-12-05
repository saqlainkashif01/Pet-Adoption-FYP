const {
    registerUser,
    getAllUsers,
    getUserById,
    updateUser,
    deleteUser,
    login,
    getUserByEmail,
    checkAvailability
} = require("./user.controller");

const { addUserValdation } = require("../../validation/users/user.validation");
const { refreshTokenHandler, logout } = require("../auth/refresh_token");
const { forgotPassword, resetPassword } = require("../auth/password_reset");
const router = require("express").Router();
const db = require('../../config/database').promise();
const upload = require('../middleware/upload');
const { success, failure, isAdmin, normalizeMedia, fileUrl } = require('../common/response');
const { attachAdopterTrustSummaries } = require('../common/adopter_trust');
const { checkToken } = require("../auth/token_validation");

function maybeUploadDoc(req, res, next) {
  if (req.is('multipart/form-data')) {
    return upload.single('certificate')(req, res, (err) => {
      if (err) {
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
router.post("/", maybeUploadDoc, blockAdminSignup, addUserValdation, registerUser);
router.post("/register", maybeUploadDoc, blockAdminSignup, addUserValdation, registerUser);
router.post('/upload-ngo-doc', upload.single('certificate'), (req, res) => {
  const notifyDocUploaded = () => {
    try {
      const { notifyAdmins } = require('../notification/notification.service');
      notifyAdmins({
        title: 'New NGO Document Uploaded',
        message: 'An NGO submitted or updated their official registration document.',
        type: 'kyc'
      }).catch(() => {});
    } catch (_) {}
  };

  if (!req.file) {
    return upload.single('image')(req, res, (err) => {
      if (err || !req.file) return failure(res, 400, 'Choose a certificate image to upload');
      notifyDocUploaded();
      const relative = `/uploads/${req.file.filename}`;
      return success(res, { url: relative, full_url: fileUrl(req, relative) });
    });
  }
  notifyDocUploaded();
  const relative = `/uploads/${req.file.filename}`;
  return success(res, { url: relative, full_url: fileUrl(req, relative) });
});
router.get("/", checkToken, getAllUsers);

// 2. ADD THIS ROUTE HERE (This fixes the /api/users/email 404 error)
router.post("/email", checkToken, getUserByEmail);
router.get('/profile/:id', checkToken, async (req, res) => {
  const [rows] = await db.query(`SELECT u.user_id, u.name, u.email, u.role, u.is_rescuer, u.organization_name,
    COALESCE(u.org_name, u.organization_name) AS org_name,
    u.registration_number, u.verification_doc_url,
    COALESCE(u.verification_status, uv.verification_status, 'Not Required') AS verification_status,
    uv.verification_status AS kyc_status,
    COALESCE(u.trust_status, 'trusted') AS trust_status,
    COALESCE(u.is_adoption_restricted, 0) AS is_adoption_restricted,
    u.trust_flag_reason,
    a.adopter_id, d.donor_id,
    COALESCE(d.location,a.location,'Default Location') AS location,
    COALESCE(d.is_active,a.is_active,1) AS is_active
    FROM users u LEFT JOIN adopters a ON a.adopter_id=u.user_id
    LEFT JOIN donors d ON d.donor_id=u.user_id
    LEFT JOIN user_verifications uv ON uv.user_id=u.user_id WHERE u.user_id=?`, [req.params.id]);
  if (!rows.length) return failure(res, 404, 'User not found');
  const enriched = await attachAdopterTrustSummaries(db, rows, 'user_id');
  return success(res, normalizeMedia(req, enriched[0]));
});
router.post('/upload-profile/:id', checkToken, (req, res, next) => {
  if (!isAdmin(req) && String(req.user.id) !== req.params.id) return failure(res, 403, 'You can only change your own image');
  next();
}, upload.single('image'), async (req, res) => {
  if (!req.file) return failure(res, 400, 'Choose an image to upload');
  const profile_image = `/uploads/${req.file.filename}`;
  await db.query('UPDATE users SET profile_image=? WHERE user_id=?', [profile_image, req.params.id]);
  return success(res, { user_id: req.params.id, profile_image });
});
for (const [route, field] of [['upload-cnic','cnic_pic'], ['upload-cnic-back','cnic_back_pic'], ['upload-bill','proof_of_residence']]) {
  router.post(`/${route}/:id`, checkToken, (req, res, next) => {
    if (!isAdmin(req) && String(req.user.id) !== req.params.id) return failure(res, 403, 'This verification is private');
    next();
  }, upload.single('image'), async (req, res) => {
    if (!req.file) return failure(res, 400, 'Choose an image to upload');
    await db.query(`INSERT INTO user_verifications (user_id,${field}) VALUES (?,?)
      ON DUPLICATE KEY UPDATE ${field}=VALUES(${field}),verification_status='Pending',rejection_reason=NULL`, [req.params.id, `/uploads/${req.file.filename}`]);
    await db.query("UPDATE meetup_verifications SET adopter_verification_status='Pending' WHERE verification_id IN (SELECT verification_id FROM user_verifications WHERE user_id=?)",[req.params.id]);

    try {
      const { notifyAdmins } = require('../notification/notification.service');
      notifyAdmins({
        title: 'New CNIC Document Uploaded',
        message: `User #${req.params.id} uploaded identity verification document (${field.replace(/_/g, ' ')}).`,
        type: 'kyc',
        referenceId: req.params.id
      }).catch(() => {});
    } catch (_) {}

    const [rows] = await db.query('SELECT * FROM user_verifications WHERE user_id=?', [req.params.id]);
    return success(res, normalizeMedia(req, rows[0]));
  });
}

router.get("/:id", checkToken, getUserById);
router.get("/id/:id", checkToken, getUserById); // Support both /api/users/5 and /api/users/id/5
router.patch("/", checkToken, updateUser);
router.delete("/", checkToken, deleteUser);
router.post("/login", login);
router.post("/check-availability", checkAvailability);
router.post("/forgot-password", forgotPassword);
router.post("/reset-password", resetPassword);
router.post("/token", refreshTokenHandler);
router.post("/logout", logout);

module.exports = router;
