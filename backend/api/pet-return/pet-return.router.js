const router = require('express').Router();
const { checkToken } = require('../auth/token_validation');
const controller = require('./pet-return.controller');
const upload = require('../middleware/upload');

// All endpoints require valid JWT authentication
router.use(checkToken);

// Photo upload endpoint
router.post('/upload-photo', upload.single('image'), controller.uploadPhoto);

// Adopter endpoints
router.post('/', controller.submitRequest);
router.get('/my', controller.getMyRequests);
router.put('/:id/listing-info', controller.updateListingInfo);
router.patch('/:id/listing-info', controller.updateListingInfo);
router.post('/:id/confirm-handover', upload.single('image'), controller.confirmHandover);

// Donor endpoints
router.get('/donor/previously-donated', controller.getDonorPreviouslyDonatedPets);
router.get('/donor', controller.getDonorRequests);
router.post('/:id/donor-response', controller.donorResponse);

// Admin endpoints
router.get('/admin', controller.getAdminRequests);
router.patch('/admin/:id/review', controller.adminReview);
router.post('/admin/:id/finalize', controller.adminFinalize);

// Specific request lookup
router.get('/:id', controller.getRequestById);

module.exports = router;
