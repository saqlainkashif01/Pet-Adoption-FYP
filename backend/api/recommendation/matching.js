const { parseProfile } = require('./profile');

// 6-Dimensional Feature Weights (giving higher weight to household_fit, living_space, and activity_level)
const WEIGHTS = {
  household_fit: 2.5,
  living_space: 2.0,
  activity_level: 2.0,
  time_availability: 1.2,
  experience_level: 1.2,
  care_budget: 1.1,
};

const DIMENSION_KEYS = [
  'living_space',
  'activity_level',
  'time_availability',
  'experience_level',
  'care_budget',
  'household_fit',
];

/**
 * Maps adopter questionnaire answers into a normalized 6-dimensional vector [0.0 - 1.0].
 */
function getAdopterVector(pref) {
  // 1. living_space: apartment -> 0.2, house_small_yard -> 0.6, house_large_yard -> 1.0
  const spaceMap = { apartment: 0.2, house_small_yard: 0.6, house_large_yard: 1.0 };
  const living_space = spaceMap[pref.living_space] ?? 0.5;

  // 2. activity_level: sedentary/calm -> 0.2, moderate/playful -> 0.6, active/high_energy -> 1.0
  const energyMap = { sedentary: 0.2, moderate: 0.6, active: 1.0, calm: 0.2, playful: 0.6, high_energy: 1.0 };
  let activity_level = energyMap[pref.activity_level] ?? 0.5;
  if (pref.preferred_energy && pref.preferred_energy !== 'any' && energyMap[pref.preferred_energy]) {
    activity_level = (activity_level + energyMap[pref.preferred_energy]) / 2;
  }
  if (pref.walk_time_minutes != null) {
    const walkVal = pref.walk_time_minutes <= 20 ? 0.2 : pref.walk_time_minutes <= 45 ? 0.6 : 1.0;
    activity_level = (activity_level * 2 + walkVal) / 3;
  }

  // 3. time_availability: hours_away_per_day (0 to 12+)
  // 0-2 hrs away -> 0.9 (high presence), 4-6 hrs away -> 0.6, 8+ hrs away -> 0.2
  const hoursAway = Number(pref.hours_away_per_day);
  const time_availability = isNaN(hoursAway)
    ? 0.6
    : Math.max(0.15, Math.min(1.0, 1.0 - (hoursAway / 12) * 0.75));

  // 4. experience_level: first_time -> 0.2, some -> 0.6, experienced -> 1.0
  const expMap = { first_time: 0.2, some: 0.6, experienced: 1.0 };
  const experience_level = expMap[pref.pet_experience] ?? 0.5;

  // 5. care_budget: monthly_budget & grooming_willingness
  const levelMap = { low: 0.2, medium: 0.6, moderate: 0.6, high: 1.0 };
  const bVal = levelMap[pref.monthly_budget] ?? 0.5;
  const gVal = levelMap[pref.grooming_willingness] ?? 0.5;
  const care_budget = (bVal + gVal) / 2;

  // 6. household_fit: children & other pets
  const hasKids = ['under_5', '5_12'].includes(pref.has_children);
  const hasPets = ['cats', 'dogs', 'both'].includes(pref.has_other_pets);
  let household_fit = 0.5;
  if (hasKids && hasPets) household_fit = 0.9;
  else if (hasKids || hasPets) household_fit = 0.7;
  else household_fit = 0.3;

  return {
    living_space,
    activity_level,
    time_availability,
    experience_level,
    care_budget,
    household_fit,
  };
}

/**
 * Maps pet care profile into a normalized 6-dimensional vector [0.0 - 1.0].
 */
