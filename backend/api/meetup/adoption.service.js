const db = require('../../config/database').promise();

let _ensuredMvCols = false;
async function ensureMeetupVerificationColumns(conn = db) {
  if (_ensuredMvCols) return;
  _ensuredMvCols = true;
  try {
    const [rows] = await conn.query(
      `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
       WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'meetup_verifications' AND COLUMN_NAME = 'admin_verification_status'`
    );
    if (!rows.length) {
      await conn.query(
        "ALTER TABLE meetup_verifications ADD COLUMN admin_verification_status VARCHAR(32) NOT NULL DEFAULT 'Pending'"
      );
    }
  } catch (_) {
    // Ignore if table does not exist in minimal test schemas or column already exists
  }
}

let _ensuredSmCols = false;
async function ensureSecureMeetupColumns(conn = db) {
  if (_ensuredSmCols) return;
  _ensuredSmCols = true;
  const cols = [
    ['donor_confirmed', 'TINYINT(1) NOT NULL DEFAULT 0'],
    ['adopter_confirmed', 'TINYINT(1) NOT NULL DEFAULT 0'],
    ['latitude', 'DECIMAL(10,7) NULL'],
    ['longitude', 'DECIMAL(10,7) NULL'],
  ];
  for (const [col, def] of cols) {
    try {
      const [rows] = await conn.query(
        `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
         WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'SecureMeetup' AND COLUMN_NAME = ?`,
        [col]
      );
      if (!rows.length) {
        await conn.query(`ALTER TABLE SecureMeetup ADD COLUMN ${col} ${def}`);
      }
    } catch (_) {
      // Ignore if table does not exist in minimal test schemas or column already exists
    }
  }
}

/**
 * Evaluates whether all adoption requirements for a meetup are fulfilled.
 *
 * Requirements:
 * 1. application_status is approved (if an application was applied/submitted)
 * 2. user_verification / CNIC is verified / done / approved
 * 3. payment_status is approved / verified / paid (or payment_amount == 0)
 * 4. Meetup handover confirmed (Secure Meetup handover proof submitted or meetup_verifications handover approved)
 * 5. Admin Verification is Approved (mandatory final gate)
 */
