const { test } = require('node:test');
const assert = require('node:assert/strict');
const { match, rank, calculateWeightedCosine, computeAffinityBoost } = require('../api/recommendation/matching');
const { schema } = require('../api/recommendation/profile');
const { softmax, speciesForIndex } = require('../api/recognition/inference');

const pref = {
  preferred_species: 'dog',
  preferred_size: 'small',
  preferred_energy: 'calm',
  activity_level: 'sedentary',
  grooming_willingness: 'low',
  monthly_budget: 'medium',
  noise_tolerance: 'low',
  pet_experience: 'first_time',
  hours_away_per_day: 4,
  walk_time_minutes: 30,
  living_space: 'apartment',
  has_children: 'under_5',
  has_other_pets: 'cats',
  has_allergies: 'none',
};

const care = {
  size: 'small',
  energy: 'calm',
  grooming: 'low',
  care_budget: 'low',
  noise: 'low',
  experience: 'first_time',
  max_hours_alone: 4,
  exercise_minutes: 30,
  apartment: 'yes',
  children: 'yes',
  cats: 'yes',
};

const pet = {
  pet_id: 1,
  animal: 'Dog',
  is_approved: 'Approved',
  is_live: 1,
  status: 'available',
  care_profile: care,
};

test('matching ranks supported lifestyle ahead of missing or conflicting care', () => {
  const rows = rank(pref, [
    { ...pet, pet_id: 2, care_profile: {} },
    pet,
    { ...pet, pet_id: 3, care_profile: { ...care, energy: 'high_energy', exercise_minutes: 90 } },
  ]);
  assert.equal(rows[0].pet.pet_id, 1);
  assert.ok(rows[0].match.match_score >= 90);
  assert.ok(rows[0].match.coverage >= 80);
  assert.ok(rows[0].match.sub_scores.space_fit >= 90);
  assert.ok(rows[0].match.sub_scores.household_safety >= 90);
  assert.ok(rows[0].match.match_reasons.length >= 2);

  const missingRow = rows.find(r => r.pet.pet_id === 2);
  assert.equal(missingRow.match.coverage, 0);
});

test('hard safety veto caps match score at <= 45% with clear warning reason', () => {
  // Young children conflict
  const conflictKids = match(pref, { ...pet, care_profile: { ...care, children: 'no' } });
  assert.ok(conflictKids);
  assert.ok(conflictKids.match_score <= 45);
  assert.ok(conflictKids.score <= 45);
  assert.ok(conflictKids.sub_scores.household_safety <= 25);
  assert.ok(conflictKids.caution_notes.some(c => c.toLowerCase().includes('children')));

  // Existing cats conflict
  const conflictCats = match(pref, { ...pet, care_profile: { ...care, cats: 'no' } });
  assert.ok(conflictCats);
  assert.ok(conflictCats.match_score <= 45);
  assert.ok(conflictCats.caution_notes.some(c => c.toLowerCase().includes('cats')));

  // strictExclude option returns null if requested
  assert.equal(match(pref, { ...pet, care_profile: { ...care, children: 'no' } }, [], { strictExclude: true }), null);
});

test('different species and unavailable pets are excluded', () => {
  assert.equal(match(pref, { ...pet, animal: 'Cat' }), null);
  assert.deepEqual(
    rank(pref, [
      { ...pet, status: 'adopted' },
      { ...pet, is_approved: 'Pending' },
      { ...pet, is_live: 0 },
    ]),
    []
  );
});

test('hybrid behavioral re-ranking boosts scores for matching favorite breeds/species', () => {
  const favorites = [
    { pet_id: 10, animal: 'Dog', breed: 'Golden Retriever', care_profile: { energy: 'calm' } },
  ];
  const petWithFavBreed = { ...pet, breed: 'Golden Retriever', care_profile: { ...care, energy: 'calm' } };
  const petDifferentBreed = { ...pet, breed: 'Poodle', care_profile: { ...care, energy: 'calm' } };

  const matchWithFav = match(pref, petWithFavBreed, favorites);
  const matchWithoutFav = match(pref, petDifferentBreed, favorites);

  assert.ok(matchWithFav.affinity_boost > matchWithoutFav.affinity_boost);
  assert.ok(matchWithFav.match_reasons.some(r => r.includes('Favorite Breed') || r.includes('Favorites')));
});

test('bird matching skips walking and does not infer allergy suitability', () => {
  const row = match({ ...pref, preferred_species: 'bird', has_allergies: 'severe' }, { ...pet, animal: 'Bird' });
  assert.ok(row);
  assert.ok(row.caution_notes.some(v => v.includes('Allergy')));
});

test('care validation rejects fabricated categories and unsafe ranges', () => {
  for (const value of [{ children: 'safe' }, { max_hours_alone: 25 }, { exercise_minutes: -1 }, { energy: 'hyper' }, { unexpected: true }]) {
    assert.ok(schema.validate(value).error);
  }
  assert.equal(schema.validate({ children: 'unknown', exercise_minutes: null }).error, undefined);
});

test('recognition scores stay over all classes and category ranges do not include wild cats', () => {
  const scores = softmax([1000, 999, 998]);
  assert.ok(Math.abs(scores.reduce((a, b) => a + b) - 1) < 1e-8);
  assert.equal(speciesForIndex(258), 'dog');
  assert.equal(speciesForIndex(281), 'cat');
  assert.equal(speciesForIndex(292), null);
  assert.equal(speciesForIndex(88), 'bird');
});

test('questionnaire answers map 1-to-1 to 6-D vector and hard safety veto triggers correctly', () => {
  const { getAdopterVector } = require('../api/recommendation/matching');
  const questionnaireAnswers = {
    living_space: 'house_large_yard',
    has_children: 'under_5',
    has_other_pets: 'dogs',
    activity_level: 'active',
    hours_away_per_day: 2,
    monthly_budget: 'high',
    grooming_willingness: 'high',
    pet_experience: 'experienced',
    preferred_species: 'dog',
    preferred_size: 'large',
  };

  const vector = getAdopterVector(questionnaireAnswers);
  assert.equal(vector.living_space, 1.0);
  assert.equal(vector.activity_level, 1.0);
  assert.ok(vector.time_availability >= 0.85);
  assert.equal(vector.experience_level, 1.0);
  assert.equal(vector.care_budget, 1.0);
  assert.equal(vector.household_fit, 0.9);

  // Hard safety veto for young kids (<10)
  const childVeto = match(questionnaireAnswers, {
    ...pet,
    care_profile: { ...care, children: 'no' },
  });
  assert.ok(childVeto);
  assert.ok(childVeto.match_score <= 45);
  assert.ok(childVeto.caution_notes.some(c => c.includes('children')));

  // Hard safety veto for dogs
  const dogVeto = match(questionnaireAnswers, {
    ...pet,
    care_profile: { ...care, dogs: 'no' },
  });
  assert.ok(dogVeto);
  assert.ok(dogVeto.match_score <= 45);
  assert.ok(dogVeto.caution_notes.some(c => c.includes('dogs')));

  // Older kids (10+) do not trigger young children veto
  const olderKidsPref = {
    ...questionnaireAnswers,
    has_children: 'teenagers',
    has_other_pets: 'none',
  };
  const olderKidsMatch = match(olderKidsPref, {
    ...pet,
    care_profile: { ...care, children: 'no' },
  });
  assert.ok(!olderKidsMatch.caution_notes.some(c => c.includes('children')));
});
