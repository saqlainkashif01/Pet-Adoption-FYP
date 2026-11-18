const { test } = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const fs = require('node:fs');
const app = require('../app');
const db = require('../config/database').promise();
const jwt = require('jsonwebtoken');

test('Donor pet listing and photo upload require unified identity verification (403 when unverified/rejected/pending, 201/200 when verified)', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  const run = Date.now().toString();
  let donorId, petId, typeId, breedId;

  try {
    // 1. Create a donor user
    const [dRes] = await db.query(
      "INSERT INTO users (name, email, password, role) VALUES (?, ?, 'pass123', 'Donor')",
      [`Donor Pet ${run}`, `donor_pet_${run}@gmail.com`]
    );
    donorId = dRes.insertId;
    await db.query("INSERT INTO donors (donor_id, name, location, is_active) VALUES (?, 'Donor Pet', 'Lahore', 1)", [donorId]);

    const donorToken = jwt.sign(
      { id: donorId, email: `donor_pet_${run}@gmail.com`, role: 'Donor' },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );

    const [types] = await db.query('SELECT type_id FROM animaltypes LIMIT 1');
    typeId = types[0].type_id;
    const [breeds] = await db.query('SELECT breed_id, breed_name FROM breeds WHERE type_id=? LIMIT 1', [typeId]);
    breedId = breeds[0].breed_id;

    const petPayload = {
      donor_id: donorId,
      name: 'Fluffy',
      animal_id: String(typeId),
      breed_id: String(breedId),
      breed: breeds[0].breed_name,
      age: 2,
      gender: 'Male',
      description: 'A friendly pet',
      image_url: '/uploads/sample.jpg',
      is_live: true,
    };

    // 2. Unverified donor attempts to list a pet -> 403 Forbidden
    const unverifiedRes = await fetch(`${base}/api/pet`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify(petPayload),
    });
    assert.equal(unverifiedRes.status, 403, 'Unverified donor must receive 403 Forbidden');
    const unverifiedBody = await unverifiedRes.json();
    assert.equal(unverifiedBody.success, false);
    assert.equal(unverifiedBody.message, 'Please complete your profile verification before listing a pet.');

    // 3. Rejected donor attempts to list a pet -> 403 Forbidden
    await db.query(
      "INSERT INTO user_verifications (user_id, address, verification_status, rejection_reason) VALUES (?, 'Gulberg, Lahore', 'Rejected', 'Document unclear') ON DUPLICATE KEY UPDATE verification_status='Rejected'",
      [donorId]
    );

    const rejectedRes = await fetch(`${base}/api/pet`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify(petPayload),
    });
    assert.equal(rejectedRes.status, 403, 'Rejected donor must receive 403 Forbidden');
    const rejectedBody = await rejectedRes.json();
    assert.equal(rejectedBody.success, false);
    assert.equal(rejectedBody.message, 'Please complete your profile verification before listing a pet.');

    // 4. Pending donor attempts to list a pet -> 403 Forbidden
    await db.query(
      "UPDATE user_verifications SET verification_status='Pending', rejection_reason=NULL WHERE user_id=?",
      [donorId]
    );

    const pendingRes = await fetch(`${base}/api/pet`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify(petPayload),
    });
    assert.equal(pendingRes.status, 403, 'Pending donor must receive 403 Forbidden');
    const pendingBody = await pendingRes.json();
    assert.equal(pendingBody.success, false);
    assert.equal(pendingBody.message, 'Your profile verification is under review. You can list pets once approved.');

    // 5. Approved / Verified donor lists a pet -> 201 Created
    await db.query(
      "UPDATE user_verifications SET verification_status='Approved' WHERE user_id=?",
      [donorId]
    );

    const verifiedRes = await fetch(`${base}/api/pet`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`,
      },
      body: JSON.stringify(petPayload),
    });
    assert.equal(verifiedRes.status, 201, 'Verified donor must successfully create pet with 201 Created');
    const verifiedBody = await verifiedRes.json();
    assert.equal(verifiedBody.success, true);
    assert.ok(verifiedBody.data.pet_id);
    petId = verifiedBody.data.pet_id;

    // 6. Test /upload-image/:id endpoint verification gate
    // Set status back to Pending
    await db.query(
      "UPDATE user_verifications SET verification_status='Pending' WHERE user_id=?",
      [donorId]
    );

    const testImgPath = path.join(__dirname, 'fixtures', 'test-pet-photo.jpg');
    fs.mkdirSync(path.dirname(testImgPath), { recursive: true });
    // Write 1x1 JPEG bytes
    const jpegBytes = Buffer.from([
      0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x01, 0x00, 0x48,
      0x00, 0x48, 0x00, 0x00, 0xff, 0xdb, 0x00, 0x43, 0x00, 0x08, 0x06, 0x06, 0x07, 0x06, 0x05, 0x08,
      0x07, 0x07, 0x07, 0x09, 0x09, 0x08, 0x0a, 0x0c, 0x14, 0x0d, 0x0c, 0x0b, 0x0b, 0x0c, 0x19, 0x12,
      0x13, 0x0f, 0x14, 0x1d, 0x1a, 0x1f, 0x1e, 0x1d, 0x1a, 0x1c, 0x1c, 0x20, 0x24, 0x2e, 0x27, 0x20,
      0x22, 0x2c, 0x23, 0x1c, 0x1c, 0x28, 0x37, 0x29, 0x2c, 0x30, 0x31, 0x34, 0x34, 0x34, 0x1f, 0x27,
      0x39, 0x3d, 0x38, 0x32, 0x3c, 0x2e, 0x33, 0x34, 0x32, 0xff, 0xc0, 0x00, 0x0b, 0x08, 0x00, 0x01,
      0x00, 0x01, 0x01, 0x01, 0x11, 0x00, 0xff, 0xc4, 0x00, 0x1f, 0x00, 0x00, 0x01, 0x05, 0x01, 0x01,
      0x01, 0x01, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x02, 0x03, 0x04,
      0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0xff, 0xda, 0x00, 0x08, 0x01, 0x01, 0x00, 0x00, 0x3f,
      0x00, 0xbf, 0x00, 0xff, 0xd9,
    ]);
    fs.writeFileSync(testImgPath, jpegBytes);

    const boundary = '----WebKitFormBoundary7MA4YWxkTrZu0gW';
    const multipartBody = Buffer.concat([
      Buffer.from(`--${boundary}\r\nContent-Disposition: form-data; name="image"; filename="photo.jpg"\r\nContent-Type: image/jpeg\r\n\r\n`),
      jpegBytes,
      Buffer.from(`\r\n--${boundary}--\r\n`),
    ]);

    const uploadPendingRes = await fetch(`${base}/api/pet/upload-image/${petId}`, {
      method: 'POST',
      headers: {
        'Content-Type': `multipart/form-data; boundary=${boundary}`,
        Authorization: `Bearer ${donorToken}`,
      },
      body: multipartBody,
    });
    assert.equal(uploadPendingRes.status, 403, 'Pending donor must be blocked on photo upload with 403');
    const uploadPendingBody = await uploadPendingRes.json();
    assert.equal(uploadPendingBody.message, 'Your profile verification is under review. You can list pets once approved.');

    // Set back to Approved and test successful upload
    await db.query(
      "UPDATE user_verifications SET verification_status='Approved' WHERE user_id=?",
      [donorId]
    );

    const uploadVerifiedRes = await fetch(`${base}/api/pet/upload-image/${petId}`, {
      method: 'POST',
      headers: {
        'Content-Type': `multipart/form-data; boundary=${boundary}`,
        Authorization: `Bearer ${donorToken}`,
      },
      body: multipartBody,
    });
    assert.equal(uploadVerifiedRes.status, 200, 'Verified donor must successfully upload image with 200 OK');
    const uploadVerifiedBody = await uploadVerifiedRes.json();
    assert.equal(uploadVerifiedBody.success, true);

  } finally {
    if (petId) await db.query('DELETE FROM pets WHERE pet_id=?', [petId]).catch(() => {});
    if (donorId) {
      await db.query('DELETE FROM user_verifications WHERE user_id=?', [donorId]).catch(() => {});
      await db.query('DELETE FROM donors WHERE donor_id=?', [donorId]).catch(() => {});
      await db.query('DELETE FROM users WHERE user_id=?', [donorId]).catch(() => {});
    }
    await new Promise((resolve) => server.close(resolve));
    await db.end();
    require('../config/logger').close();
  }
});
