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
        headers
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

test('NGO Registration, Admin Verification, and Stray Claim RBAC', async () => {
  const { server, port } = await makeServer();
  const stamp = Date.now();

  try {
    // 1. Create an admin token
    const adminToken = jwt.sign(
      { id: 999999, email: 'admin.test@example.com', role: 'Admin' },
      process.env.ACCESS_TOKEN_SECRET || 'secret'
    );
    // Insert admin record into users if needed so foreign key or queries don't fail
    await db.query(
      `INSERT INTO users (user_id, name, email, password, role, verification_status)
       VALUES (999999, 'Test Admin', 'admin.test@example.com', 'dummy', 'Admin', 'Not Required')
       ON DUPLICATE KEY UPDATE role='Admin'`
    );

    // 2. Test standard user registration (Adopter)
    const adopterRes = await request(port, '/api/auth/register', 'POST', {
      name: 'Standard Adopter',
      email: `adopter.${stamp}@gmail.com`,
      phone_number: '03001234567',
      password: 'Password@123',
      role: 'Adopter'
    });
    if (adopterRes.status !== 201) {
      console.log('Adopter register failed:', adopterRes.status, adopterRes.body);
    }
    assert.equal(adopterRes.status, 201, 'Standard user signup should return 201');
    const adopterId = adopterRes.body.data.user_id;

    // Check verification_status is 'Not Required'
    const [adopterRows] = await db.query('SELECT verification_status FROM users WHERE user_id = ?', [adopterId]);
    assert.equal(adopterRows[0].verification_status, 'Not Required');

    // 3. Test NGO registration via /api/auth/register
    const ngoRes = await request(port, '/api/auth/register', 'POST', {
      name: 'Hope Animal Shelter Rep',
      email: `ngo.${stamp}@gmail.com`,
      phone_number: '03007654321',
      password: 'Password@123',
      role: 'ngo',
      org_name: 'Hope Animal Shelter',
      registration_number: 'REG-LAHORE-2026',
      verification_doc_url: '/uploads/cert_demo.jpg'
    });
    if (ngoRes.status !== 201) {
      console.log('NGO register failed:', ngoRes.status, ngoRes.body);
    }
    assert.equal(ngoRes.status, 201, 'NGO registration should return 201');
    const ngoId = ngoRes.body.data.user_id;

    // Check verification_status is 'Pending'
    const [ngoRows] = await db.query(
      'SELECT role, org_name, registration_number, verification_doc_url, verification_status FROM users WHERE user_id = ?',
      [ngoId]
    );
    assert.equal(ngoRows[0].role, 'ngo');
    assert.equal(ngoRows[0].org_name, 'Hope Animal Shelter');
    assert.equal(ngoRows[0].registration_number, 'REG-LAHORE-2026');
    assert.equal(ngoRows[0].verification_status, 'Pending');

    // 4. Admin GET /api/admin/ngos
    const listRes = await request(port, '/api/admin/ngos', 'GET', null, adminToken);
    assert.equal(listRes.status, 200);
    assert.ok(Array.isArray(listRes.body.data));
    const found = listRes.body.data.find((n) => n.user_id === ngoId || String(n.user_id) === String(ngoId));
    assert.ok(found, 'Newly registered NGO must be listed in GET /api/admin/ngos');
    assert.equal(found.org_name, 'Hope Animal Shelter');
    assert.equal(found.verification_status, 'Pending');

    // Non-admin GET /api/admin/ngos must be 403
    const ngoToken = jwt.sign(
      { id: ngoId, email: `ngo_${stamp}@example.com`, role: 'ngo' },
      process.env.ACCESS_TOKEN_SECRET || 'secret'
    );
    const forbiddenRes = await request(port, '/api/admin/ngos', 'GET', null, ngoToken);
    assert.equal(forbiddenRes.status, 403, 'Non-admin cannot access GET /api/admin/ngos');

    // 5. Test stray claim restriction
    // Seed a dummy stray report
    const [strayResult] = await db.query(
      `INSERT INTO stray_reports (reporter_email, species, condition_severity, latitude, longitude, status)
       VALUES ('reporter@example.com', 'Dog', 'Injured', 31.52, 74.35, 'Reported')`
    );
    const strayId = strayResult.insertId;

    // Standard user tries to claim -> 403
    const userToken = jwt.sign(
      { id: adopterId, email: `adopter_${stamp}@example.com`, role: 'Adopter' },
      process.env.ACCESS_TOKEN_SECRET || 'secret'
    );
    const userClaimRes = await request(port, `/api/strays/${strayId}/claim`, 'PATCH', {}, userToken);
    assert.equal(userClaimRes.status, 403, 'Standard user must NOT be able to claim stray');

    // Unverified NGO tries to claim -> 403
    const unverifiedNgoClaimRes = await request(port, `/api/strays/${strayId}/claim`, 'PATCH', {}, ngoToken);
    assert.equal(unverifiedNgoClaimRes.status, 403, 'Unverified NGO must NOT be able to claim stray');

    // 6. Admin verifies NGO: PATCH /api/admin/verify-ngo/:id
    const verifyRes = await request(
      port,
      `/api/admin/verify-ngo/${ngoId}`,
      'PATCH',
      { status: 'Verified' },
      adminToken
    );
    assert.equal(verifyRes.status, 200, 'Admin verification must succeed');
    assert.equal(verifyRes.body.data.verification_status, 'Verified');

    // 7. Verified NGO claims stray -> 200 SUCCESS!
    const verifiedNgoClaimRes = await request(port, `/api/strays/${strayId}/claim`, 'PATCH', {}, ngoToken);
    assert.equal(verifiedNgoClaimRes.status, 200, 'Verified NGO must be able to claim stray');
    assert.equal(verifiedNgoClaimRes.body.data.status, 'Claimed');

    // 7b. Verified NGO cancels claim via POST -> 200 SUCCESS and status reset to Reported!
    const cancelPostRes = await request(port, `/api/strays/${strayId}/cancel-claim`, 'POST', {}, ngoToken);
    assert.equal(cancelPostRes.status, 200, 'Verified NGO must be able to cancel claim via POST');
    assert.equal(cancelPostRes.body.stray.status, 'Reported', 'Status must reset to Reported');
    assert.equal(cancelPostRes.body.stray.claimed_by, null, 'claimed_by must be null');
    assert.equal(cancelPostRes.body.stray.claimed_at, null, 'claimed_at must be null');

    // 7c. Re-claim and cancel via PATCH
    await request(port, `/api/strays/${strayId}/claim`, 'PATCH', {}, ngoToken);
    const cancelPatchRes = await request(port, `/api/strays/${strayId}/cancel-claim`, 'PATCH', {}, ngoToken);
    assert.equal(cancelPatchRes.status, 200, 'Verified NGO must be able to cancel claim via PATCH');
    assert.equal(cancelPatchRes.body.stray.status, 'Reported', 'Status must reset to Reported');
    assert.equal(cancelPatchRes.body.stray.claimed_by, null, 'claimed_by must be null');

    // 8. Admin rejects NGO
    const rejectRes = await request(
      port,
      `/api/admin/verify-ngo/${ngoId}`,
      'PATCH',
      { status: 'Rejected' },
      adminToken
    );
    assert.equal(rejectRes.status, 200);
    assert.equal(rejectRes.body.data.verification_status, 'Rejected');

    // Clean up
    await db.query('DELETE FROM stray_reports WHERE id = ?', [strayId]);
    await db.query('DELETE FROM users WHERE user_id IN (?, ?, 999999)', [adopterId, ngoId]);
    await db.query('DELETE FROM adopters WHERE adopter_id = ?', [adopterId]);
    await db.query('DELETE FROM donors WHERE donor_id = ?', [ngoId]);
    console.log('✅ ALL NGO VERIFICATION TESTS PASSED!');
  } finally {
    server.close();
    process.exit(0);
  }
});
