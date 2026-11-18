const pool = require('../../config/database');
const logger = require('../../config/logger');

/**
 * Upsert the adopter preference record.
 * If a row for this user exists, it will be updated.
 */
async function savePreference(userId, payload) {
  const sql = `
    INSERT INTO adopter_preferences (
      user_id, living_space, hours_away_per_day, activity_level,
      pet_experience, has_other_pets, has_children, preferred_size,
      preferred_energy, grooming_willingness, monthly_budget,
      has_allergies, walk_time_minutes, noise_tolerance,
      preferred_species, is_completed
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, TRUE)
    ON DUPLICATE KEY UPDATE
      living_space          = VALUES(living_space),
      hours_away_per_day    = VALUES(hours_away_per_day),
      activity_level        = VALUES(activity_level),
      pet_experience        = VALUES(pet_experience),
      has_other_pets        = VALUES(has_other_pets),
      has_children          = VALUES(has_children),
      preferred_size        = VALUES(preferred_size),
      preferred_energy      = VALUES(preferred_energy),
      grooming_willingness  = VALUES(grooming_willingness),
      monthly_budget        = VALUES(monthly_budget),
      has_allergies         = VALUES(has_allergies),
      walk_time_minutes     = VALUES(walk_time_minutes),
      noise_tolerance       = VALUES(noise_tolerance),
      preferred_species     = VALUES(preferred_species),
      is_completed          = TRUE,
      updated_at            = CURRENT_TIMESTAMP
  `;

  const values = [
    userId,
    payload.living_space,
    payload.hours_away_per_day,
    payload.activity_level,
    payload.pet_experience,
    payload.has_other_pets,
    payload.has_children,
    payload.preferred_size,
    payload.preferred_energy,
    payload.grooming_willingness,
    payload.monthly_budget,
    payload.has_allergies,
    payload.walk_time_minutes,
    payload.noise_tolerance,
    payload.preferred_species,
  ];

  const [result] = await pool.promise().query(sql, values);
  logger.info(`[PREFERENCE] Saved for user ${userId}`);
  return result;
}

async function getPreference(userId) {
  const [rows] = await pool
    .promise()
    .query('SELECT * FROM adopter_preferences WHERE user_id = ? LIMIT 1', [
      userId,
    ]);
  return rows[0] || null;
}

async function deletePreference(userId) {
  const [result] = await pool
    .promise()
    .query('DELETE FROM adopter_preferences WHERE user_id = ?', [userId]);
  return result;
}

module.exports = { savePreference, getPreference, deletePreference };