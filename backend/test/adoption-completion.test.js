const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');
const { evaluateMeetupStatus, checkAndAutoCompleteAdoption } = require('../api/meetup/adoption.service');

test('Adoption auto-completion, pet marking, and feed exclusion', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  let donorId = null;
  let adopterId = null;
  let petId = null;
  let meetupId = null;

  try {
    // 1. Create test donor and adopter
    const donorEmail = `donor_${Date.now()}@example.com`;
    const adopterEmail = `adopter_${Date.now()}@example.com`;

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

    const donorToken = jwt.sign(
      { id: donorId, role: 'Donor', email: donorEmail },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );

    const adopterToken = jwt.sign(
      { id: adopterId, role: 'Adopter', email: adopterEmail },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );

    // 2. Create a test pet
    const [petRes] = await db.query(
      `INSERT INTO pets (name, category, breed, age, gender, is_approved, is_live, status, is_adopted, user_id, donor_id, type_id)
       VALUES ('Buddy', 'dog', 'Boxer', '2', 'Male', 'Approved', 1, 'available', 0, ?, ?, 1)`,
      [donorId, donorId]
    );
    petId = petRes.insertId;

    // Verify pet is returned in public list
    const listRes1 = await fetch(`${base}/api/pet`, {
      headers: { Authorization: `Bearer ${adopterToken}` },
    });
    const listData1 = await listRes1.json();
    console.log('Returned pet IDs:', listData1.data?.map(p => p.pet_id), 'Looking for:', petId);
    assert.equal(listData1.success, true);
    const inPublic1 = listData1.data.some(p => String(p.pet_id) === String(petId));
    assert.equal(inPublic1, true, 'Pet should be present in public list when available');

    // 3. Create a test meetup
    const [meetupRes] = await db.query(
      `INSERT INTO MeetupRequest (pet_id, donor_id, adopter_id, location, time, is_accepted_by_donor, is_accepted_by_adopter, add_verification, status)
       VALUES (?, ?, ?, 'Lahore Model Town', NOW(), 1, 1, 'Applied', 'pending')`,
      [petId, donorId, adopterId]
    );
    meetupId = meetupRes.insertId;

    // 4. Test evaluateMeetupStatus when pending
    const evalBefore = await evaluateMeetupStatus(meetupId);
    assert.equal(evalBefore.isAllGreen, false, 'Should not be all green before CNIC/application approval');

    // 5. Add user verification (CNIC) and application
    await db.query(
      `INSERT INTO user_verifications (user_id, verification_status, cnic_pic)
       VALUES (?, 'verified', 'uploads/cnic.jpg')
       ON DUPLICATE KEY UPDATE verification_status='verified'`,
      [adopterId]
    );

    await db.query(
      `INSERT INTO applications (user_id, meetup_id, verification_status)
       VALUES (?, ?, 'approved')`,
      [adopterId, meetupId]
    );

    // 6. Test evaluateMeetupStatus - now all green!
    const evalAfter = await evaluateMeetupStatus(meetupId);
    assert.equal(evalAfter.isAllGreen, true, 'Should be all green now');

    // 7. Test checkAndAutoCompleteAdoption
    const autoRes = await checkAndAutoCompleteAdoption(meetupId);
    assert.equal(autoRes.completed, true);
    assert.equal(autoRes.newlyCompleted, true);

    // Check DB state
    const [petRows] = await db.query('SELECT status, is_adopted FROM pets WHERE pet_id = ?', [petId]);
    assert.equal(petRows[0].status, 'Adopted');
    assert.equal(Boolean(petRows[0].is_adopted), true);

    const [meetupRows] = await db.query('SELECT status FROM MeetupRequest WHERE meetup_id = ?', [meetupId]);
    assert.equal(meetupRows[0].status, 'completed');

    // 8. Verify pet is EXCLUDED from public feed
    const listRes2 = await fetch(`${base}/api/pet`, {
      headers: { Authorization: `Bearer ${adopterToken}` },
    });
    const listData2 = await listRes2.json();
    assert.equal(listData2.success, true);
    const inPublic2 = listData2.data.some(p => String(p.pet_id) === String(petId));
    assert.equal(inPublic2, false, 'Adopted pet must NOT appear in public list');

    // 9. Verify pet is still visible in donor's personal listings
    const donorPetsRes = await fetch(`${base}/api/pet/user/${donorId}`, {
      headers: { Authorization: `Bearer ${donorToken}` },
    });
    const donorPetsData = await donorPetsRes.json();
    assert.equal(donorPetsData.success, true);
    const inDonorList = donorPetsData.data.some(p => String(p.pet_id) === String(petId));
    assert.equal(inDonorList, true, 'Adopted pet must still appear in donor own listings');

    // 10. Test explicit POST /api/meetups/:id/complete endpoint
    const completeRes = await fetch(`${base}/api/meetups/${meetupId}/complete`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify({}),
    });
    assert.equal(completeRes.status, 200);
    const completeBody = await completeRes.json();
    assert.equal(completeBody.success, true);
    assert.equal(completeBody.data.status, 'completed');
  } finally {
    // Cleanup
    if (meetupId) {
      await db.query('DELETE FROM applications WHERE meetup_id = ?', [meetupId]);
      await db.query('DELETE FROM MeetupRequest WHERE meetup_id = ?', [meetupId]);
    }
    if (petId) {
      await db.query('DELETE FROM pets WHERE pet_id = ?', [petId]);
    }
    if (adopterId) {
      await db.query('DELETE FROM user_verifications WHERE user_id = ?', [adopterId]);
      await db.query('DELETE FROM users WHERE user_id = ?', [adopterId]);
    }
    if (donorId) {
      await db.query('DELETE FROM users WHERE user_id = ?', [donorId]);
    }
    server.close();
    await db.end();
  }
});
