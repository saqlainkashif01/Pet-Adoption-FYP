const Joi = require("@hapi/joi");

const schema = {
  user: Joi.object({
    name: Joi.string().trim().min(3).max(100).required().messages({
      "string.empty": "Enter Your Name Please",
      "string.min": "Name must be at least 3 characters",
      "any.required": "Enter Your Name Please",
    }),

    email: Joi.string()
      .trim()
      .lowercase()
      .pattern(/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/)
      .required()
      .messages({
        "string.empty": "Email is required",
        "string.pattern.base": "Please enter a valid email address",
        "any.required": "Email is required",
      }),

    password: Joi.string()
      .pattern(/^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,72}$/)
      .required()
      .messages({
        "string.empty": "Password is required",
        "string.pattern.base":
          "Password must be at least 8 chars, include uppercase, lowercase, number & special character",
        "any.required": "Password is required",
      }),

    firebase_uid: Joi.string().allow(null, ""),

    profile_image: Joi.string().allow(null, ""),

    phone_number: Joi.string()
      .pattern(/^03[0-9]{9}$/)
      .required()
      .messages({
        "string.empty": "Phone number is required",
        "string.pattern.base": "Enter a valid phone number (e.g., 03123456789)",
        "any.required": "Phone number is required",
      }),

    role: Joi.string()
      .valid("user", "ngo", "admin", "Adopter", "Donor", "User", "NGO", "adopter", "donor")
      .required()
      .messages({ "any.only": "Role must be user, ngo, Adopter, or Donor" }),

    device_id: Joi.string().allow(null, ""),
    org_name: Joi.string().allow(null, ""),
    organization_name: Joi.string().allow(null, ""),
    registration_number: Joi.string().allow(null, ""),
    verification_doc_url: Joi.string().allow(null, ""),
    verification_status: Joi.string().allow(null, ""),
  }).unknown(true),
};

module.exports = schema;
