const Joi = require('@hapi/joi');

const choices = {
  size: ['small', 'medium', 'large'],
  energy: ['calm', 'playful', 'high_energy'],
  grooming: ['low', 'moderate', 'high'],
  noise: ['low', 'medium', 'high'],
  care_budget: ['low', 'medium', 'high'],
  experience: ['first_time', 'some', 'experienced'],
  children: ['yes', 'no'], cats: ['yes', 'no'], dogs: ['yes', 'no'],
  apartment: ['yes', 'no'],
};
const schema = Joi.object({
  ...Object.fromEntries(Object.entries(choices).map(([key, values]) => [key, Joi.string().valid('unknown', ...values)])),
  exercise_minutes: Joi.number().integer().min(0).max(600).allow(null),
  max_hours_alone: Joi.number().integer().min(0).max(24).allow(null),
});
function parseProfile(value) {
  if (!value) return {};
  if (typeof value === 'object' && !Buffer.isBuffer(value)) return value;
  try { return JSON.parse(String(value)); } catch { return {}; }
}
module.exports = { schema, choices, parseProfile };
