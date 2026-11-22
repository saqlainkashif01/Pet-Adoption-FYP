const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');

test('GET /api/recommendations succeeds with favorites and preferences', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  let donorId = null;
  let adopterId = null;
  let petId = null;

  try {
    const timestamp = Date.now();
    const donorEmail = `donor_${timestamp}@example.com`;
    const adopterEmail = `adopter_${timestamp}@example.com`;

    const [donorRes] = await db.query(
      "INSERT INTO users (email, name, role, password) VALUES (?, 'Test Donor', 'Donor', 'testpass123')",
      [donorEmail]
    );
    donorId = donorRes.insertId;

    const [adopterRes] = await db.query(
      "INSERT INTO users (email, name, role, password) VALUES (?, 'Test Adopter', 'Adopter', 'testpass123')",
      [adopterEmail]
    );
    adopterId = adopterRes.insertId;

    const adopterToken = jwt.sign(
      { id: adopterId, role: 'Adopter', email: adopterEmail },
      process.env.ACCESS_TOKEN_SECRET || 'secret',
      { expiresIn: '1h' }
    );

    // Create a live, approved pet
    const [petRes] = await db.query(
      `INSERT INTO pets (name, category, breed, age, gender, is_approved, is_live, status, is_adopted, user_id, donor_id, type_id, care_profile)
       VALUES ('Rex', 'dog', 'Golden Retriever', '2', 'Male', 'Approved', 1, 'available', 0, ?, ?, 1, ?)`,
      [donorId, donorId, JSON.stringify({ energy: 'playful', apartment: 'yes' })]
    );
    petId = petRes.insertId;

    // Insert adopter preferences
    await db.query(
      `INSERT INTO adopter_preferences (user_id, living_space, hours_away_per_day, activity_level, pet_experience, preferred_species, is_completed)
       VALUES (?, 'apartment', 4, 'moderate', 'first_time', 'any', 1)
       ON DUPLICATE KEY UPDATE is_completed=1, preferred_species='any'`,
      [adopterId]
    );

    // Insert favorite for the adopter
    await db.query(
      'INSERT INTO favorites (user_id, pet_id) VALUES (?, ?)',
      [adopterId, petId]
    );

    // Call GET /api/recommendations
    const recRes = await fetch(`${base}/api/recommendations`, {
      headers: { Authorization: `Bearer ${adopterToken}` },
    });
    const recBody = await recRes.json();

    assert.equal(recRes.status, 200, `Expected 200 but got ${recRes.status}: ${JSON.stringify(recBody)}`);
    assert.equal(recBody.success, true);
    assert.equal(recBody.data.questionnaire_required, false);
    assert.ok(Array.isArray(recBody.data.items));

    // Verify pet properties in recommendations
    if (recBody.data.items.length > 0) {
      const firstPet = recBody.data.items[0].pet;
      assert.ok(firstPet.animal, 'Expected pet.animal to be defined');
      assert.ok(firstPet.category, 'Expected pet.category to be defined');
    }

    // Call GET /api/recommendations/:petId
    const singleRes = await fetch(`${base}/api/recommendations/${petId}`, {
      headers: { Authorization: `Bearer ${adopterToken}` },
    });
    const singleBody = await singleRes.json();

    assert.equal(singleRes.status, 200, `Expected 200 but got ${singleRes.status}: ${JSON.stringify(singleBody)}`);
    assert.equal(singleBody.success, true);
    assert.equal(singleBody.data.questionnaire_required, false);
    assert.ok(singleBody.data.pet);
    assert.ok(singleBody.data.pet.animal);
    assert.ok(singleBody.data.pet.category);
  } finally {
    if (adopterId) {
      await db.query('DELETE FROM favorites WHERE user_id=?', [adopterId]);
      await db.query('DELETE FROM adopter_preferences WHERE user_id=?', [adopterId]);
      await db.query('DELETE FROM users WHERE user_id=?', [adopterId]);
    }
    if (petId) {
      await db.query('DELETE FROM pets WHERE pet_id=?', [petId]);
    }
    if (donorId) {
      await db.query('DELETE FROM users WHERE user_id=?', [donorId]);
    }
    server.close();
    await db.end();
  }
});