function getPetVector(pet, profile) {
  // 1. living_space: apartment suitable ('yes') -> 0.2, needs yard ('no') -> 0.9
  const sizeMap = { small: 0.2, medium: 0.5, large: 0.9 };
  let living_space = 0.5;
  if (profile.apartment === 'yes') {
    living_space = profile.size === 'large' ? 0.35 : 0.2;
  } else if (profile.apartment === 'no') {
    living_space = 0.9;
  } else if (profile.size && sizeMap[profile.size]) {
    living_space = sizeMap[profile.size];
  }

  // 2. activity_level: energy and exercise needs
  const petEnergyMap = { calm: 0.2, playful: 0.6, high_energy: 1.0 };
  let activity_level = petEnergyMap[profile.energy] ?? 0.5;
  if (profile.exercise_minutes != null) {
    const mins = Number(profile.exercise_minutes);
    const minVal = mins <= 20 ? 0.2 : mins <= 45 ? 0.6 : 1.0;
    activity_level = (activity_level + minVal) / 2;
  }

  // 3. time_availability: max_hours_alone (needs presence vs independent)
  let time_availability = 0.6;
  if (profile.max_hours_alone != null) {
    const hrs = Number(profile.max_hours_alone);
    time_availability = Math.max(0.15, Math.min(1.0, 1.0 - (hrs / 12) * 0.75));
  }

  // 4. experience_level: first_time -> 0.2, some -> 0.6, experienced -> 1.0
  const petExpMap = { first_time: 0.2, some: 0.6, experienced: 1.0 };
  const experience_level = petExpMap[profile.experience] ?? 0.4;

  // 5. care_budget: care_budget and grooming needs
  const petLevelMap = { low: 0.2, medium: 0.6, moderate: 0.6, high: 1.0 };
  const bVal = petLevelMap[profile.care_budget] ?? 0.5;
  const gVal = petLevelMap[profile.grooming] ?? 0.5;
  const care_budget = (bVal + gVal) / 2;

  // 6. household_fit: pet compatibility with kids & other pets
  const cKids = profile.children === 'yes' ? 1.0 : profile.children === 'no' ? 0.1 : 0.5;
  const cCats = profile.cats === 'yes' ? 1.0 : profile.cats === 'no' ? 0.1 : 0.5;
  const cDogs = profile.dogs === 'yes' ? 1.0 : profile.dogs === 'no' ? 0.1 : 0.5;
  const household_fit = (cKids + cCats + cDogs) / 3;

  return {
    living_space,
    activity_level,
    time_availability,
    experience_level,
    care_budget,
    household_fit,
  };
}

/**
 * Computes Weighted Cosine Similarity between adopter vector u and pet vector v.
 */
function calculateWeightedCosine(u, v) {
  let dot = 0;
  let normU = 0;
  let normV = 0;
  let weightedDist = 0;
  let totalWeight = 0;

  for (const key of DIMENSION_KEYS) {
    const w = WEIGHTS[key];
    const valU = Math.max(0.05, Math.min(1.0, u[key] ?? 0.5));
    const valV = Math.max(0.05, Math.min(1.0, v[key] ?? 0.5));

    dot += w * valU * valV;
    normU += w * valU * valU;
    normV += w * valV * valV;
    weightedDist += w * Math.abs(valU - valV);
    totalWeight += w;
  }

  const denominator = Math.sqrt(normU) * Math.sqrt(normV);
  const rawCosine = denominator > 0 ? dot / denominator : 0;
  const normDist = totalWeight > 0 ? weightedDist / totalWeight : 0;

  // Combine directional cosine alignment with normalized distance
  const combined = rawCosine * (1.0 - 0.35 * normDist);
  return Math.round(Math.max(0, Math.min(100, combined * 100)));
}

/**
 * Computes implicit behavioral affinity boost [0.0 - 1.0] from favorited pets.
 */
function computeAffinityBoost(pet, favorites = [], weightedCosineScore = 70) {
  if (!favorites || favorites.length === 0) {
    // When adopter has no favorites yet, maintain neutral affinity reflecting cosine score
    return weightedCosineScore / 100;
  }

  const targetSpecies = String(pet.animal || pet.category || '').trim().toLowerCase();
  const targetBreed = String(pet.breed || '').trim().toLowerCase();
  const targetEnergy = String(pet.care_profile?.energy || '').trim().toLowerCase();

  let speciesMatches = 0;
  let breedMatches = 0;
  let energyMatches = 0;

  for (const fav of favorites) {
    const fSpecies = String(fav.animal || fav.category || '').trim().toLowerCase();
    const fBreed = String(fav.breed || '').trim().toLowerCase();
    const fEnergy = String(fav.care_profile?.energy || '').trim().toLowerCase();

    if (fSpecies && targetSpecies && fSpecies === targetSpecies) {
      speciesMatches++;
    }
    if (fBreed && targetBreed && fBreed === targetBreed && targetBreed !== 'unknown') {
      breedMatches++;
    }
    if (fEnergy && targetEnergy && fEnergy === targetEnergy) {
      energyMatches++;
    }
  }

  const speciesAffinity = speciesMatches / favorites.length;
  const breedAffinity = breedMatches > 0 ? 1.0 : 0.0;
  const energyAffinity = energyMatches / favorites.length;

  // Species (35%), Breed (40%), Energy Profile (25%)
  const boost = 0.35 * speciesAffinity + 0.40 * breedAffinity + 0.25 * energyAffinity;
  return Math.max(0.0, Math.min(1.0, boost));
}

