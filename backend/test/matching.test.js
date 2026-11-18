const { test } = require('node:test');
const assert = require('node:assert/strict');
const { match, rank } = require('../api/recommendation/matching');
const { schema } = require('../api/recommendation/profile');
const { softmax, speciesForIndex } = require('../api/recognition/inference');
const pref = { preferred_species: 'dog', preferred_size: 'small', preferred_energy: 'calm', activity_level: 'sedentary', grooming_willingness: 'low', monthly_budget: 'medium', noise_tolerance: 'low', pet_experience: 'first_time', hours_away_per_day: 4, walk_time_minutes: 30, living_space: 'apartment', has_children: 'under_5', has_other_pets: 'cats', has_allergies: 'none' };
const care = { size:'small', energy:'calm', grooming:'low', care_budget:'low', noise:'low', experience:'first_time', max_hours_alone:4, exercise_minutes:30, apartment:'yes', children:'yes', cats:'yes' };
const pet = { pet_id:1, animal:'Dog', is_approved:'Approved', is_live:1, status:'available', care_profile: care };
test('matching ranks supported lifestyle ahead of missing or conflicting care', () => {
  const rows = rank(pref,[{...pet,pet_id:2,care_profile:{}}, pet, {...pet,pet_id:3,care_profile:{...care,energy:'high_energy',exercise_minutes:90}}]);
  assert.equal(rows[0].pet.pet_id,1);
  assert.equal(rows[0].match.score,100);
  assert.equal(rows[0].match.coverage,100);
  assert.equal(rows.at(-1).match.score,0);
  assert.equal(rows.at(-1).match.coverage,0);
  assert.ok(rows.at(-1).match.cautions.some(v=>v.includes('children')));
});
test('household conflicts, different species and unavailable pets are excluded', () => {
  assert.equal(match(pref,{...pet,care_profile:{...care,children:'no'}}),null);
  assert.equal(match(pref,{...pet,care_profile:{...care,cats:'no'}}),null);
  assert.equal(match(pref,{...pet,animal:'Cat'}),null);
  assert.deepEqual(rank(pref,[{...pet,status:'adopted'},{...pet,is_approved:'Pending'},{...pet,is_live:0}]),[]);
});
test('bird matching skips walking and does not infer allergy suitability', () => {
  const row = match({...pref,preferred_species:'bird',has_allergies:'severe'},{...pet,animal:'Bird'});
  assert.ok(!row.missing_fields.includes('exercise_minutes'));
  assert.ok(row.cautions.some(v=>v.includes('Allergy')));
});
test('care validation rejects fabricated categories and unsafe ranges', () => {
  for (const value of [{children:'safe'},{max_hours_alone:25},{exercise_minutes:-1},{energy:'hyper'},{unexpected:true}]) assert.ok(schema.validate(value).error);
  assert.equal(schema.validate({children:'unknown',exercise_minutes:null}).error,undefined);
});
test('recognition scores stay over all classes and category ranges do not include wild cats', () => {
  const scores = softmax([1000,999,998]);
  assert.ok(Math.abs(scores.reduce((a,b)=>a+b)-1)<1e-8);
  assert.equal(speciesForIndex(258),'dog');
  assert.equal(speciesForIndex(281),'cat');
  assert.equal(speciesForIndex(292),null);
  assert.equal(speciesForIndex(88),'bird');
});
