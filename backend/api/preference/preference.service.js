const pool = require('../../config/database');
const logger = require('../../config/logger');
const { getAdopterVector } = require('../recommendation/matching');

let columnChecked = false;
async function ensureColumn() {
  if (columnChecked) return;
  try {
    const [cols] = await pool
      .promise()
      .query("SHOW COLUMNS FROM adopter_preferences LIKE 'lifestyle_profile'");
    if (cols.length === 0) {
      await pool
        .promise()
        .query('ALTER TABLE adopter_preferences ADD COLUMN lifestyle_profile JSON NULL');
      logger.info('[PREFERENCE] Added lifestyle_profile column to adopter_preferences');
    }
    columnChecked = true;
  } catch (e) {
    logger.warn('[PREFERENCE] Could not verify lifestyle_profile column:', e.message);
  }
}

/**
 * Upsert the adopter preference record.
 * Maps answers into normalized 6D vector and persists JSON profile.
 */
async function savePreference(userId, payload) {
  await ensureColumn();

  const vector = getAdopterVector(payload);
  const lifestyleProfile = {
    vector,
    scores: {
      living_space: Math.round(vector.living_space * 100),
      activity_level: Math.round(vector.activity_level * 100),
      time_availability: Math.round(vector.time_availability * 100),
      experience_level: Math.round(vector.experience_level * 100),
      care_budget: Math.round(vector.care_budget * 100),
      household_fit: Math.round(vector.household_fit * 100),
    },
    updated_at: new Date().toISOString(),
  };

  const sql = `
    INSERT INTO adopter_preferences (
      user_id, living_space, hours_away_per_day, activity_level,
      pet_experience, has_other_pets, has_children, preferred_size,
      preferred_energy, grooming_willingness, monthly_budget,
      has_allergies, walk_time_minutes, noise_tolerance,
      preferred_species, lifestyle_profile, is_completed
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, TRUE)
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
      lifestyle_profile     = VALUES(lifestyle_profile),
      is_completed          = TRUE,
      updated_at            = CURRENT_TIMESTAMP
  `;

  const values = [
    userId,
    payload.living_space,
    payload.hours_away_per_day,
    payload.activity_level,
    payload.pet_experience,
    payload.has_other_pets ?? 'none',
    payload.has_children ?? 'none',
    payload.preferred_size ?? 'any',
    payload.preferred_energy ?? 'any',
    payload.grooming_willingness ?? 'moderate',
    payload.monthly_budget ?? 'medium',
    payload.has_allergies ?? 'none',
    payload.walk_time_minutes ?? 30,
    payload.noise_tolerance ?? 'medium',
    payload.preferred_species ?? 'any',
    JSON.stringify(lifestyleProfile),
  ];

  const [result] = await pool.promise().query(sql, values);
  logger.info(`[PREFERENCE] Saved for user ${userId}`);
  return { ...result, vector, lifestyleProfile };
}

async function getPreference(userId) {
  const [rows] = await pool
    .promise()
    .query('SELECT * FROM adopter_preferences WHERE user_id = ? LIMIT 1', [
      userId,
    ]);
  if (!rows[0]) return null;
  const pref = { ...rows[0] };

  if (pref.lifestyle_profile) {
    if (typeof pref.lifestyle_profile === 'string') {
      try {
        pref.lifestyle_profile = JSON.parse(pref.lifestyle_profile);
      } catch (e) {
        pref.lifestyle_profile = null;
      }
    }
  }

  // Backwards compatibility: calculate 6D vector for older records missing JSON column
  if (!pref.lifestyle_profile || !pref.lifestyle_profile.vector) {
    const vector = getAdopterVector(pref);
    pref.lifestyle_profile = {
      vector,
      scores: {
        living_space: Math.round(vector.living_space * 100),
        activity_level: Math.round(vector.activity_level * 100),
        time_availability: Math.round(vector.time_availability * 100),
        experience_level: Math.round(vector.experience_level * 100),
        care_budget: Math.round(vector.care_budget * 100),
        household_fit: Math.round(vector.household_fit * 100),
      },
      updated_at: pref.updated_at || pref.created_at,
    };
  }

  pref.vector = pref.lifestyle_profile.vector;
  pref.scores = pref.lifestyle_profile.scores;
  return pref;
}

async function deletePreference(userId) {
  const [result] = await pool
    .promise()
    .query('DELETE FROM adopter_preferences WHERE user_id = ?', [userId]);
  return result;
}

module.exports = { savePreference, getPreference, deletePreference };