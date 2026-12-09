const db = require('../../config/database').promise();

/**
 * Evaluates whether all adoption requirements for a meetup are fulfilled.
 *
 * Requirements:
 * 1. application_status is approved (if an application was applied/submitted)
 * 2. user_verification / CNIC is verified / done / approved
 * 3. payment_status is approved / verified / paid (or payment_amount == 0)
 * 4. Meetup accepted by both donor and adopter (or Secure Meetup handover proof submitted)
 */
async function evaluateMeetupStatus(meetupId, connection = null) {
  const conn = connection || db;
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

  // 2. User verification / CNIC
  const [uvRows] = await conn.query(
    'SELECT * FROM user_verifications WHERE user_id = ? LIMIT 1',
    [m.adopter_id]
  );
  const uv = uvRows[0];
  const uvStatus = (uv?.verification_status || mv.adopter_verification_status || '').toLowerCase();
  const cnicVerified = ['verified', 'valid', 'approved', 'done'].includes(uvStatus) ||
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
  const isFreePet = Number(m.pet_is_free) === 1 || m.pet_is_free === true || Number(m.pet_adoption_fee_pkr || 0) <= 0;
  const pStatus = (m.payment_status || mv.payment_status || transfers[0]?.status || '').toLowerCase();
  const pAmount = Number(m.payment_amount ?? mv.payment_amount ?? transfers[0]?.amount ?? 0);
  const paymentApproved = isFreePet ||
    pAmount === 0 ||
    payments.length > 0 ||
    ['approved', 'verified', 'paid', 'waived', 'not_required'].includes(pStatus);

  // 4. Meetup acceptance or Secure Meetup handover proof
  const mutualAccepted = Boolean(m.is_accepted_by_donor) && Boolean(m.is_accepted_by_adopter);
  const secureProofSubmitted = Boolean(secure?.proof_pic_url && String(secure.proof_pic_url).trim().length > 0) ||
    ['approved', 'valid'].includes(String(secure?.approval || '').toLowerCase());
  const handoverConfirmed = mutualAccepted || secureProofSubmitted;

  const isAllGreen = applicationApproved && cnicVerified && paymentApproved && handoverConfirmed;

  const pendingReasons = [];
  if (!applicationApproved) pendingReasons.push('Adoption application review');
  if (!cnicVerified) pendingReasons.push('Adopter identity (CNIC) verification');
  if (!paymentApproved) pendingReasons.push('Payment confirmation');
  if (!handoverConfirmed) pendingReasons.push('Mutual acceptance or Secure Meetup handover proof');

  return {
    meetup: m,
    isFreePet,
    applicationApproved,
    cnicVerified,
    paymentApproved,
    handoverConfirmed,
    isAllGreen,
    pendingReasons,
    alreadyCompleted: m.status === 'completed' && String(m.pet_status).toLowerCase() === 'adopted',
  };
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

  if (evalResult.isAllGreen) {
    const conn = connection || db;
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

module.exports = {
  evaluateMeetupStatus,
  checkAndAutoCompleteAdoption,
};