async function evaluateMeetupStatus(meetupId, connection = null) {
  const conn = connection || db;
  await ensureMeetupVerificationColumns(conn);
  await ensureSecureMeetupColumns(conn);
  const [meetups] = await conn.query(
    'SELECT m.*, p.name AS pet_name, p.status AS pet_status, p.is_adopted AS pet_is_adopted, ' +
    'p.is_free AS pet_is_free, p.adoption_fee_pkr AS pet_adoption_fee_pkr ' +
    'FROM MeetupRequest m LEFT JOIN pets p ON p.pet_id = m.pet_id WHERE m.meetup_id = ?',
    [meetupId]
  );
  if (!meetups.length) return null;
  const m = meetups[0];

  // 1. Application status
  const [mvRows] = await conn.query(
    'SELECT * FROM meetup_verifications WHERE meetup_id = ? LIMIT 1',
    [meetupId]
  );
  const mv = mvRows[0] || {};

  const [apps] = await conn.query(
    'SELECT * FROM applications WHERE meetup_id = ? OR (user_id = ? AND meetup_id IS NULL) ORDER BY application_id DESC',
    [meetupId, m.adopter_id]
  );
  const app = apps[0];

  const [adoptionApps] = await conn.query(
    'SELECT * FROM adoption_applications WHERE pet_id = ? AND adopter_id = ? ORDER BY application_id DESC LIMIT 1',
    [m.pet_id, m.adopter_id]
  );
  const adoptApp = adoptionApps[0];

  const appStatus = (adoptApp?.status || app?.verification_status || mv.adopter_verification_status || m.add_verification || '').toLowerCase();
  const hasApp = Boolean(adoptApp) || Boolean(app) || String(m.add_verification || '').toLowerCase() === 'applied';
  const applicationApproved = hasApp
    ? ['approved', 'valid', 'done', 'completed'].includes(appStatus)
    : true;

  // Fetch SecureMeetup early so CNIC documents can be evaluated
  const [secRows] = await conn.query(
    'SELECT * FROM SecureMeetup WHERE meetup_id = ? ORDER BY secure_meetup_id DESC LIMIT 1',
    [meetupId]
  );
  const secure = secRows[0];

  // 2. User verification / CNIC (Pre-verified via KYC)
  const [uvRows] = await conn.query(
    'SELECT * FROM user_verifications WHERE user_id = ? LIMIT 1',
    [m.adopter_id]
  );
  const uv = uvRows[0];
  let adopterUser = null;
  try {
    const [uRows] = await conn.query(
      'SELECT role, verification_status FROM users WHERE user_id = ? LIMIT 1',
      [m.adopter_id]
    );
    adopterUser = uRows[0];
  } catch (_) {}
  const uvStatus = (uv?.verification_status || mv.adopter_verification_status || '').toLowerCase();
  const userKycStatus = String(adopterUser?.verification_status || '').toLowerCase();
  const cnicVerified =
    String(adopterUser?.role || '').toLowerCase() === 'ngo' ||
    ['verified', 'valid', 'approved', 'done'].includes(uvStatus) ||
    ['verified', 'valid', 'approved', 'done'].includes(userKycStatus) ||
    Boolean(uv?.cnic_pic && !['rejected', 'invalid'].includes(uvStatus)) ||
    (Boolean(secure?.adopter_id_front_url) && !['rejected', 'invalid'].includes(String(secure?.approval || '').toLowerCase()));

  // 3. Payment status
  const [payments] = await conn.query(
    'SELECT * FROM payments WHERE meetup_id = ? LIMIT 1',
    [meetupId]
  );
  const [transfers] = await conn.query(
    'SELECT * FROM transfer_payment_requests WHERE (meetup_id = ? OR (donor_id = ? AND adopter_id = ?)) ORDER BY request_id DESC LIMIT 1',
    [meetupId, m.donor_id, m.adopter_id]
  );
  const petFee = Number(m.pet_adoption_fee_pkr || 0);
  const mvOrMeetupAmount = Number(m.payment_amount || mv.payment_amount || 0);
  const isFreePet = (Number(m.pet_is_free) === 1 || m.pet_is_free === true || petFee <= 0) && mvOrMeetupAmount <= 0;
  const confirmedPaymentStatuses = new Set(['approved', 'paid', 'completed', 'verified']);
  const paymentApproved = isFreePet ||
    payments.length > 0 ||
    [m.payment_status, mv.payment_status, transfers[0]?.status].some((s) =>
      confirmedPaymentStatuses.has(String(s || '').trim().toLowerCase())
    );

  // 4. Meetup acceptance and Dual-Party Handover Verification (donor_confirmed && adopter_confirmed)
  const mutualAccepted = Boolean(m.is_accepted_by_donor) && Boolean(m.is_accepted_by_adopter);
  const donorConfirmed = Boolean(secure?.donor_confirmed);
  const adopterConfirmed = Boolean(secure?.adopter_confirmed);
  const dualConfirmed = donorConfirmed && adopterConfirmed;
  const meetupVerificationApproved = ['approved', 'verified', 'valid', 'done'].includes(
    String(mv.adopter_verification_status || '').toLowerCase()
  );
  const handoverConfirmed = dualConfirmed || meetupVerificationApproved;

  // 5. Mandatory Admin Verification final gate
  const adminApproved = ['approved', 'verified'].includes(
    String(mv.admin_verification_status || '').trim().toLowerCase()
  );

  const isAllGreen = applicationApproved && cnicVerified && paymentApproved && handoverConfirmed && adminApproved;

  const pendingReasons = [];
  if (!applicationApproved) pendingReasons.push('Adoption application review');
  if (!cnicVerified) pendingReasons.push('Adopter identity (CNIC) verification');
  if (!paymentApproved) pendingReasons.push('Payment confirmation');
  if (!handoverConfirmed) pendingReasons.push('Handover verification proof');
  if (!adminApproved) pendingReasons.push('Admin verification approval');

  return {
    meetup: m,
    isFreePet,
    applicationId: adoptApp?.application_id ?? mv.application_id ?? null,
    applicationApproved,
    cnicVerified,
    paymentApproved,
    mutualAccepted,
    donorConfirmed,
    adopterConfirmed,
    handoverConfirmed,
    adminApproved,
    isAllGreen,
    pendingReasons,
    alreadyCompleted: m.status === 'completed' && String(m.pet_status).toLowerCase() === 'adopted',
  };
}

