const { parseProfile } = require('./profile');

// These are transparent product weights, not learned probabilities.
function match(preference, pet) {
  const profile = parseProfile(pet.care_profile);
  const species = String(pet.animal || pet.category || '').toLowerCase();
  if (preference.preferred_species !== 'any' && preference.preferred_species !== species) return null;
  const reasons = [], cautions = [], missing = [];
  let total = 0, earned = 0, known = 0;
  function criterion(key, weight, check, reason, caution) {
    const value = profile[key];
    total += weight;
    if (value == null || value === 'unknown') { missing.push(key); return; }
    known += weight;
    if (check(value)) { earned += weight; reasons.push(reason); }
    else cautions.push(caution);
  }
  if (preference.preferred_size !== 'any') criterion('size', 12, v => v === preference.preferred_size, 'Matches your preferred size', 'Size differs from your preference');
  const energy = preference.preferred_energy === 'any'
    ? { sedentary: 'calm', moderate: 'playful', active: 'high_energy' }[preference.activity_level]
    : preference.preferred_energy;
  criterion('energy', 18, v => v === energy, 'Energy level matches your lifestyle', 'Discuss this pet’s energy needs with the donor');
  const levels = { low: 0, moderate: 1, medium: 1, high: 2, first_time: 0, some: 1, experienced: 2 };
  criterion('grooming', 10, v => levels[v] <= levels[preference.grooming_willingness], 'Grooming needs fit your availability', 'Grooming needs exceed your preference');
  criterion('care_budget', 10, v => levels[v] <= levels[preference.monthly_budget], 'Reported care costs fit your budget', 'Reported care costs exceed your budget');
  criterion('noise', 8, v => levels[v] <= levels[preference.noise_tolerance], 'Noise level fits your tolerance', 'Noise level may exceed your tolerance');
  criterion('experience', 10, v => levels[v] <= levels[preference.pet_experience], 'Care needs fit your experience', 'This pet may require more experience');
  criterion('max_hours_alone', 12, v => preference.hours_away_per_day <= v, 'Your time at home fits the reported care needs', 'Arrange additional company or care while away');
  if (species === 'dog') criterion('exercise_minutes', 12, v => preference.walk_time_minutes >= v, 'Exercise needs fit your available walking time', 'Daily exercise needs exceed your available walking time');
  if (preference.living_space === 'apartment') criterion('apartment', 10, v => v === 'yes', 'Donor reports suitability for apartment living', 'Donor reports this pet is unsuitable for apartment living');
  const required = [];
  if (preference.has_children !== 'none') required.push(['children', 'children']);
  if (['cats', 'both'].includes(preference.has_other_pets)) required.push(['cats', 'cats']);
  if (['dogs', 'both'].includes(preference.has_other_pets)) required.push(['dogs', 'dogs']);
  // Explicit household conflicts are excluded. Unknown compatibility is never assumed safe.
  for (const [key, label] of required) {
    if (profile[key] === 'no') return null;
    criterion(key, 18, v => v === 'yes', `Donor reports comfort around ${label}`, `Check compatibility with ${label}`);
    if (!profile[key] || profile[key] === 'unknown') cautions.push(`Compatibility with ${label} has not been confirmed`);
  }
  if (preference.has_allergies !== 'none') cautions.push('Allergy suitability is not assessed; discuss individual exposure before adoption');
  if (missing.length) cautions.push('Some care details are unknown; ask the donor before deciding');
  return {
    score: total ? Math.round(100 * earned / total) : 0,
    coverage: total ? Math.round(100 * known / total) : 0,
    reasons, cautions, missing_fields: missing,
  };
}
function rank(preference, pets) {
  return pets.filter(p => p.is_approved === 'Approved' && Boolean(p.is_live) && p.status === 'available')
    .map(pet => ({ pet, match: match(preference, pet) })).filter(row => row.match)
    .sort((a, b) => b.match.score - a.match.score || b.match.coverage - a.match.coverage || Number(b.pet.pet_id) - Number(a.pet.pet_id));
}
module.exports = { match, rank };
