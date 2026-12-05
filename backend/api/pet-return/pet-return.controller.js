const { success, failure, isAdmin } = require('../common/response');
const service = require('./pet-return.service');
const {
  submitReturnSchema,
  donorResponseSchema,
  adminReviewSchema,
  finalizeSchema,
  updateListingSchema
} = require('./pet-return.validation');

module.exports = {
  // Adopter: Submit return / rehoming request
  submitRequest: async (req, res) => {
    try {
      const { error, value } = submitReturnSchema.validate(req.body);
      if (error) {
        return failure(res, 400, error.details[0].message);
      }

      const adopterId = req.user.id;
      const result = await service.submitReturnRequest({
        adopterId,
        petId: value.pet_id,
        requestType: value.request_type,
        reason: value.reason,
        description: value.description,
        additionalInfo: value.additional_info,
        photos: value.photos,
        listingData: value.listing_data
      });

      if (result.error) {
        return failure(res, result.status || 400, result.message);
      }

      return success(res, result, 201);
    } catch (err) {
      return failure(res, 500, 'Failed to submit return request: ' + err.message);
    }
  },

  // Adopter: View my return/rehoming requests
  getMyRequests: async (req, res) => {
    try {
      const adopterId = req.user.id;
      const list = await service.getAdopterRequests(adopterId);
      return success(res, list);
    } catch (err) {
      return failure(res, 500, 'Failed to retrieve your return requests: ' + err.message);
    }
  },

  // Adopter: Update listing info when 'Listing Information Required'
  updateListingInfo: async (req, res) => {
    try {
      const { error, value } = updateListingSchema.validate(req.body);
      if (error) {
        return failure(res, 400, error.details[0].message);
      }

      const requestId = Number(req.params.id);
      const adopterId = req.user.id;

      const result = await service.updateListingInfo({
        requestId,
        adopterId,
        listingData: value.listing_data,
        photos: value.photos
      });

      if (result.error) {
        return failure(res, result.status || 400, result.message);
      }

      return success(res, result);
    } catch (err) {
      return failure(res, 500, 'Failed to update listing information: ' + err.message);
    }
  },

  // Donor: View previously donated pets & their return requests (private fields stripped)
  getDonorRequests: async (req, res) => {
    try {
      const donorId = req.user.id;
      const list = await service.getDonorRequests(donorId);
      return success(res, list);
    } catch (err) {
      return failure(res, 500, 'Failed to retrieve donor return requests: ' + err.message);
    }
  },

  // Donor: View previously donated pets with complete history
  getDonorPreviouslyDonatedPets: async (req, res) => {
    try {
      const donorId = req.user.id;
      const list = await service.getDonorPreviouslyDonatedPets(donorId);
      return success(res, list);
    } catch (err) {
      return failure(res, 500, 'Failed to retrieve previously donated pets: ' + err.message);
    }
  },

  // Upload photo for return/rehoming request or handover proof
  uploadPhoto: async (req, res) => {
    try {
      if (!req.file) {
        return failure(res, 400, 'No image file uploaded');
      }
      const photoUrl = `/uploads/${req.file.filename}`;
      return success(res, { photo_url: photoUrl });
    } catch (err) {
      return failure(res, 500, 'Failed to upload photo: ' + err.message);
    }
  },

  // Donor: Accept or decline return request
  donorResponse: async (req, res) => {
    try {
      const { error, value } = donorResponseSchema.validate(req.body);
      if (error) {
        return failure(res, 400, error.details[0].message);
      }

      const requestId = Number(req.params.id);
      const donorId = req.user.id;
      const note = value.note || value.donor_response_note || '';

      const result = await service.respondToReturnRequest({
        requestId,
        donorId,
        response: value.response,
        note
      });

      if (result.error) {
        return failure(res, result.status || 400, result.message);
      }

      return success(res, result);
    } catch (err) {
      return failure(res, 500, 'Failed to process donor response: ' + err.message);
    }
  },

  // Adopter / Donor / Admin: Confirm physical handover
  confirmHandover: async (req, res) => {
    try {
      const requestId = Number(req.params.id);
      const photoUrl = req.body.photo_url || req.body.proof_pic || null;

      const result = await service.confirmHandover({
        requestId,
        user: req.user,
        photoUrl
      });

      if (result.error) {
        return failure(res, result.status || 400, result.message);
      }

      return success(res, result);
    } catch (err) {
      return failure(res, 500, 'Failed to confirm handover: ' + err.message);
    }
  },

  // Admin: View all return requests (filterable)
  getAdminRequests: async (req, res) => {
    try {
      if (!isAdmin(req)) {
        return failure(res, 403, 'Administrator access required');
      }

      const { request_type, status, search } = req.query;
      const list = await service.getAdminRequests({
        requestType: request_type,
        status,
        search
      });

      return success(res, list);
    } catch (err) {
      return failure(res, 500, 'Failed to retrieve admin return requests: ' + err.message);
    }
  },

  // Admin: Review state transition
  adminReview: async (req, res) => {
    try {
      if (!isAdmin(req)) {
        return failure(res, 403, 'Administrator access required');
      }

      const { error, value } = adminReviewSchema.validate(req.body);
      if (error) {
        return failure(res, 400, error.details[0].message);
      }

      const requestId = Number(req.params.id);
      const adminId = req.user.id;

      const result = await service.adminReview({
        requestId,
        adminId,
        action: value.action,
        notes: value.admin_notes || value.reason
      });

      if (result.error) {
        return failure(res, result.status || 400, result.message);
      }

      return success(res, result);
    } catch (err) {
      return failure(res, 500, 'Failed to process admin review: ' + err.message);
    }
  },

  // Admin: Finalize return or rehoming inside transaction
  adminFinalize: async (req, res) => {
    try {
      if (!isAdmin(req)) {
        return failure(res, 403, 'Administrator access required');
      }

      const { error, value } = finalizeSchema.validate(req.body);
      if (error) {
        return failure(res, 400, error.details[0].message);
      }

      const requestId = Number(req.params.id);
      const adminId = req.user.id;

      const result = await service.finalizeRequest({
        requestId,
        adminId,
        body: value
      });

      if (result.error) {
        return failure(res, result.status || 400, result.message);
      }

      return success(res, result);
    } catch (err) {
      return failure(res, 500, 'Failed to finalize request: ' + err.message);
    }
  },

  // Get single request by ID
  getRequestById: async (req, res) => {
    try {
      const requestId = Number(req.params.id);
      const item = await service.getRequestById(requestId);
      if (!item) {
        return failure(res, 404, 'Request not found');
      }

      // Check access permission: adopter, donor, or admin
      const isAdopter = String(item.current_adopter_id) === String(req.user.id);
      const isDonor = String(item.original_donor_id) === String(req.user.id);
      const admin = isAdmin(req);

      if (!isAdopter && !isDonor && !admin) {
        return failure(res, 403, 'Access denied to this request');
      }

      // If donor viewing, strip adopter private fields
      if (isDonor && !admin) {
        delete item.adopter_phone;
      }

      return success(res, item);
    } catch (err) {
      return failure(res, 500, 'Failed to get request: ' + err.message);
    }
  }
};