async function recordCompletedAdoption(conn, meetup, applicationId = null) {
  if (!meetup?.pet_id || !meetup?.adopter_id || !meetup?.donor_id) return;
  try {
    const [existing] = await conn.query(
      "SELECT adoption_id FROM adoptions WHERE meetup_id = ? OR (pet_id = ? AND adopter_id = ? AND status = 'Completed') LIMIT 1",
      [meetup.meetup_id, meetup.pet_id, meetup.adopter_id]
    );
    if (!existing.length) {
      await conn.query(
        "INSERT INTO adoptions (pet_id, adopter_id, donor_id, meetup_id, application_id, status) VALUES (?, ?, ?, ?, ?, 'Completed')",
        [meetup.pet_id, meetup.adopter_id, meetup.donor_id, meetup.meetup_id, applicationId]
      );
    }
  } catch (_) {
    // Non-blocking if adoptions table is unavailable in minimal test schemas
  }
}

/**
 * Checks verification requirements and automatically marks the meetup as 'completed'
 * and the pet as 'Adopted' (is_adopted = 1) if all criteria are green.
 */
async function checkAndAutoCompleteAdoption(meetupId, connection = null) {
  if (!meetupId) return null;
  const evalResult = await evaluateMeetupStatus(meetupId, connection);
  if (!evalResult) return null;
  if (evalResult.alreadyCompleted) return { completed: true, already: true, ...evalResult };

  const conn = connection || db;
  if (evalResult.handoverConfirmed) {
    try {
      const payStatus = evalResult.isFreePet ? 'waived' : 'Pending';
      const payAmount = evalResult.isFreePet ? 0 : Math.max(0, Math.trunc(Number(evalResult.meetup.pet_adoption_fee_pkr || 0)));
      await conn.query(
        `INSERT INTO meetup_verifications (meetup_id, adopter_verification_status, admin_verification_status, payment_status, payment_amount, application_id)
         VALUES (?, 'Approved', 'Approved', ?, ?, ?)
         ON DUPLICATE KEY UPDATE
           adopter_verification_status = IF(adopter_verification_status = 'Rejected', 'Rejected', 'Approved'),
           admin_verification_status = IF(admin_verification_status = 'Rejected', 'Rejected', 'Approved')`,
        [meetupId, payStatus, payAmount, evalResult.applicationId ?? null]
      );
    } catch (_) {}
  }

  if (evalResult.isAllGreen) {
    if (evalResult.isFreePet) {
      await conn.query("UPDATE MeetupRequest SET status = 'completed', payment_status = 'waived', payment_amount = 0 WHERE meetup_id = ?", [meetupId]);
      try {
        await conn.query(
          "INSERT INTO meetup_verifications (meetup_id, payment_status, payment_amount) VALUES (?, 'waived', 0) ON DUPLICATE KEY UPDATE payment_status = 'waived', payment_amount = 0",
          [meetupId]
        );
      } catch (_) {}
    } else {
      await conn.query("UPDATE MeetupRequest SET status = 'completed' WHERE meetup_id = ?", [meetupId]);
    }
    if (evalResult.meetup.pet_id) {
      await conn.query(
        "UPDATE pets SET status = 'Adopted', is_adopted = 1, adopted_by = ? WHERE pet_id = ?",
        [evalResult.meetup.adopter_id, evalResult.meetup.pet_id]
      );
      try {
        await conn.query(
          "UPDATE adoption_applications SET status = 'Completed' WHERE pet_id = ? AND adopter_id = ?",
          [evalResult.meetup.pet_id, evalResult.meetup.adopter_id]
        );
      } catch (_) {}
      await recordCompletedAdoption(conn, evalResult.meetup, evalResult.applicationId);
      try {
        const { scheduleAdoptionCheckups } = require('../../routes/welfareRoutes');
        await scheduleAdoptionCheckups(meetupId, evalResult.meetup.pet_id, evalResult.meetup.adopter_id, conn);
      } catch (err) {
        // Non-blocking for welfare schedule hook
      }
    }

    // Cross-role notifications: Adopter, Donor/NGO, and Admins
    try {
      const { sendNotification, notifyAdmins } = require('../notification/notification.service');
      const petName = evalResult.meetup.pet_name || 'Pet';
      sendNotification({
        userId: evalResult.meetup.adopter_id,
        targetRole: 'adopter',
        title: 'Adoption & Meetup Verified!',
        message: `Congratulations! Adoption for ${petName} is officially verified and completed.`,
        type: 'meetup',
        referenceId: meetupId
      }).catch(() => {});

      sendNotification({
        userId: evalResult.meetup.donor_id,
        targetRole: 'donor',
        title: 'Adoption & Meetup Verified!',
        message: `Handover and adoption for ${petName} is officially verified and completed.`,
        type: 'meetup',
        referenceId: meetupId
      }).catch(() => {});

      notifyAdmins({
        title: 'Meetup & Adoption Verified',
        message: `Meetup #${meetupId} (${petName}) was successfully verified and completed.`,
        type: 'meetup',
        referenceId: meetupId
      }).catch(() => {});
    } catch (_) {}

    return { completed: true, newlyCompleted: true, ...evalResult };
  }

  return { completed: false, ...evalResult };
}