function buildVectorComparison(u, v, pref, profile, pet) {
  const spaceAdopter = pref.living_space === 'apartment' ? 'Apartment' : (pref.living_space === 'house_large_yard' ? 'House with Large Yard' : 'House with Small Yard');
  const spacePet = profile.apartment === 'yes' ? 'Apartment-Friendly' : (profile.apartment === 'no' ? 'Needs Outdoor Yard' : (profile.size ? `${profile.size.charAt(0).toUpperCase() + profile.size.slice(1)} Size Space` : 'Standard Living Space'));

  const actAdopter = pref.activity_level === 'sedentary' ? 'Calm / Low Energy' : (pref.activity_level === 'active' ? 'High Activity' : 'Moderate Energy');
  const actPet = profile.energy === 'calm' ? 'Calm & Relaxed' : (profile.energy === 'high_energy' ? 'High Energy Play' : 'Playful / Moderate');

  const timeAdopter = `${pref.hours_away_per_day || 4} hrs away/day`;
  const timePet = profile.max_hours_alone != null ? `Up to ${profile.max_hours_alone} hrs alone` : 'Standard care presence';

  const expAdopter = pref.pet_experience === 'first_time' ? 'First-Time Owner' : (pref.pet_experience === 'experienced' ? 'Experienced Handler' : 'Some Experience');
  const expPet = profile.experience === 'first_time' ? 'Beginner-Friendly' : (profile.experience === 'experienced' ? 'Needs Experienced Handler' : 'Intermediate Care');

  const budAdopter = `${pref.monthly_budget || 'Medium'} budget · ${pref.grooming_willingness || 'Moderate'} grooming`;
  const budPet = `${profile.care_budget || 'Moderate'} cost · ${profile.grooming || 'Moderate'} grooming`;

  const hasKids = ['under_5', '5_12'].includes(pref.has_children);
  const hasPets = ['cats', 'dogs', 'both'].includes(pref.has_other_pets);
  const houseAdopter = (hasKids && hasPets) ? 'Children & other pets' : (hasKids ? 'Young children at home' : (hasPets ? 'Other pets in home' : 'Adult / Single household'));
  const housePet = (profile.children === 'yes' && profile.cats === 'yes' && profile.dogs === 'yes') ? 'Good with kids & pets' : (profile.children === 'no' ? 'Not suited for kids' : (profile.cats === 'no' || profile.dogs === 'no' ? 'Best as only pet' : 'Friendly household fit'));

  return {
    adopter: u,
    pet: v,
    dimensions: [
      {
        key: 'living_space',
        label: 'Living Space',
        adopter_value: spaceAdopter,
        pet_value: spacePet,
        adopter_score: Math.round(u.living_space * 100),
        pet_score: Math.round(v.living_space * 100),
      },
      {
        key: 'activity_level',
        label: 'Activity Level',
        adopter_value: actAdopter,
        pet_value: actPet,
        adopter_score: Math.round(u.activity_level * 100),
        pet_score: Math.round(v.activity_level * 100),
      },
      {
        key: 'time_availability',
        label: 'Time Availability',
        adopter_value: timeAdopter,
        pet_value: timePet,
        adopter_score: Math.round(u.time_availability * 100),
        pet_score: Math.round(v.time_availability * 100),
      },
      {
        key: 'experience_level',
        label: 'Experience Level',
        adopter_value: expAdopter,
        pet_value: expPet,
        adopter_score: Math.round(u.experience_level * 100),
        pet_score: Math.round(v.experience_level * 100),
      },
      {
        key: 'care_budget',
        label: 'Care Budget & Maintenance',
        adopter_value: budAdopter,
        pet_value: budPet,
        adopter_score: Math.round(u.care_budget * 100),
        pet_score: Math.round(v.care_budget * 100),
      },
      {
        key: 'household_fit',
        label: 'Household Safety & Fit',
        adopter_value: houseAdopter,
        pet_value: housePet,
        adopter_score: Math.round(u.household_fit * 100),
        pet_score: Math.round(v.household_fit * 100),
      },
    ],
  };
}

