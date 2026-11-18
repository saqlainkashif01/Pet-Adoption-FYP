const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');
const { seedBreeds, SEED_DATA } = require('../scripts/seed_breeds');

test('Breed seeding is idempotent and GET /api/breed/animal/:id returns alphabetically sorted breeds with Mixed Breed pinned to the top for Dog and Cat', async () => {
  // 1. Verify seedBreeds is idempotent
  const secondRunSummary = await seedBreeds();
  assert.equal(secondRunSummary.Dog.newly_added, 0, 'Subsequent Dog seed run must add 0 breeds');
  assert.equal(secondRunSummary.Cat.newly_added, 0, 'Subsequent Cat seed run must add 0 breeds');
  assert.equal(secondRunSummary.Bird.newly_added, 0, 'Subsequent Bird seed run must add 0 breeds');

  // 2. Verify all target breeds exist in the database for each animal type
  const [types] = await db.query('SELECT type_id, type_name FROM animaltypes');
  const typeMap = new Map(types.map(t => [t.type_name.toLowerCase(), t.type_id]));

  for (const [species, expectedBreeds] of Object.entries(SEED_DATA)) {
    const typeId = typeMap.get(species.toLowerCase());
    assert.ok(typeId, `Species ${species} must exist in animaltypes`);

    const [rows] = await db.query('SELECT breed_name FROM breeds WHERE type_id = ?', [typeId]);
    const existingNamesLower = new Set(rows.map(r => r.breed_name.trim().toLowerCase()));

    for (const breedName of expectedBreeds) {
      assert.ok(
        existingNamesLower.has(breedName.trim().toLowerCase()),
        `Expected breed "${breedName}" to exist for species "${species}" (type_id=${typeId})`
      );
    }
  }

  // 3. Start server to test GET /api/breed/animal/:id endpoint
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  try {
    const [users] = await db.query('SELECT user_id, role, email FROM users LIMIT 1');
    assert.ok(users.length > 0, 'At least one user must exist for auth token');
    const token = jwt.sign(
      { id: users[0].user_id, role: users[0].role || 'Adopter', email: users[0].email },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );

    // Test Dog (type_id 1)
    const dogTypeId = typeMap.get('dog');
    const dogRes = await fetch(`${base}/api/breed/animal/${dogTypeId}`, {
      headers: { Authorization: `Bearer ${token}` }
    });
    assert.equal(dogRes.status, 200);
    const dogBody = await dogRes.json();
    assert.equal(dogBody.success, true);
    assert.equal(dogBody.responseStatusCode, 200);
    const dogBreeds = dogBody.data;
    assert.ok(dogBreeds.length >= SEED_DATA.dog.length, 'Dog breeds should include all seeded breeds');

    // "Mixed Breed" must be first
    assert.equal(dogBreeds[0].name.toLowerCase(), 'mixed breed', 'Dog breeds must pin Mixed Breed to the top');

    // Remaining Dog breeds must be sorted alphabetically ASC
    for (let i = 1; i < dogBreeds.length - 1; i++) {
      const a = dogBreeds[i].name;
      const b = dogBreeds[i + 1].name;
      assert.ok(
        a.localeCompare(b, undefined, { sensitivity: 'base' }) <= 0,
        `Expected Dog breed "${a}" to be <= "${b}" in alphabetical order`
      );
    }

    // Test Cat (type_id 2)
    const catTypeId = typeMap.get('cat');
    const catRes = await fetch(`${base}/api/breed/animal/${catTypeId}`, {
      headers: { Authorization: `Bearer ${token}` }
    });
    assert.equal(catRes.status, 200);
    const catBody = await catRes.json();
    assert.equal(catBody.success, true);
    assert.equal(catBody.responseStatusCode, 200);
    const catBreeds = catBody.data;
    assert.ok(catBreeds.length >= SEED_DATA.cat.length, 'Cat breeds should include all seeded breeds');

    // "Mixed Breed" must be first
    assert.equal(catBreeds[0].name.toLowerCase(), 'mixed breed', 'Cat breeds must pin Mixed Breed to the top');

    // Remaining Cat breeds must be sorted alphabetically ASC
    for (let i = 1; i < catBreeds.length - 1; i++) {
      const a = catBreeds[i].name;
      const b = catBreeds[i + 1].name;
      assert.ok(
        a.localeCompare(b, undefined, { sensitivity: 'base' }) <= 0,
        `Expected Cat breed "${a}" to be <= "${b}" in alphabetical order`
      );
    }

    // Test Bird (type_id 3)
    const birdTypeId = typeMap.get('bird');
    const birdRes = await fetch(`${base}/api/breed/animal/${birdTypeId}`, {
      headers: { Authorization: `Bearer ${token}` }
    });
    assert.equal(birdRes.status, 200);
    const birdBody = await birdRes.json();
    assert.equal(birdBody.success, true);
    assert.equal(birdBody.responseStatusCode, 200);
    const birdBreeds = birdBody.data;
    assert.ok(birdBreeds.length >= SEED_DATA.bird.length, 'Bird breeds should include all seeded breeds');

    // Bird breeds must be sorted alphabetically ASC
    for (let i = 0; i < birdBreeds.length - 1; i++) {
      const a = birdBreeds[i].name;
      const b = birdBreeds[i + 1].name;
      assert.ok(
        a.localeCompare(b, undefined, { sensitivity: 'base' }) <= 0,
        `Expected Bird breed "${a}" to be <= "${b}" in alphabetical order`
      );
    }
  } finally {
    server.close();
    server.closeAllConnections?.();
    await db.end();
  }
});
