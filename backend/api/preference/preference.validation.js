const Joi = require('@hapi/joi');

const preferenceSchema = Joi.object({
  living_space: Joi.string()
    .valid('apartment', 'house_small_yard', 'house_large_yard')
    .required(),
  hours_away_per_day: Joi.number().integer().min(0).max(24).required(),
  activity_level: Joi.string()
    .valid('sedentary', 'moderate', 'active')
    .required(),
  pet_experience: Joi.string()
    .valid('first_time', 'some', 'experienced')
    .required(),
  has_other_pets: Joi.string()
    .valid('none', 'cats', 'dogs', 'both')
    .default('none'),
  has_children: Joi.string()
    .valid('none', 'under_5', '5_12', 'teenagers')
    .default('none'),
  preferred_size: Joi.string()
    .valid('small', 'medium', 'large', 'any')
    .default('any'),
  preferred_energy: Joi.string()
    .valid('calm', 'playful', 'high_energy', 'any')
    .default('any'),
  grooming_willingness: Joi.string()
    .valid('low', 'moderate', 'high')
    .default('moderate'),
  monthly_budget: Joi.string().valid('low', 'medium', 'high').default('medium'),
  has_allergies: Joi.string()
    .valid('none', 'mild', 'severe')
    .default('none'),
  walk_time_minutes: Joi.number().integer().min(0).max(600).default(30),
  noise_tolerance: Joi.string()
    .valid('low', 'medium', 'high')
    .default('medium'),
  preferred_species: Joi.string()
    .valid('dog', 'cat', 'bird', 'any')
    .default('any'),
  lifestyle_profile: Joi.any().optional(),
});

module.exports = { preferenceSchema };
