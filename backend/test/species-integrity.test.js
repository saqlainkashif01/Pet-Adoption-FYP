const { test } = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');
const app = require('../app');
const db = require('../config/database').promise();
const { issue } = require('../api/recognition/receipt');

test('PUT/PATCH /api/pet/:id and /api/pets/:id reject changing animal_type / type_id once approved', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  let donorId = null;
  let adminId = null;
  let petId = null;

  try {
    const [types] = await db.query(
      'SELECT type_id, type_name FROM animaltypes ORDER BY type_id ASC LIMIT 2',
    );
    if (types.length < 2) return;
    const typeA = types[0];
    const typeB = types[1];

    const [breedsA] = await db.query(
      'SELECT breed_id FROM breeds WHERE type_id=? LIMIT 1',
      [typeA.type_id],
    );
    if (!breedsA.length) return;

    const stamp = Date.now();
    const [donorRes] = await db.query(
      'INSERT INTO users (name,email,password,role) VALUES (?,?,?,?)',
      ['Species Guard Donor', `sg.donor.${stamp}@gmail.com`, 'unused', 'Donor'],
    );
    donorId = donorRes.insertId;
    await db.query('INSERT INTO donors (donor_id, name) VALUES (?, ?)', [
      donorId,
      'Species Guard Donor',
    ]);
    await db.query("INSERT INTO user_verifications (user_id, address, verification_status) VALUES (?, 'Lahore, Pakistan', 'Approved')", [donorId]);

    const [adminRes] = await db.query(
      'INSERT INTO users (name,email,password,role) VALUES (?,?,?,?)',
      ['Species Guard Admin', `sg.admin.${stamp}@gmail.com`, 'unused', 'Admin'],
    );
    adminId = adminRes.insertId;

    const donorToken = jwt.sign(
      { id: donorId, role: 'Donor' },
      process.env.ACCESS_TOKEN_SECRET,
      { algorithm: 'HS256', expiresIn: '5m' },
    );
    const adminToken = jwt.sign(
      { id: adminId, role: 'Admin' },
      process.env.ACCESS_TOKEN_SECRET,
      { algorithm: 'HS256', expiresIn: '5m' },
    );

    const createRes = await fetch(`${base}/api/pet`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify({
        donor_id: String(donorId),
        name: 'Species Guard Pet',
        animal_id: String(typeA.type_id),
        breed_id: String(breedsA[0].breed_id),
        age: 2,
        gender: 'Male',
        is_live: false,
        description: 'Pending pet',
        image_url: '/uploads/species-guard.jpg',
      }),
    });
    const createJson = await createRes.json();
    assert.equal(createRes.status, 201, JSON.stringify(createJson));
    petId = createJson.data.pet_id;

    // While pending, changing type_id is allowed
    const pendingChangeRes = await fetch(`${base}/api/pet/${petId}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify({ type_id: String(typeB.type_id) }),
    });
    assert.equal(pendingChangeRes.status, 200);

    // Switch back to typeA and approve
    const approveRes = await fetch(`${base}/api/pet/${petId}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`,
      },
      body: JSON.stringify({
        type_id: String(typeA.type_id),
        is_approved: 'Approved',
        is_live: true,
      }),
    });
    assert.equal(approveRes.status, 200);

    // Approved pet: changing type_id / animal_id / animal_type must fail with 400
    for (const [method, path, payload] of [
      ['PUT', `/api/pet/${petId}`, { type_id: String(typeB.type_id) }],
      ['PATCH', `/api/pet/${petId}`, { animal_id: String(typeB.type_id) }],
      ['PUT', `/api/pets/${petId}`, { animal_type: typeB.type_name }],
      ['PATCH', `/api/pets/${petId}`, { animal_type: String(typeB.type_id) }],
    ]) {
      const res = await fetch(`${base}${path}`, {
        method,
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${donorToken}`,
        },
        body: JSON.stringify(payload),
      });
      assert.equal(
        res.status,
        400,
        `Expected 400 for ${method} ${path} with ${JSON.stringify(payload)}, got ${res.status}`,
      );
    }

    // Approved pet: same species + updated recognition_token is allowed
    const recToken = issue(
      {
        species: typeA.type_name.toLowerCase(),
        status: 'suggested',
        candidates: [{ label: 'Updated Breed', species: typeA.type_name.toLowerCase(), score: 0.93 }],
      },
      donorId,
    );
    const sameSpeciesRes = await fetch(`${base}/api/pet/${petId}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify({
        animal_id: String(typeA.type_id),
        name: 'Species Guard Pet Updated',
        recognition_token: recToken,
      }),
    });
    const sameSpeciesJson = await sameSpeciesRes.json();
    assert.equal(sameSpeciesRes.status, 200, JSON.stringify(sameSpeciesJson));
    assert.equal(sameSpeciesJson.data.name, 'Species Guard Pet Updated');
    assert.equal(sameSpeciesJson.data.recognition.candidates[0].label, 'Updated Breed');

    // Missing image on POST /api/pet and POST /api/pets must return 400
    for (const createPath of ['/api/pet', '/api/pets']) {
      const noImgRes = await fetch(`${base}${createPath}`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${donorToken}`,
        },
        body: JSON.stringify({
          donor_id: String(donorId),
          name: 'No Image Pet',
          animal_id: String(typeA.type_id),
          breed_id: String(breedsA[0].breed_id),
          age: 1,
          gender: 'Male',
          is_live: false,
          description: 'Missing image',
        }),
      });
      assert.equal(noImgRes.status, 400, `Expected 400 for ${createPath} without image`);
    }

    // Clearing or omitting image on PUT/PATCH when none is present must return 400
    const clearRes = await fetch(`${base}/api/pets/${petId}`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify({ image_url: '' }),
    });
    assert.equal(clearRes.status, 400, 'Expected 400 when clearing image_url');

    await db.query('UPDATE pets SET image_url=NULL WHERE pet_id=?', [petId]);
    const legacyNoImgUpdate = await fetch(`${base}/api/pet/${petId}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify({ name: 'Should Fail Without Image' }),
    });
    assert.equal(
      legacyNoImgUpdate.status,
      400,
      'Expected 400 when updating a listing that has no image',
    );
  } finally {
    if (petId) {
      await db.query('DELETE FROM pets WHERE pet_id=?', [petId]).catch(() => {});
    }
    if (donorId) {
      await db.query('DELETE FROM user_verifications WHERE user_id=?', [donorId]).catch(() => {});
      await db.query('DELETE FROM donors WHERE donor_id=?', [donorId]).catch(() => {});
      await db.query('DELETE FROM users WHERE user_id=?', [donorId]).catch(() => {});
    }
    if (adminId) {
      await db.query('DELETE FROM users WHERE user_id=?', [adminId]).catch(() => {});
    }
    await new Promise((resolve) => server.close(resolve));
    await db.end();
    require('../config/logger').close();
  }
});
