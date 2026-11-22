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

test('In-App Notification Center & NGO Stray Alert System', async () => {
  const { server, port } = await makeServer();
  const stamp = Date.now();

  let ngoUserId = null;
  let reporterUserId = null;
  let ngoToken = null;
  let reporterToken = null;
  let strayReportId = null;

  try {
    // 1. Create an NGO user and a normal Adopter reporter user
    const [ngoInsert] = await db.query(
      `INSERT INTO users (name, email, password, role, is_rescuer, organization_name, verification_status)
       VALUES (?, ?, 'hashedpass', 'ngo', 1, 'Paws Shelter NGO', 'Approved')`,
      [`NGO Test ${stamp}`, `ngo_${stamp}@shelter.org`]
    );
    ngoUserId = ngoInsert.insertId;
    ngoToken = jwt.sign(
      { id: ngoUserId, email: `ngo_${stamp}@shelter.org`, role: 'ngo' },
      process.env.ACCESS_TOKEN_SECRET || 'secretKey',
      { algorithm: 'HS256' }
    );

    const [repInsert] = await db.query(
      `INSERT INTO users (name, email, password, role)
       VALUES (?, ?, 'hashedpass', 'Adopter')`,
      [`Bystander ${stamp}`, `bystander_${stamp}@gmail.com`]
    );
    reporterUserId = repInsert.insertId;
    await db.query(
      `INSERT INTO adopters (adopter_id, is_active) VALUES (?, 1)
       ON DUPLICATE KEY UPDATE is_active = 1`,
      [reporterUserId]
    );
    reporterToken = jwt.sign(
      { id: reporterUserId, email: `bystander_${stamp}@gmail.com`, role: 'Adopter' },
      process.env.ACCESS_TOKEN_SECRET || 'secretKey',
      { algorithm: 'HS256' }
    );

    // 2. Submit a new stray report as the bystander reporter
    const reportRes = await request(
      port,
      '/api/strays',
      'POST',
      {
        species: 'Dog',
        detected_breed: 'Golden Retriever',
        condition_severity: 'Injured',
        latitude: 31.5001,
        longitude: 74.3401,
        location_label: 'Gulberg Main Blvd',
        description: 'Friendly stray found wandering near market.'
      },
      reporterToken
    );

    assert.equal(reportRes.status, 201, `Failed to submit report: ${JSON.stringify(reportRes.body)}`);
    strayReportId = reportRes.body.report.id;
    assert.ok(strayReportId, 'Stray report should have an ID');

    // 3. Give async insert a moment, then check NGO notifications
    await new Promise((r) => setTimeout(r, 200));

    const notifRes = await request(port, '/api/notifications', 'GET', null, ngoToken);
    assert.equal(notifRes.status, 200);
    assert.ok(notifRes.body.success, 'Notifications call should succeed');
    assert.ok(Array.isArray(notifRes.body.notifications), 'notifications should be an array');
    assert.ok(notifRes.body.unread_count >= 1, 'NGO should have at least 1 unread notification');

    const alert = notifRes.body.notifications.find((n) => Number(n.reference_id) === Number(strayReportId));
    assert.ok(alert, 'Should find the notification for the newly reported stray');
    assert.equal(alert.type, 'stray_alert');
    assert.equal(alert.is_read, false);
    assert.ok(alert.title.includes('Stray Reported'), `Title was: ${alert.title}`);
    assert.ok(alert.message.includes('Dog'), `Message should contain Dog: ${alert.message}`);

    // 4. Test PATCH /api/notifications/:id/read
    const markSingleRes = await request(
      port,
      `/api/notifications/${alert.id}/read`,
      'PATCH',
      {},
      ngoToken
    );
    assert.equal(markSingleRes.status, 200);
    assert.ok(markSingleRes.body.success);

    // Verify unread count decremented
    const afterSingleRes = await request(port, '/api/notifications', 'GET', null, ngoToken);
    const updatedAlert = afterSingleRes.body.notifications.find((n) => Number(n.id) === Number(alert.id));
    assert.equal(updatedAlert.is_read, true);

    // 5. Test cluster escalation to Critical
    const escalateRes = await request(
      port,
      '/api/strays',
      'POST',
      {
        species: 'Dog',
        detected_breed: 'Golden Retriever',
        condition_severity: 'Critical',
        latitude: 31.5002, // very close -> triggers spatial deduplication cluster
        longitude: 74.3402,
        location_label: 'Gulberg Main Blvd',
        description: 'Dog got hit by car, urgently critical!'
      },
      reporterToken
    );
    assert.equal(escalateRes.status, 200);
    assert.equal(escalateRes.body.merged, true);

    await new Promise((r) => setTimeout(r, 200));

    // Verify NGO received the Critical escalation alert
    const afterEscalateRes = await request(port, '/api/notifications', 'GET', null, ngoToken);
    const criticalAlert = afterEscalateRes.body.notifications.find(
      (n) => Number(n.reference_id) === Number(strayReportId) && n.title.includes('Critical')
    );
    assert.ok(criticalAlert, 'NGO should have received a Critical Stray Alert notification');

    // 6. Test PATCH /api/notifications/read-all
    const markAllRes = await request(port, '/api/notifications/read-all', 'PATCH', {}, ngoToken);
    assert.equal(markAllRes.status, 200);
    assert.ok(markAllRes.body.success);

    const finalRes = await request(port, '/api/notifications', 'GET', null, ngoToken);
    assert.equal(finalRes.body.unread_count, 0, 'Unread count should be 0 after mark-all-read');

    // 7. Test Role-Scoped Notification Filtering for Dual-Role Users
    const [dualUserInsert] = await db.query(
      `INSERT INTO users (name, email, password, role)
       VALUES (?, ?, 'hashedpass', 'Adopter')`,
      [`Dual User ${stamp}`, `dual_${stamp}@test.com`]
    );
    const dualUserId = dualUserInsert.insertId;
    const dualToken = jwt.sign(
      { id: dualUserId, email: `dual_${stamp}@test.com`, role: 'Adopter' },
      process.env.ACCESS_TOKEN_SECRET || 'secretKey',
      { algorithm: 'HS256' }
    );

    const { sendNotification } = require('../api/notification/notification.service');
    // Send 1 adopter notification and 1 donor notification to the same user
    await sendNotification({
      userId: dualUserId,
      targetRole: 'adopter',
      title: 'New 95% Pet Match!',
      message: 'Bella matches your lifestyle preferences.',
      type: 'match',
      referenceId: 101
    });
    await sendNotification({
      userId: dualUserId,
      targetRole: 'donor',
      title: 'New Adoption Request',
      message: 'Someone applied to adopt Charlie.',
      type: 'adoption',
      referenceId: 102
    });

    // Fetch as Adopter: should see only match notification
    const adopterRes = await request(port, '/api/notifications?role=adopter', 'GET', null, dualToken);
    assert.equal(adopterRes.status, 200);
    assert.equal(adopterRes.body.unread_count, 1, 'Adopter unread count should be 1');
    assert.equal(adopterRes.body.notifications.length, 1);
    assert.equal(adopterRes.body.notifications[0].target_role, 'adopter');
    assert.equal(adopterRes.body.notifications[0].type, 'match');

    // Fetch as Donor: should see only adoption request notification
    const donorRes = await request(port, '/api/notifications?role=donor', 'GET', null, dualToken);
    assert.equal(donorRes.status, 200);
    assert.equal(donorRes.body.unread_count, 1, 'Donor unread count should be 1');
    assert.equal(donorRes.body.notifications.length, 1);
    assert.equal(donorRes.body.notifications[0].target_role, 'donor');
    assert.equal(donorRes.body.notifications[0].type, 'adoption');

    // Mark all as read as Donor: should only mark Donor notification as read
    const markDonorRes = await request(port, '/api/notifications/read-all?role=donor', 'PATCH', {}, dualToken);
    assert.equal(markDonorRes.status, 200);

    // Verify Donor unread count is now 0
    const donorAfterRes = await request(port, '/api/notifications?role=donor', 'GET', null, dualToken);
    assert.equal(donorAfterRes.body.unread_count, 0);

    // Verify Adopter unread count is STILL 1
    const adopterAfterRes = await request(port, '/api/notifications?role=adopter', 'GET', null, dualToken);
    assert.equal(adopterAfterRes.body.unread_count, 1);
    assert.equal(adopterAfterRes.body.notifications[0].is_read, false);

    // Cleanup dual user
    await db.query('DELETE FROM notifications WHERE user_id = ?', [dualUserId]);
    await db.query('DELETE FROM users WHERE user_id = ?', [dualUserId]);

    console.log('✅ ALL NOTIFICATION TESTS PASSED!');
  } finally {
    // Cleanup test data
    if (strayReportId) {
      await db.query('DELETE FROM stray_reports WHERE id = ?', [strayReportId]);
      await db.query('DELETE FROM notifications WHERE reference_id = ?', [strayReportId]);
    }
    if (ngoUserId) {
      await db.query('DELETE FROM notifications WHERE user_id = ?', [ngoUserId]);
      await db.query('DELETE FROM users WHERE user_id = ?', [ngoUserId]);
    }
    if (reporterUserId) {
      await db.query('DELETE FROM adopters WHERE adopter_id = ?', [reporterUserId]);
      await db.query('DELETE FROM users WHERE user_id = ?', [reporterUserId]);
    }
    server.close();
    process.exit(0);
  }
});
