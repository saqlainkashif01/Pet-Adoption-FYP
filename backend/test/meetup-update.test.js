const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');

test('Meetup update routes and payload verification', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  let createdMeetupId = null;

  try {
    // Find or create test users and pet
    const [donors] = await db.query("SELECT user_id, email FROM users WHERE role='Donor' LIMIT 1");
    const [adopters] = await db.query("SELECT user_id, email FROM users WHERE role='Adopter' LIMIT 1");
    const [pets] = await db.query("SELECT pet_id, user_id, donor_id FROM pets WHERE is_live=1 AND is_approved='Approved' LIMIT 1");

    if (!donors.length || !adopters.length || !pets.length) {
      console.log('Skipping meetup test: missing donor, adopter, or live pet fixture.');
      return;
    }

    const donor = donors[0];
    const adopter = adopters[0];
    const pet = pets[0];

    const donorToken = jwt.sign(
      { id: donor.user_id, role: 'Donor', email: donor.email },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );

    const adopterToken = jwt.sign(
      { id: adopter.user_id, role: 'Adopter', email: adopter.email },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );

    // Insert a test meetup directly into MeetupRequest
    const [result] = await db.query(
      `INSERT INTO MeetupRequest (pet_id, donor_id, adopter_id, location, time, is_accepted_by_donor, is_accepted_by_adopter, add_verification)
       VALUES (?, ?, ?, ?, NOW(), 0, 0, 'Pending')`,
      [pet.pet_id, donor.user_id, adopter.user_id, 'Initial Test Park']
    );
    createdMeetupId = result.insertId;

    // 1. Test PUT /api/meetups/:id (Update location & accepted_by_donor)
    const res1 = await fetch(`${base}/api/meetups/${createdMeetupId}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify({
        location: 'Updated Central Park',
        accepted_by_donor: true,
      }),
    });
    assert.equal(res1.status, 200, `PUT /api/meetups/:id failed with status ${res1.status}`);
    const body1 = await res1.json();
    assert.equal(body1.success, true);
    assert.equal(body1.data.location, 'Updated Central Park');
    assert.equal(Boolean(body1.data.is_accepted_by_donor), true);

    // 2. Test PUT /api/meetup/:id (Singular /api/meetup route with date and verification_status)
    const newDate = new Date(Date.now() + 86400000).toISOString();
    const res2 = await fetch(`${base}/api/meetup/${createdMeetupId}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify({
        date: newDate,
        verification_status: 'Applied',
      }),
    });
    assert.equal(res2.status, 200, `PUT /api/meetup/:id failed with status ${res2.status}`);
    const body2 = await res2.json();
    assert.equal(body2.success, true);
    assert.equal(body2.data.add_verification, 'Applied');

    // 3. Test PATCH /api/meetups/:id (Adopter acceptance)
    const res3 = await fetch(`${base}/api/meetups/${createdMeetupId}`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adopterToken}`,
      },
      body: JSON.stringify({
        accepted_by_adopter: true,
      }),
    });
    assert.equal(res3.status, 200, `PATCH /api/meetups/:id failed with status ${res3.status}`);
    const body3 = await res3.json();
    assert.equal(body3.success, true);
    assert.equal(Boolean(body3.data.is_accepted_by_adopter), true);

    // 4. Test PUT /api/meetups with meetup_id in body
    const res4 = await fetch(`${base}/api/meetups`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify({
        meetup_id: createdMeetupId,
        location: 'Final Meetup Location',
        add_verification: 'Pending',
      }),
    });
    assert.equal(res4.status, 200, `PUT /api/meetups without path param failed with status ${res4.status}`);
    const body4 = await res4.json();
    assert.equal(body4.success, true);
    assert.equal(body4.data.location, 'Final Meetup Location');
    assert.equal(body4.data.add_verification, 'Pending');

  } finally {
    if (createdMeetupId) {
      try {
        await db.query('DELETE FROM MeetupRequest WHERE meetup_id=?', [createdMeetupId]);
      } catch (_) {}
    }
    server.close();
    await db.end();
  }
});
