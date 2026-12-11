const Joi = require("@hapi/joi");

const petSchema = {
    pet: Joi.object({
    donor_id: Joi.number().integer().required(),
    name: Joi.string().max(255).required(),
    animal_type: Joi.number().integer(),
    animal_id: Joi.number().integer(),
    type_id: Joi.number().integer(),
    breed_id: Joi.alternatives().try(Joi.number().integer(), Joi.string().allow("")).allow(null).optional(),
    breed: Joi.string().max(255).allow("", null).optional(),
    age: Joi.alternatives().try(Joi.number(), Joi.string().trim().min(1).max(40)).required(),
    age_display: Joi.string().trim().max(40).allow("", null).optional(),
    gender: Joi.string().valid("Male", "Female").required(),
    description: Joi.string().allow("", null).max(1000).optional(),
    is_approved: Joi.string().valid("Pending", "Approved", "Rejected").default("Pending"),
    rejection_reason: Joi.string().allow(null, "").optional(),
    is_live: Joi.boolean().default(false),
    care_profile: require('../../api/recommendation/profile').schema.allow(null).optional(),
    recognition_token: Joi.string().allow("", null).max(4096).optional(),
    latitude: Joi.number().allow(null, "").optional(),
    longitude: Joi.number().allow(null, "").optional(),
    location_label: Joi.string().allow("", null).max(255).optional(),
    is_free: Joi.any().optional(),
    adoption_fee_pkr: Joi.any().optional(),
    fee_reason: Joi.string().allow("", null).max(120).optional(),
    is_special_needs: Joi.any().optional(),
    special_needs_details: Joi.string().allow("", null).max(1000).optional()
}).or('animal_type', 'animal_id', 'type_id').unknown(true)};

module.exports =  petSchema ;
