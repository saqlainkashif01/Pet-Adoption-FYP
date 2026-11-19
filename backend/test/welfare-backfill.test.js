const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');
const db = require('../config/database').promise();
const welfareRoutes = require('../routes/welfareRoutes');
const app = require('../app');

async function runVerification() {
  console.log('--- 1. Testing setupWelfareTables and backfill ---');
  await welfareRoutes.setupWelfareTables();

  console.log('--- 2. Checking Simba in pets table ---');
  const [simbaRows] = await db.query("SELECT pet_id, name, breed, image_url, status, is_adopted, feature_embedding FROM pets WHERE name LIKE '%simba%'");
  assert.equal(simbaRows.length > 0, true, 'Simba must exist');
  const simba = simbaRows[0];
  console.log(`Simba found: pet_id=${simba.pet_id}, status=${simba.status}, is_adopted=${simba.is_adopted}`);
  
  let embedding = simba.feature_embedding;
  if (typeof embedding === 'string') embedding = JSON.parse(embedding);
  assert.equal(Array.isArray(embedding), true, 'Simba must have feature_embedding as Array');
  assert.equal(embedding.length, 1280, 'Simba feature_embedding must be exactly 1280 dimensions');
  console.log('Simba baseline 1280-D embedding is verified.');

  console.log('--- 3. Checking adoption_checkups for Simba & Saqlain ---');
  const [checkups] = await db.query(
    "SELECT * FROM adoption_checkups WHERE pet_id = ? AND adopter_id = ? ORDER BY due_date ASC",
    [simba.pet_id, 125]
  );
  console.log(`Found ${checkups.length} checkups for Simba and adopter 125:`);
  for (const c of checkups) {
    console.log(`- ID: ${c.id}, Milestone: ${c.milestone_label}, Due: ${c.due_date}, Status: ${c.status}, Risk: ${c.risk_score}`);
  }
  assert.equal(checkups.length, 2, 'Must have exactly 2 checkup rows for Simba and adopter 125');
  assert.equal(checkups[0].milestone_label, '7-Day Check-In');
  assert.equal(checkups[1].milestone_label, '30-Day Check-In');

  console.log('--- 4. Testing Idempotency ---');
  await welfareRoutes.backfillAdoptedPetsCheckups();
  const [checkupsAfter] = await db.query(
    "SELECT * FROM adoption_checkups WHERE pet_id = ? AND adopter_id = ?",
    [simba.pet_id, 125]
  );
  assert.equal(checkupsAfter.length, 2, 'Idempotent: Should still have exactly 2 checkup rows');
  console.log('Idempotency verified.');

  console.log('--- 5. Testing GET /api/welfare/my-checkups as saqlain12@gmail.com ---');
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  try {
    const token = jwt.sign(
      { id: 125, email: 'saqlain12@gmail.com', role: 'Adopter' },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );

    const res = await fetch(`${base}/api/welfare/my-checkups`, {
      headers: { Authorization: `Bearer ${token}` }
    });
    const body = await res.json();
    console.log(`GET /api/welfare/my-checkups response status: ${res.status}, success: ${body.success}`);
    assert.equal(res.status, 200);
    assert.equal(body.success, true);
    assert.equal(Array.isArray(body.data), true);

    const simbaCheckups = body.data.filter(c => String(c.pet_id) === String(simba.pet_id));
    console.log(`Simba checkups returned for saqlain12@gmail.com: ${simbaCheckups.length}`);
    for (const sc of simbaCheckups) {
      console.log(`  Milestone: ${sc.milestone_label}, Pet: ${sc.pet_name}, Adopter: ${sc.adopter_email}`);
    }
    assert.equal(simbaCheckups.length >= 2, true, 'Saqlain must see Simba check-ins');
    const milestoneLabels = simbaCheckups.map(c => c.milestone_label);
    assert.equal(milestoneLabels.includes('7-Day Check-In'), true);
    assert.equal(milestoneLabels.includes('30-Day Check-In'), true);

    console.log('--- 6. Testing match by email when user_id is alternate ---');
    // Token with email = saqlain12@gmail.com
    const tokenEmail = jwt.sign(
      { id: 125, email: 'saqlain12@gmail.com', role: 'Adopter' },
      process.env.ACCESS_TOKEN_SECRET,
      { expiresIn: '1h' }
    );
    const resEmail = await fetch(`${base}/api/welfare/my-checkups`, {
      headers: { Authorization: `Bearer ${tokenEmail}` }
    });
    const bodyEmail = await resEmail.json();
    assert.equal(bodyEmail.success, true);
    const hasSimba = bodyEmail.data.some(c => c.pet_name === 'Simba');
    assert.equal(hasSimba, true, 'Matches by email so saqlain12@gmail.com sees Simba');

    console.log('--- 7. Testing submission of checkup by saqlain12@gmail.com ---');
    const checkupToSubmit = checkups[0];
    const submitRes = await fetch(`${base}/api/welfare/checkups/${checkupToSubmit.id}/submit`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`
      },
      body: JSON.stringify({
        photo_url: simba.image_url,
        health_status: 'Healthy & Settled',
        adopter_notes: 'Simba is playful, affectionate, and eating very well!'
      })
    });
    const submitBody = await submitRes.json();
    console.log(`Submit status: ${submitRes.status}, data:`, submitBody.data?.ai_verification_status, submitBody.data?.risk_score);
    assert.equal(submitRes.status, 200);
    assert.equal(submitBody.success, true);
    assert.equal(submitBody.data.status, 'Submitted');
    assert.equal(submitBody.data.ai_verification_status, 'Verified Match');
    assert.equal(submitBody.data.risk_score, 'Low');

    console.log('All verification checks PASSED successfully!');
  } finally {
    server.close();
    process.exit(0);
  }
}

runVerification().catch(err => {
  console.error('Verification FAILED:', err);
  process.exit(1);
});