/**
 * Directly finalizes an adoption when Secure Meetup handover is confirmed:
 * - SecureMeetup.approval = 'Approved'
 * - MeetupRequest.status = 'completed'
 * - pets.status = 'Adopted', is_adopted = 1, adopted_by = adopter_id
 * - adoption_applications.status = 'Completed'
 * - Upserts meetup_verifications with adopter_verification_status = 'Approved' and admin_verification_status = 'Approved'
 * - Inserts a record into adoptions if not already present
 */
async function finalizeAdoptionForMeetup(meetupId, meetupRow = null, connection = null) {
  if (!meetupId) return { completed: false };
  const conn = connection || db;
  await ensureMeetupVerificationColumns(conn);
  await ensureSecureMeetupColumns(conn);

  let meetup = meetupRow;
  if (!meetup) {
    const [rows] = await conn.query(
      'SELECT m.*, p.name AS pet_name, p.is_free AS pet_is_free, p.adoption_fee_pkr AS pet_adoption_fee_pkr ' +
      'FROM MeetupRequest m LEFT JOIN pets p ON p.pet_id = m.pet_id WHERE m.meetup_id = ? LIMIT 1',
      [meetupId]
    );
    meetup = rows[0];
  }
  if (!meetup) return { completed: false };

  let applicationId = null;
  if (meetup.pet_id && meetup.adopter_id) {
    try {
      const [adoptApps] = await conn.query(
        'SELECT application_id FROM adoption_applications WHERE pet_id = ? AND adopter_id = ? ORDER BY application_id DESC LIMIT 1',
        [meetup.pet_id, meetup.adopter_id]
      );
      applicationId = adoptApps[0]?.application_id ?? null;
    } catch (_) {}
  }

  try {
    await conn.query("UPDATE SecureMeetup SET approval = 'Approved' WHERE meetup_id = ?", [meetupId]);
  } catch (_) {}

  await conn.query("UPDATE MeetupRequest SET status = 'completed' WHERE meetup_id = ?", [meetupId]);

  if (meetup.pet_id) {
    await conn.query(
      "UPDATE pets SET status = 'Adopted', is_adopted = 1, adopted_by = ? WHERE pet_id = ?",
      [meetup.adopter_id, meetup.pet_id]
    );
    try {
      await conn.query(
        "UPDATE adoption_applications SET status = 'Completed' WHERE pet_id = ? AND adopter_id = ?",
        [meetup.pet_id, meetup.adopter_id]
      );
    } catch (_) {}
  }

  try {
    const petFee = Number(meetup.pet_adoption_fee_pkr || 0);
    const isFreePet = Number(meetup.pet_is_free) === 1 || meetup.pet_is_free === true || petFee <= 0;
    const payStatus = isFreePet ? 'waived' : (meetup.payment_status || 'Pending');
    const payAmount = isFreePet ? 0 : Math.max(0, Math.trunc(Number(meetup.payment_amount || petFee || 0)));
    await conn.query(
      `INSERT INTO meetup_verifications (meetup_id, adopter_verification_status, admin_verification_status, payment_status, payment_amount, application_id)
       VALUES (?, 'Approved', 'Approved', ?, ?, ?)
       ON DUPLICATE KEY UPDATE
         adopter_verification_status = 'Approved',
         admin_verification_status = 'Approved'`,
      [meetupId, payStatus, payAmount, applicationId]
    );
  } catch (_) {}

  await recordCompletedAdoption(conn, meetup, applicationId);

  if (meetup.pet_id && meetup.adopter_id) {
    try {
      const { scheduleAdoptionCheckups } = require('../../routes/welfareRoutes');
      await scheduleAdoptionCheckups(meetupId, meetup.pet_id, meetup.adopter_id, conn);
    } catch (_) {
      // Non-blocking for welfare schedule hook
    }
  }

  return { completed: true, meetup, applicationId };
}

