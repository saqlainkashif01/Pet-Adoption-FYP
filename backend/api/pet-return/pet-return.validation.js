const Joi = require('@hapi/joi');

const submitReturnSchema = Joi.object({
  pet_id: Joi.number().integer().positive().required(),
  original_adoption_id: Joi.number().integer().positive().allow(null).optional(),
  request_type: Joi.string().valid('return_to_donor', 'public_rehoming').required(),
  reason: Joi.string().max(255).required(),
  description: Joi.string().max(5000).required(),
  additional_info: Joi.string().max(5000).allow('', null).optional(),
  photos: Joi.array().items(
    Joi.object({
      photo_url: Joi.string().required(),
      photo_type: Joi.string().valid('current_condition', 'rehoming_listing', 'handover_proof').required()
    })
  ).optional(),
  listing_data: Joi.object({
    pet_name: Joi.string().max(100).optional(),
    animal_type: Joi.string().max(100).optional(),
    category: Joi.string().max(100).optional(),
    breed: Joi.string().max(100).optional(),
    age: Joi.string().max(50).optional(),
    gender: Joi.string().max(20).optional(),
    description: Joi.string().max(5000).optional(),
    health_info: Joi.string().max(5000).allow('', null).optional(),
    vaccination_info: Joi.string().max(5000).allow('', null).optional(),
    behavior_temperament: Joi.string().max(5000).allow('', null).optional(),
    current_location: Joi.string().max(255).allow('', null).optional(),
    adoption_requirements: Joi.string().max(5000).allow('', null).optional()
  }).optional()
});

const donorResponseSchema = Joi.object({
  response: Joi.string().valid('accepted', 'declined', 'accept', 'decline').required(),
  note: Joi.string().max(2000).allow('', null).optional(),
  donor_response_note: Joi.string().max(2000).allow('', null).optional()
});

const adminReviewSchema = Joi.object({
  action: Joi.string().valid('approve', 'Approve', 'reject', 'Reject', 'request_more_info', 'Request More Information', 'offer_public_rehoming', 'convert_to_rehoming').required(),
  admin_notes: Joi.string().max(2000).allow('', null).optional(),
  reason: Joi.string().max(2000).allow('', null).optional()
});

const finalizeSchema = Joi.object({
  admin_handover_confirmation: Joi.boolean().optional(),
  handover_confirmed_by_adopter: Joi.boolean().optional(),
  handover_confirmed_by_receiver: Joi.boolean().optional(),
  admin_physical_custody: Joi.boolean().optional(),
  notes: Joi.string().max(2000).allow('', null).optional()
});

const updateListingSchema = Joi.object({
  listing_data: Joi.object().required(),
  photos: Joi.array().items(
    Joi.object({
      photo_url: Joi.string().required(),
      photo_type: Joi.string().valid('current_condition', 'rehoming_listing', 'handover_proof').required()
    })
  ).optional()
});

module.exports = {
  submitReturnSchema,
  donorResponseSchema,
  adminReviewSchema,
  finalizeSchema,
  updateListingSchema
};
