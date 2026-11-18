const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');

test('Donor meetup scheduling requires unified identity verification (403 when unverified/pending, 201 when verified)', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  const run = Date.now().toString();
  let donorId, adopterId, petId, breedId, typeId;

  try {
    // 1. Create donor and adopter users
    const [dRes] = await db.query(
      "INSERT INTO users (name, email, password, role) VALUES (?, ?, 'pass123', 'Donor')",
      [`Donor ${run}`, `donor_verify_${run}@gmail.com`]
    );
    donorId = dRes.insertId;
    await db.query("INSERT INTO donors (donor_id, name, location, is_active) VALUES (?, 'Donor', 'Lahore', 1)", [donorId]);

    const [aRes] = await db.query(
      "INSERT INTO users (name, email, password, role) VALUES (?, ?, 'pass123', 'Adopter')",
      [`Adopter ${run}`, `adopter_verify_${run}@gmail.com`]
    );
    adopterId = aRes.insertId;
    await db.query("INSERT INTO adopters (adopter_id, name, location, is_active) VALUES (?, 'Adopter', 'Lahore', 1)", [adopterId]);

    // Adopter lifestyle questionnaire must be completed
    await db.query(
      `INSERT INTO adopter_preferences (user_id, living_space, hours_away_per_day, activity_level, pet_experience, grooming_willingness, monthly_budget, noise_tolerance, is_completed)
       VALUES (?, 'house_small_yard', 2, 'moderate', 'some', 'moderate', 'medium', 'medium', 1)`,
      [adopterId]
    );

    const donorToken = jwt.sign({ id: donorId, email: `donor_verify_${run}@gmail.com`, role: 'Donor' }, process.env.ACCESS_TOKEN_SECRET, { expiresIn: '1h' });
    const adopterToken = jwt.sign({ id: adopterId, email: `adopter_verify_${run}@gmail.com`, role: 'Adopter' }, process.env.ACCESS_TOKEN_SECRET, { expiresIn: '1h' });

    // Get an existing breed and type
    const [breeds] = await db.query('SELECT breed_id, type_id, breed_name FROM breeds LIMIT 1');
    breedId = breeds[0].breed_id;
    typeId = breeds[0].type_id;

    // Create a live, approved pet for the donor
    const [pRes] = await db.query(
      `INSERT INTO pets (name, category, breed, breed_id, age, gender, is_approved, is_live, status, donor_id, user_id, type_id)
       VALUES ('VerifyPet', 'dog', ?, ?, 2, 'Male', 'Approved', 1, 'available', ?, ?, ?)`,
      [breeds[0].breed_name, breedId, donorId, donorId, typeId]
    );
    petId = pRes.insertId;

    const meetupPayload = {
      pet_id: petId,
      donor_id: donorId,
      adopter_id: adopterId,
      location: 'Liberty Market, Lahore',
      time: new Date(Date.now() + 86400000).toISOString(),
      is_accepted_by_donor: true,
      is_accepted_by_adopter: false,
    };

    // 2. Unverified donor attempts to schedule a meetup -> 403 Forbidden
    const unverifiedRes = await fetch(`${base}/api/meetups`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify(meetupPayload),
    });
    assert.equal(unverifiedRes.status, 403, 'Unverified donor must receive 403 Forbidden');
    const unverifiedBody = await unverifiedRes.json();
    assert.equal(unverifiedBody.success, false);
    assert.match(unverifiedBody.message, /verified/i, 'Message must state verification requirement');

    // 3. Pending donor attempts to schedule a meetup -> 403 Forbidden
    await db.query(
      "INSERT INTO user_verifications (user_id, address, verification_status) VALUES (?, 'Model Town, Lahore', 'Pending') ON DUPLICATE KEY UPDATE verification_status='Pending'",
      [donorId]
    );

    const pendingRes = await fetch(`${base}/api/meetups`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify(meetupPayload),
    });
    assert.equal(pendingRes.status, 403, 'Pending donor must receive 403 Forbidden');
    const pendingBody = await pendingRes.json();
    assert.equal(pendingBody.success, false);

    // 4. Approved / Verified donor schedules a meetup -> 201 Created
    await db.query(
      "UPDATE user_verifications SET verification_status='Approved' WHERE user_id=?",
      [donorId]
    );

    const verifiedRes = await fetch(`${base}/api/meetups`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify(meetupPayload),
    });
    assert.equal(verifiedRes.status, 201, 'Verified donor must successfully schedule meetup with 201 Created');
    const verifiedBody = await verifiedRes.json();
    assert.equal(verifiedBody.success, true);
    assert.ok(verifiedBody.data.meetup_id);

    // 5. Downstream meetup acceptance works untouched
    const meetupId = verifiedBody.data.meetup_id;
    const acceptRes = await fetch(`${base}/api/meetups/${meetupId}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adopterToken}`,
      },
      body: JSON.stringify({ is_accepted_by_adopter: true }),
    });
    assert.equal(acceptRes.status, 200, 'Downstream acceptance must succeed');

  } finally {
    if (petId) await db.query('DELETE FROM pets WHERE pet_id=?', [petId]);
    if (donorId) {
      await db.query('DELETE FROM MeetupRequest WHERE donor_id=?', [donorId]);
      await db.query('DELETE FROM user_verifications WHERE user_id=?', [donorId]);
      await db.query('DELETE FROM donors WHERE donor_id=?', [donorId]);
      await db.query('DELETE FROM users WHERE user_id=?', [donorId]);
    }
    if (adopterId) {
      await db.query('DELETE FROM adopter_preferences WHERE user_id=?', [adopterId]);
      await db.query('DELETE FROM adopters WHERE adopter_id=?', [adopterId]);
      await db.query('DELETE FROM users WHERE user_id=?', [adopterId]);
    }
    server.close();
    await db.end();
  }
});
