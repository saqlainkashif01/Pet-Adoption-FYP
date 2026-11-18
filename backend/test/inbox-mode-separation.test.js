const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');

test('Inbox threads and unread counts are separated by active mode (donor vs adopter)', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  const createdUsers = [];
  const createdPets = [];
  const tokens = {};

  async function api(route, method, body, actor, expectedStatus = 200) {
    const res = await fetch(`${base}${route}`, {
      method,
      headers: {
        Authorization: `Bearer ${tokens[actor]}`,
        ...(body ? { 'Content-Type': 'application/json' } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
    });
    const json = await res.json();
    assert.equal(
      res.status,
      expectedStatus,
      `${method} ${route} -> ${JSON.stringify(json)}`
    );
    return json.data;
  }

  try {
    const suffix = Date.now();
    for (const [key, role] of [
      ['A', 'Donor'],
      ['B', 'Adopter'],
    ]) {
      const [u] = await db.query(
        'INSERT INTO users (name, email, password, role) VALUES (?, ?, ?, ?)',
        [`Mode User ${key}`, `mode.${key.toLowerCase()}.${suffix}@gmail.com`, 'unused', role]
      );
      createdUsers.push(u.insertId);
      tokens[key] = jwt.sign(
        { id: u.insertId, role, email: `mode.${key.toLowerCase()}.${suffix}@gmail.com` },
        process.env.ACCESS_TOKEN_SECRET,
        { expiresIn: '10m' }
      );
    }

    const [breeds] = await db.query('SELECT breed_id, type_id FROM breeds LIMIT 1');
    const typeId = breeds[0]?.type_id ?? 1;
    const breedId = breeds[0]?.breed_id ?? 1;

    // User A owns Pet P1; User B owns Pet P2.
    const [p1] = await db.query(
      "INSERT INTO pets (donor_id, user_id, name, type_id, breed_id, breed, age, gender, description, category, is_approved, is_live) VALUES (?, ?, 'PetOne', ?, ?, 'Test', 1, 'Male', '', 'cat', 'Approved', 1)",
      [createdUsers[0], createdUsers[0], typeId, breedId]
    );
    createdPets.push(p1.insertId);

    const [p2] = await db.query(
      "INSERT INTO pets (donor_id, user_id, name, type_id, breed_id, breed, age, gender, description, category, is_approved, is_live) VALUES (?, ?, 'PetTwo', ?, ?, 'Test', 2, 'Female', '', 'dog', 'Approved', 1)",
      [createdUsers[1], createdUsers[1], typeId, breedId]
    );
    createdPets.push(p2.insertId);

    // Owner cannot start a fresh chat on own pet listing.
    await api(
      '/api/messages',
      'POST',
      { receiver_id: createdUsers[1], content: 'Self listing start', pet_id: p1.insertId },
      'A',
      400
    );

    // B (acting as adopter) inquires on A's Pet P1.
    await api(
      '/api/messages',
      'POST',
      { receiver_id: createdUsers[0], content: 'Hi, interested in PetOne', pet_id: p1.insertId },
      'B'
    );

    // A (acting as adopter) inquires on B's Pet P2.
    await api(
      '/api/messages',
      'POST',
      { receiver_id: createdUsers[1], content: 'Hi, interested in PetTwo', pet_id: p2.insertId },
      'A'
    );
    await api(
      '/api/messages',
      'POST',
      { receiver_id: createdUsers[0], content: 'PetTwo is available!', pet_id: p2.insertId },
      'B'
    );

    // For User A in Donor Mode: only P1 thread (1 unread from B).
    const donorInboxA = await api(
      `/api/messages/user/${createdUsers[0]}?role=donor`,
      'GET',
      null,
      'A'
    );
    assert.equal(donorInboxA.length, 1);
    assert.equal(String(donorInboxA[0].pet_id), String(p1.insertId));
    assert.equal(String(donorInboxA[0].donor_id), String(createdUsers[0]));
    assert.equal(donorInboxA[0].role, 'donor');
    assert.equal(donorInboxA[0].unread_count, 1);

    // For User A in Adopter Mode: only P2 thread (1 unread from B).
    const adopterInboxA = await api(
      `/api/messages/user/${createdUsers[0]}?role=adopter`,
      'GET',
      null,
      'A'
    );
    assert.equal(adopterInboxA.length, 1);
    assert.equal(String(adopterInboxA[0].pet_id), String(p2.insertId));
    assert.equal(String(adopterInboxA[0].donor_id), String(createdUsers[1]));
    assert.equal(adopterInboxA[0].role, 'adopter');
    assert.equal(adopterInboxA[0].unread_count, 1);

    // Opening P1 thread marks ONLY P1 unread messages read, leaving P2 unread untouched.
    const p1Messages = await api(
      `/api/messages/between/${createdUsers[0]}/${createdUsers[1]}?pet_id=${p1.insertId}`,
      'GET',
      null,
      'A'
    );
    assert.equal(p1Messages.length, 1);

    const donorUnreadAfter = await api(
      `/api/messages/unread/${createdUsers[0]}?role=donor`,
      'GET',
      null,
      'A'
    );
    assert.equal(donorUnreadAfter.total_unread, 0);

    const adopterUnreadAfter = await api(
      `/api/messages/unread/${createdUsers[0]}?role=adopter`,
      'GET',
      null,
      'A'
    );
    assert.equal(adopterUnreadAfter.total_unread, 1);

    // A (donor of P1) can reply on P1 thread because B already inquired.
    await api(
      '/api/messages',
      'POST',
      { receiver_id: createdUsers[1], content: 'Yes, PetOne is available!', pet_id: p1.insertId },
      'A'
    );

    const bAdopterInbox = await api(
      `/api/messages/user/${createdUsers[1]}?role=adopter`,
      'GET',
      null,
      'B'
    );
    assert.equal(bAdopterInbox.length, 1);
    assert.equal(String(bAdopterInbox[0].pet_id), String(p1.insertId));
    assert.equal(bAdopterInbox[0].unread_count, 1);
  } finally {
    for (const id of createdUsers) {
      await db.query('DELETE FROM Message WHERE sender_id=? OR receiver_id=?', [id, id]);
    }
    for (const petId of createdPets) {
      await db.query('DELETE FROM pets WHERE pet_id=?', [petId]);
    }
    for (const id of createdUsers) {
      await db.query('DELETE FROM users WHERE user_id=?', [id]);
    }
    await new Promise((resolve) => server.close(resolve));
    await db.end();
    require('../config/logger').close();
  }
});
