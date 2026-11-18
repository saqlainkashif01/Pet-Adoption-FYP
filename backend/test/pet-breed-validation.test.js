const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');

test('Pet creation and update accept breed field including newly added breeds like Shih Tzu and Mixed Breed', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  let createdPetId = null;
  const createdBreedIds = [];

  try {
    const [users] = await db.query('SELECT user_id, role, email FROM users LIMIT 1');
    if (!users.length) return;
    const owner = users[0];
    await db.query("INSERT INTO user_verifications (user_id, address, verification_status) VALUES (?, 'Lahore, Pakistan', 'Approved') ON DUPLICATE KEY UPDATE verification_status='Approved'", [owner.user_id]);

    const [types] = await db.query('SELECT type_id FROM animaltypes ORDER BY type_id ASC LIMIT 1');
    if (!types.length) return;
    const typeId = types[0].type_id;

    const uniqueCustomBreed1 = `Shih Tzu`;
    const uniqueCustomBreed2 = `Mixed Breed`;

    const [pre1] = await db.query('SELECT breed_id FROM breeds WHERE type_id=? AND LOWER(breed_name)=LOWER(?)', [typeId, uniqueCustomBreed1]);
    const [pre2] = await db.query('SELECT breed_id FROM breeds WHERE type_id=? AND LOWER(breed_name)=LOWER(?)', [typeId, uniqueCustomBreed2]);

    const token = jwt.sign(
      { id: owner.user_id, role: 'Donor', email: owner.email || 'donor@test.com' },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );

    const createRes = await fetch(`${base}/api/pet/`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        donor_id: String(owner.user_id),
        name: 'Test Pup',
        animal_id: String(typeId),
        is_live: false,
        breed_id: '0',
        breed: uniqueCustomBreed1,
        age: 2,
        gender: 'Male',
        description: 'Friendly test pet',
        image_url: '/uploads/breed-validation-test.jpg',
      }),
    });

    const createBody = await createRes.json();
    assert.equal(createRes.status, 201, `Expected 201 Created, got ${createRes.status}: ${JSON.stringify(createBody)}`);
    assert.equal(createBody.success, true);
    assert.equal(createBody.data.breed, uniqueCustomBreed1);
    assert.ok(createBody.data.pet_id);
    createdPetId = createBody.data.pet_id;

    if (!pre1.length && createBody.data.breed_id) {
      createdBreedIds.push(createBody.data.breed_id);
    }

    const updateRes = await fetch(`${base}/api/pet/${createdPetId}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        pet_id: createdPetId,
        donor_id: String(owner.user_id),
        animal_id: String(typeId),
        breed_id: '',
        breed: uniqueCustomBreed2,
        name: 'Test Pup Updated',
        age: 3,
        gender: 'Male',
        description: 'Updated friendly test pet',
      }),
    });

    const updateBody = await updateRes.json();
    assert.equal(updateRes.status, 200, `Expected 200 OK, got ${updateRes.status}: ${JSON.stringify(updateBody)}`);
    assert.equal(updateBody.success, true);
    assert.equal(updateBody.data.breed, uniqueCustomBreed2);
    assert.equal(updateBody.data.name, 'Test Pup Updated');

    if (!pre2.length && updateBody.data.breed_id) {
      createdBreedIds.push(updateBody.data.breed_id);
    }
  } finally {
    if (createdPetId) {
      await db.query('DELETE FROM pets WHERE pet_id=?', [createdPetId]).catch(() => {});
    }
    for (const bid of createdBreedIds) {
      await db.query('DELETE FROM breeds WHERE breed_id=?', [bid]).catch(() => {});
    }
    server.close();
    server.closeAllConnections?.();
    await db.end();
  }
});
