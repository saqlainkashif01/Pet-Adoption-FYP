const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('http');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');

function makeServer() {
  return new Promise((resolve) => {
    const server = http.createServer(app);
    server.listen(0, () => {
      const port = server.address().port;
      resolve({ server, port });
    });
  });
}

function request(port, path, method = 'GET', body = null, token = null) {
  return new Promise((resolve, reject) => {
    const headers = { 'Content-Type': 'application/json' };
    if (token) headers['Authorization'] = `Bearer ${token}`;
    const payload = body ? JSON.stringify(body) : null;
    if (payload) headers['Content-Length'] = Buffer.byteLength(payload);

    const req = http.request(
      {
        hostname: 'localhost',
        port,
        path,
        method,
        headers,
      },
      (res) => {
        let data = '';
        res.on('data', (chunk) => (data += chunk));
        res.on('end', () => {
          let json = null;
          try {
            json = JSON.parse(data);
          } catch (_) {
            json = data;
          }
          resolve({ status: res.statusCode, body: json });
        });
      }
    );
    req.on('error', reject);
    if (payload) req.write(payload);
    req.end();
  });
}

test('NGO Hybrid Account: Pet Listing, Provenance Tagging & Adoption Capabilities', async () => {
  const { server, port } = await makeServer();
  const stamp = Date.now();

  let ngoUserId = null;
  let otherDonorId = null;
  let ngoPetId = null;
  let donorPetId = null;
  let meetupId = null;

  try {
    // 1. Create verified NGO user
    const [ngoUserRes] = await db.query(
      `INSERT INTO users (name, email, password, role, is_rescuer, organization_name, org_name, verification_status)
       VALUES ('Shelter Staff', 'shelter_${stamp}@example.com', 'hashedpw', 'ngo', 1, 'Hope Animal Shelter', 'Hope Animal Shelter', 'Verified')`
    );
    ngoUserId = ngoUserRes.insertId;
    await db.query(`INSERT IGNORE INTO donors (donor_id, name) VALUES (?, 'Hope Animal Shelter')`, [ngoUserId]);
    await db.query(`INSERT IGNORE INTO adopters (adopter_id, name) VALUES (?, 'Hope Animal Shelter')`, [ngoUserId]);

    // 2. Create another verified donor user
    const [donorUserRes] = await db.query(
      `INSERT INTO users (name, email, password, role, verification_status)
       VALUES ('Regular Donor', 'donor_${stamp}@example.com', 'hashedpw', 'Donor', 'Verified')`
    );
    otherDonorId = donorUserRes.insertId;
    await db.query(`INSERT IGNORE INTO donors (donor_id, name) VALUES (?, 'Regular Donor')`, [otherDonorId]);
    await db.query(`INSERT IGNORE INTO user_verifications (user_id, verification_status) VALUES (?, 'Approved')`, [otherDonorId]);

    const secret = process.env.ACCESS_TOKEN_SECRET || 'secret';
    const ngoToken = jwt.sign({ id: ngoUserId, email: `shelter_${stamp}@example.com`, role: 'ngo' }, secret);
    const donorToken = jwt.sign({ id: otherDonorId, email: `donor_${stamp}@example.com`, role: 'Donor' }, secret);

    // 3. NGO lists a pet via POST /api/pets
    const listRes = await request(
      port,
      '/api/pets',
      'POST',
      {
        name: 'Shelter Pup',
        animal_type: 1, // Dog
        breed: 'Labrador',
        age: 2,
        gender: 'Male',
        description: 'Walk-in surrendered puppy at shelter',
        image_url: '/uploads/demo-dog.png',
        is_live: true,
      },
      ngoToken
    );
    assert.equal(listRes.status, 201, 'Verified NGO must be able to list a pet');
    ngoPetId = listRes.body.data.pet_id;
    assert.ok(ngoPetId, 'Should return created pet_id');

    // Approve the pet so it is live
    await db.query("UPDATE pets SET is_approved='Approved', is_live=1 WHERE pet_id=?", [ngoPetId]);

    // 4. Test GET /api/pets/:id provenance tagging
    const getPetRes = await request(port, `/api/pets/${ngoPetId}`, 'GET', null, donorToken);
    assert.equal(getPetRes.status, 200);
    const petData = getPetRes.body.data;
    assert.equal(petData.is_shelter_listing, true, 'is_shelter_listing must be true');
    assert.equal(petData.shelter_name, 'Hope Animal Shelter', 'shelter_name must match org_name');
    assert.equal(petData.shelter_verified, true, 'shelter_verified must be true');

    // 5. Test GET /api/pets/my-pets for NGO
    const myPetsRes = await request(port, '/api/pets/my-pets', 'GET', null, ngoToken);
    assert.equal(myPetsRes.status, 200, 'GET /api/pets/my-pets must succeed');
    assert.ok(Array.isArray(myPetsRes.body.data), 'my-pets should return a list');
    const myPet = myPetsRes.body.data.find((p) => String(p.pet_id) === String(ngoPetId));
    assert.ok(myPet, 'NGO listed pet must appear in my-pets');

    // 6. Regular Donor lists a pet
    const donorListRes = await request(
      port,
      '/api/pets',
      'POST',
      {
        name: 'Donor Kitten',
        animal_type: 2, // Cat
        breed: 'Persian',
        age: 1,
        gender: 'Female',
        description: 'Friendly home kitten',
        image_url: '/uploads/demo-cat.png',
        is_live: true,
      },
      donorToken
    );
    assert.equal(donorListRes.status, 201);
    donorPetId = donorListRes.body.data.pet_id;
    await db.query("UPDATE pets SET is_approved='Approved', is_live=1 WHERE pet_id=?", [donorPetId]);

    // Non-shelter pet provenance tagging
    const getDonorPetRes = await request(port, `/api/pets/${donorPetId}`, 'GET', null, ngoToken);
    assert.equal(getDonorPetRes.status, 200);
    assert.equal(getDonorPetRes.body.data.is_shelter_listing, false, 'Regular donor pet is not a shelter listing');
    assert.equal(getDonorPetRes.body.data.shelter_verified, false);

    // 7. NGO acts as Adopter to request a meetup on Donor's pet
    // Ensure NGO has completed preferences questionnaire
    await db.query(
      `INSERT INTO adopter_preferences (user_id, has_other_pets, is_completed)
       VALUES (?, 'none', 1)
       ON DUPLICATE KEY UPDATE is_completed=1`,
      [ngoUserId]
    );

    const meetupRes = await request(
      port,
      '/api/meetup',
      'POST',
      {
        pet_id: donorPetId,
        location: 'Lahore Model Town Park',
        time: new Date(Date.now() + 86400000).toISOString(),
        add_verification: 'Pending',
      },
      ngoToken
    );
    assert.equal(meetupRes.status, 201, 'NGO must be able to request a meetup as adopter');
    meetupId = meetupRes.body.data.meetup_id;
    assert.ok(meetupId, 'Meetup should be created');

    console.log('✅ ALL NGO HYBRID TESTS PASSED!');
  } finally {
    if (meetupId) await db.query('DELETE FROM MeetupRequest WHERE meetup_id = ?', [meetupId]);
    if (ngoPetId) await db.query('DELETE FROM pets WHERE pet_id = ?', [ngoPetId]);
    if (donorPetId) await db.query('DELETE FROM pets WHERE pet_id = ?', [donorPetId]);
    if (ngoUserId) {
      await db.query('DELETE FROM adopter_preferences WHERE user_id = ?', [ngoUserId]);
      await db.query('DELETE FROM donors WHERE donor_id = ?', [ngoUserId]);
      await db.query('DELETE FROM adopters WHERE adopter_id = ?', [ngoUserId]);
      await db.query('DELETE FROM users WHERE user_id = ?', [ngoUserId]);
    }
    if (otherDonorId) {
      await db.query('DELETE FROM user_verifications WHERE user_id = ?', [otherDonorId]);
      await db.query('DELETE FROM donors WHERE donor_id = ?', [otherDonorId]);
      await db.query('DELETE FROM users WHERE user_id = ?', [otherDonorId]);
    }
    server.close();
    process.exit(0);
  }
});
