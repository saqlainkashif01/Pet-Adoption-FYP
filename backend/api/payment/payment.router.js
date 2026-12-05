const express = require('express');
const crypto = require('crypto');
const db = require('../../config/database').promise();
const { checkToken } = require('../auth/token_validation');
const { success, failure } = require('../common/response');
const resourceRouter = require('../resources/resource.router');
const router = express.Router();
router.use(checkToken);

function configured() { return /^sk_test_/.test(process.env.STRIPE_SECRET_KEY || ''); }
async function stripe(path, data, idempotencyKey) {
  const response = await fetch(`https://api.stripe.com/v1/payment_intents${path}`, {
    method: data ? 'POST' : 'GET',
    headers: { Authorization: `Bearer ${process.env.STRIPE_SECRET_KEY}`, 'Content-Type': 'application/x-www-form-urlencoded',
      ...(idempotencyKey ? { 'Idempotency-Key': idempotencyKey } : {}) },
    body: data ? new URLSearchParams(data) : undefined,
    signal: AbortSignal.timeout(20000),
  });
  const value = await response.json();
  if (!response.ok) throw new Error('Payment provider rejected the request');
  return value;
}
async function ownsMeetup(userId, meetupId) {
  const [rows] = await db.query('SELECT meetup_id FROM MeetupRequest WHERE meetup_id=? AND adopter_id=?', [meetupId, userId]);
  return rows.length > 0;
}
async function savePayment(userId, meetupId, amount, intent) {
  if (intent.status !== 'succeeded' || intent.livemode || intent.currency !== 'pkr' || intent.amount !== amount * 100 ||
      String(intent.metadata?.user_id) !== String(userId) || String(intent.metadata?.meetup_id) !== String(meetupId)) return null;
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();
    await connection.query('SELECT meetup_id FROM MeetupRequest WHERE meetup_id=? FOR UPDATE', [meetupId]);
    const [existing] = await connection.query('SELECT * FROM payments WHERE meetup_id=? LIMIT 1',[meetupId]);
    if (existing.length && existing[0].stripe_intent_id !== intent.id) {
      await connection.rollback();
      return null;
    }
    await connection.query(`INSERT INTO payments (user_id,meetup_id,amount,stripe_intent_id) VALUES (?,?,?,?)
      ON DUPLICATE KEY UPDATE payment_id=LAST_INSERT_ID(payment_id)`, [userId, meetupId, amount, intent.id]);
    const [rows] = await connection.query('SELECT * FROM payments WHERE stripe_intent_id=?', [intent.id]);
    await connection.query(`INSERT INTO meetup_verifications (meetup_id,payment_status,payment_id) VALUES (?,'Paid',?)
      ON DUPLICATE KEY UPDATE payment_status='Paid',payment_id=VALUES(payment_id)`, [meetupId, rows[0].payment_id]);
    await connection.commit();
    try {
      await require('../meetup/adoption.service').checkAndAutoCompleteAdoption(meetupId);
    } catch (_) {}
    return rows[0];
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally { connection.release(); }
}
async function fetchMeetupPetFee(meetupId) {
  const [rows] = await db.query(
    'SELECT m.meetup_id, m.pet_id, p.is_free, p.adoption_fee_pkr FROM MeetupRequest m LEFT JOIN pets p ON p.pet_id = m.pet_id WHERE m.meetup_id = ? LIMIT 1',
    [meetupId]
  );
  const row = rows[0] || null;
  if (!row) return { row: null, isFree: false, feePkr: 0 };
  const feePkr = Math.max(0, Math.trunc(Number(row.adoption_fee_pkr || 0)));
  const isFree = Number(row.is_free) === 1 || row.is_free === true || feePkr === 0;
  return { row, isFree, feePkr };
}
async function markPaymentWaived(meetupId) {
  await db.query(
    `INSERT INTO meetup_verifications (meetup_id,payment_status,payment_amount) VALUES (?,'waived',0)
     ON DUPLICATE KEY UPDATE payment_status='waived',payment_amount=0`,
    [meetupId]
  );
  await db.query(
    "UPDATE MeetupRequest SET payment_status='waived', payment_amount=0 WHERE meetup_id=?",
    [meetupId]
  );
  try {
    await require('../meetup/adoption.service').checkAndAutoCompleteAdoption(meetupId);
  } catch (_) {}
}
async function createIntentLocked(req, res) {
  const meetupId = req.body.meetup_id;
  if (!/^\d+$/.test(String(meetupId))) return failure(res, 400, 'Enter a valid meetup');
  if (!await ownsMeetup(req.user.id, meetupId)) return failure(res, 403, 'This meetup does not belong to you');
  const { isFree, feePkr } = await fetchMeetupPetFee(meetupId);
  if (isFree) {
    await markPaymentWaived(meetupId);
    return success(res, { waived: true, is_free: true, amount: 0, payment_status: 'waived' });
  }
  if (!configured()) return failure(res, 503, 'Payments are unavailable until the administrator configures a Stripe test account');
  const amount = feePkr > 0 ? feePkr : Number(req.body.amount);
  if (!Number.isSafeInteger(amount) || amount < 20 || amount > 1000000) return failure(res, 400, 'Enter a valid payment amount and meetup');
  const [paid] = await db.query('SELECT payment_id FROM payments WHERE user_id=? AND meetup_id=? LIMIT 1', [req.user.id, meetupId]);
  if (paid.length) return failure(res, 409, 'This meetup already has a completed payment');
  try {
    const [previous] = await db.query('SELECT intent_id,amount FROM payment_intents WHERE user_id=? AND meetup_id=? ORDER BY created_at DESC LIMIT 1', [req.user.id, meetupId]);
    if (previous.length) {
      const intent = await stripe(`/${encodeURIComponent(previous[0].intent_id)}`);
      if (intent.status === 'succeeded') {
        const payment = await savePayment(req.user.id, meetupId, previous[0].amount, intent);
        if (!payment) return failure(res,409,'Payment could not be verified; contact support');
        return failure(res, 409, 'Payment already completed; refresh the meetup');
      }
      if (intent.status !== 'canceled') {
        if (previous[0].amount !== amount) return failure(res, 409, 'An existing payment session uses a different amount');
        return success(res, { client_secret: intent.client_secret, amount });
      }
    }
    const key = crypto.createHash('sha256').update(`pet-adoption:${req.user.id}:${meetupId}:${amount}:${previous[0]?.intent_id || 'initial'}`).digest('hex');
    const intent = await stripe('', { amount: String(amount * 100), currency: 'pkr', 'payment_method_types[]': 'card',
      'metadata[user_id]': String(req.user.id), 'metadata[meetup_id]': String(meetupId) }, key);
    await db.query('INSERT INTO payment_intents (intent_id,user_id,meetup_id,amount) VALUES (?,?,?,?)', [intent.id, req.user.id, meetupId, amount]);
    return success(res, { client_secret: intent.client_secret, amount });
  } catch (error) { return failure(res, 502, 'The payment provider is unavailable or the account configuration needs attention'); }
}
async function createIntent(req,res) {
  if (!/^\d+$/.test(String(req.body.meetup_id))) return failure(res,400,'Enter a valid meetup');
  const connection = await db.getConnection();
  const key = `pet-payment:${req.body.meetup_id}`;
  let locked = false;
  try {
    const [rows] = await connection.query('SELECT GET_LOCK(?, 0) AS acquired',[key]);
    locked = rows[0].acquired === 1;
    if (!locked) return failure(res,409,'A payment request is already in progress. Refresh before retrying.');
    return await createIntentLocked(req,res);
  } finally {
    try { if (locked) await connection.query('SELECT RELEASE_LOCK(?)',[key]); }
    finally { connection.release(); }
  }
}
router.post('/', async (req, res) => {
  const meetupId = req.body.meetup_id;
  if (!/^\d+$/.test(String(meetupId)) || !await ownsMeetup(req.user.id, meetupId)) return failure(res, 400, 'Invalid payment details');
  const { isFree, feePkr } = await fetchMeetupPetFee(meetupId);
  if (isFree) {
    await markPaymentWaived(meetupId);
    return success(res, { meetup_id: meetupId, amount: 0, payment_status: 'waived', waived: true, is_free: true }, 200);
  }
  if (!configured()) return failure(res, 503, 'Payments are not configured');
  const amount = feePkr > 0 ? feePkr : Number(req.body.amount);
  if (!Number.isSafeInteger(amount) || amount < 20 || amount > 1000000) return failure(res, 400, 'Invalid payment details');
  const [intents] = await db.query('SELECT intent_id FROM payment_intents WHERE user_id=? AND meetup_id=? AND amount=? ORDER BY created_at DESC LIMIT 1', [req.user.id, meetupId, amount]);
  if (!intents.length) return failure(res, 409, 'Create a payment session first');
  try {
    const payment = await savePayment(req.user.id, meetupId, amount, await stripe(`/${encodeURIComponent(intents[0].intent_id)}`));
    if (!payment) return failure(res, 409, 'The provider has not confirmed this payment');
    return success(res, payment, 201);
  } catch (error) { return failure(res, 502, 'Could not verify payment with the provider'); }
});
router.use(resourceRouter({ table: 'payments', id: 'payment_id', fields: ['user_id','meetup_id','amount'], adminWrite: true }));
module.exports = { router, createIntent };
