const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');

test('Self-listing guardrails: reject favorite, meetup, and chat on own pet listing with 400', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  try {
    const [existingPets] = await db.query('SELECT pet_id, user_id, donor_id FROM pets LIMIT 1');
    if (!existingPets.length) return;
    const pet = existingPets[0];
    const ownerId = pet.user_id || pet.donor_id;

    const token = jwt.sign(
      { id: ownerId, role: 'Donor', email: 'owner@test.com' },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );

    // 1. Try to favorite own pet
    const favRes = await fetch(`${base}/api/favourite`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ pet_id: pet.pet_id }),
    });
    assert.equal(favRes.status, 400, 'Self-favoriting should return 400 Bad Request');
    const favBody = await favRes.json();
    assert.equal(favBody.success, false);

    // 2. Try to start a meetup on own pet
    const meetupRes = await fetch(`${base}/api/meetups`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        pet_id: pet.pet_id,
        location: 'Test location',
        time: new Date(Date.now() + 86400000).toISOString(),
      }),
    });
    assert.equal(meetupRes.status, 400, 'Self-meetup request should return 400 Bad Request');
    const meetupBody = await meetupRes.json();
    assert.equal(meetupBody.success, false);

    // 3. Try to start chat with pet_id of own pet
    const chatRes = await fetch(`${base}/api/messages`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        receiver_id: 999999,
        content: 'Hello about this pet',
        pet_id: pet.pet_id,
      }),
    });
    assert.equal(chatRes.status, 400, 'Starting chat on own pet should return 400 Bad Request');
    const chatBody = await chatRes.json();
    assert.equal(chatBody.success, false);
  } finally {
    server.close();
    await db.end();
  }
});