/**
 * Calculates Explainable Hybrid Match between adopter preference and pet.
 */
function match(preference, pet, favorites = [], options = {}) {
  const profile = parseProfile(pet.care_profile);
  const species = String(pet.animal || pet.category || '').trim().toLowerCase();

  // Species constraint
  if (preference.preferred_species !== 'any' && preference.preferred_species !== species) {
    return null;
  }

  // 1. Compute 6D Normalized Feature Vectors
  const u = getAdopterVector(preference);
  const v = getPetVector(pet, profile);

  // 2. Compute Weighted Cosine Similarity
  const weightedCosineScore = calculateWeightedCosine(u, v);

  // 3. Compute Sub-scores (each 0-100)
  // space_fit
  let space_fit = Math.round(Math.max(15, Math.min(100, (1.0 - Math.abs(u.living_space - v.living_space)) * 100)));
  if (preference.living_space === 'apartment' && profile.apartment === 'yes') {
    space_fit = Math.max(space_fit, 95);
  } else if (preference.living_space === 'apartment' && profile.apartment === 'no') {
    space_fit = Math.min(space_fit, 25);
  }

  // lifestyle_energy
  let lifestyle_energy = Math.round(Math.max(15, Math.min(100, (1.0 - Math.abs(u.activity_level - v.activity_level)) * 100)));

  // care_schedule
  const dTime = Math.abs(u.time_availability - v.time_availability);
  const dExp = Math.abs(u.experience_level - v.experience_level);
  const dBudget = Math.abs(u.care_budget - v.care_budget);
  let care_schedule = Math.round(Math.max(15, Math.min(100, (1.0 - (dTime * 0.4 + dBudget * 0.3 + dExp * 0.3)) * 100)));

  // household_safety
  let household_safety = Math.round(Math.max(15, Math.min(100, (1.0 - Math.abs(u.household_fit - v.household_fit)) * 100)));

  // 4. Hard Safety Veto Rules:
  let hardSafetyVeto = false;
  let safetyReason = null;
  const hasKids = ['under_5', '5_12'].includes(preference.has_children);
  const hasCats = ['cats', 'both'].includes(preference.has_other_pets);
  const hasDogs = ['dogs', 'both'].includes(preference.has_other_pets);

  if (hasKids && profile.children === 'no') {
    hardSafetyVeto = true;
    safetyReason = 'Not recommended for homes with young children';
  } else if (hasCats && profile.cats === 'no') {
    hardSafetyVeto = true;
    safetyReason = 'Not recommended for homes with cats';
  } else if (hasDogs && profile.dogs === 'no') {
    hardSafetyVeto = true;
    safetyReason = 'Not recommended for homes with other dogs';
  }

  if (options.strictExclude && hardSafetyVeto) {
    return null;
  }

  if (hardSafetyVeto) {
    household_safety = Math.min(household_safety, 20);
  } else if (hasKids && profile.children === 'yes') {
    household_safety = Math.max(household_safety, 95);
  }

  // 5. Implicit Behavioral Re-Ranking (80/20 Blend)
  const affinityBoost = computeAffinityBoost(pet, favorites, weightedCosineScore);
  const affinityScore = affinityBoost * 100;
  let finalScore = Math.round(0.80 * weightedCosineScore + 0.20 * affinityScore);
  finalScore = Math.max(0, Math.min(100, finalScore));

  // Hard safety cap at <= 45%
  if (hardSafetyVeto) {
    finalScore = Math.min(finalScore, 45);
  }

  // 6. XAI Positive Badges (match_reasons, 2-3 concise badges)
  const badgeCandidates = [];
  if (preference.living_space === 'apartment' && (profile.apartment === 'yes' || space_fit >= 90)) {
    badgeCandidates.push('Apartment-Friendly');
  } else if (space_fit >= 85) {
    badgeCandidates.push('Ideal Space Fit');
  }

  if (lifestyle_energy >= 80) {
    if (preference.activity_level === 'sedentary') badgeCandidates.push('Matches Calm Lifestyle');
    else if (preference.activity_level === 'moderate') badgeCandidates.push('Matches Moderate Energy');
    else badgeCandidates.push('Matches Active Lifestyle');
  }

  if (favorites && favorites.length > 0 && affinityBoost >= 0.60) {
    const favBreeds = favorites.map(f => String(f.breed || '').trim().toLowerCase()).filter(b => b && b !== 'unknown');
    const petBreed = String(pet.breed || '').trim().toLowerCase();
    if (petBreed && favBreeds.includes(petBreed)) {
      badgeCandidates.push('Favorite Breed Match');
    } else {
      badgeCandidates.push('Boosted by Your Favorites');
    }
  }

  if (care_schedule >= 85) {
    badgeCandidates.push('Fits Daily Schedule');
  }

  if (household_safety >= 85 && !hardSafetyVeto) {
    if (hasKids) badgeCandidates.push('Kid-Friendly Certified');
    else if (hasPets) badgeCandidates.push('Pet-Friendly Companion');
    else badgeCandidates.push('Great Household Fit');
  }

  if (preference.pet_experience === 'first_time' && (profile.experience === 'first_time' || profile.experience == null)) {
    badgeCandidates.push('First-Time Owner Friendly');
  }

  const match_reasons = [...new Set(badgeCandidates)].slice(0, 3);
  if (match_reasons.length < 2) {
    match_reasons.push('Lifestyle Compatible');
  }

  // 7. XAI Caution Notes (caution_notes, 0-2 notes)
  const caution_notes = [];
  if (hardSafetyVeto && safetyReason) {
    caution_notes.push(`Safety Alert: ${safetyReason}`);
  }
  if (species === 'dog' && profile.exercise_minutes != null && preference.walk_time_minutes != null && profile.exercise_minutes > preference.walk_time_minutes) {
    caution_notes.push('Requires daily outdoor exercise');
  }
  if (preference.hours_away_per_day != null && profile.max_hours_alone != null && preference.hours_away_per_day > profile.max_hours_alone) {
    caution_notes.push('May need care arrangements during long work hours');
  }
  if (preference.has_allergies !== 'none' && preference.has_allergies != null) {
    caution_notes.push('Allergy suitability is not assessed; discuss exposure before adoption');
  }

  // Coverage calculation for backward compatibility
  const totalKeys = ['size', 'energy', 'grooming', 'care_budget', 'experience', 'apartment', 'children', 'cats', 'dogs'];
  const knownKeys = totalKeys.filter(k => profile[k] != null && profile[k] !== 'unknown');
  const coverage = Math.round((knownKeys.length / totalKeys.length) * 100);
  const missing = totalKeys.filter(k => profile[k] == null || profile[k] === 'unknown');

  const vector_comparison = buildVectorComparison(u, v, preference, profile, pet);

  return {
    score: finalScore,
    match_score: finalScore,
    sub_scores: {
      space_fit,
      lifestyle_energy,
      care_schedule,
      household_safety,
    },
    match_reasons,
    caution_notes: caution_notes.slice(0, 2),
    reasons: match_reasons,
    cautions: caution_notes.slice(0, 2),
    coverage,
    missing_fields: missing,
    vector_comparison,
    weighted_cosine_score: weightedCosineScore,
    affinity_boost: Math.round(affinityBoost * 100) / 100,
  };
}

function rank(preference, pets, favorites = []) {
  return pets
    .filter(p => p.is_approved === 'Approved' && Boolean(p.is_live) && p.status === 'available')
    .map(pet => ({ pet, match: match(preference, pet, favorites) }))
    .filter(row => row.match != null)
    .sort((a, b) => b.match.match_score - a.match.match_score || b.match.coverage - a.match.coverage || Number(b.pet.pet_id) - Number(a.pet.pet_id));
}

module.exports = {
  match,
  rank,
  getAdopterVector,
  getPetVector,
  calculateWeightedCosine,
  computeAffinityBoost,
};