async function isPaymentVerifiedForMeetup(meetupId, meetupRow = null, connection = null) {
  const conn = connection || db;
  let m = meetupRow;
  if (!m && meetupId) {
    const [rows] = await conn.query(
      'SELECT m.*, p.is_free AS pet_is_free, p.adoption_fee_pkr AS pet_adoption_fee_pkr ' +
      'FROM MeetupRequest m LEFT JOIN pets p ON p.pet_id = m.pet_id WHERE m.meetup_id = ? LIMIT 1',
      [meetupId]
    );
    m = rows[0];
  }
  if (!m) return { isFreePet: false, paymentApproved: false, feePkr: 0 };

  const [mvRows] = await conn.query(
    'SELECT * FROM meetup_verifications WHERE meetup_id = ? LIMIT 1',
    [meetupId]
  );
  const mv = mvRows[0] || {};

  const petFee = Number(m.pet_adoption_fee_pkr ?? m.fee ?? m.adoption_fee ?? 0);
  const mvOrMeetupAmount = Number(m.payment_amount || mv.payment_amount || 0);
  const effectiveFee = Math.max(petFee, mvOrMeetupAmount);
  const isFreePet =
    (Number(m.pet_is_free) === 1 || m.pet_is_free === true || petFee <= 0) &&
    mvOrMeetupAmount <= 0;

  if (isFreePet) {
    return { isFreePet: true, paymentApproved: true, feePkr: 0 };
  }

  const confirmedPaymentStatuses = new Set(['approved', 'paid', 'completed', 'verified']);
  const [payments] = await conn.query(
    'SELECT * FROM payments WHERE meetup_id = ? LIMIT 1',
    [meetupId]
  );
  const [transfers] = await conn.query(
    'SELECT * FROM transfer_payment_requests WHERE (meetup_id = ? OR (donor_id = ? AND adopter_id = ?)) ORDER BY request_id DESC LIMIT 1',
    [meetupId, m.donor_id, m.adopter_id]
  );

  const hasPaidRow = payments.some((p) => {
    const st = String(p?.status || '').trim().toLowerCase();
    return !st || confirmedPaymentStatuses.has(st);
  });

  const paymentApproved =
    hasPaidRow ||
    [m.payment_status, mv.payment_status, transfers[0]?.status].some((s) =>
      confirmedPaymentStatuses.has(String(s || '').trim().toLowerCase())
    );

  return { isFreePet: false, paymentApproved, feePkr: effectiveFee };
}

module.exports = {
  ensureMeetupVerificationColumns,
  ensureSecureMeetupColumns,
  evaluateMeetupStatus,
  checkAndAutoCompleteAdoption,
  recordCompletedAdoption,
  finalizeAdoptionForMeetup,
  isPaymentVerifiedForMeetup,
};
