const db = require('../../config/database').promise();
const logger = require('../../config/logger');
const { sendFcmPush } = require('./fcm.helper');

/**
 * Sends a single in-app notification and dispatches safe FCM push.
 * NEVER throws or crashes callers.
 *
 * @param {Object} options
 * @param {number|string} options.userId - Recipient user_id
 * @param {string} [options.targetRole=null] - Target active role ('adopter', 'donor', 'ngo', 'admin')
 * @param {string} options.title - Notification title
 * @param {string} options.message - Notification message body
 * @param {string} [options.type='general'] - Category ('chat', 'adoption', 'payment', 'meetup', 'stray', 'match', 'kyc', 'welfare')
 * @param {number|string|null} [options.referenceId=null] - Linked entity ID
 * @param {Object|string|null} [options.data=null] - Optional notification metadata map
 * @returns {Promise<{success: boolean, notificationId?: number, error?: string}>}
 */
async function sendNotification({ userId, targetRole = null, title, message, type = 'general', referenceId = null, data = null }) {
  if (!userId || isNaN(Number(userId))) {
    logger.warn('[Notification] Invalid userId provided to sendNotification:', userId);
    return { success: false, reason: 'Invalid userId' };
  }

  const cleanUserId = Number(userId);
  const cleanTargetRole = targetRole ? String(targetRole).trim().toLowerCase().slice(0, 20) : null;
  const cleanTitle = String(title || 'Notification').trim().slice(0, 150);
  const cleanMessage = String(message || '').trim();
  const cleanType = String(type || 'general').trim().slice(0, 50);
  const cleanRefId = (referenceId != null && !isNaN(Number(referenceId))) ? Number(referenceId) : null;
  const serializedData = (data != null && typeof data === 'object') ? JSON.stringify(data) : (typeof data === 'string' ? data : null);

  try {
    let hasDataColumn = false;
    try {
      const [cols] = await db.query("SHOW COLUMNS FROM notifications LIKE 'data'");
      hasDataColumn = cols.length > 0;
    } catch (_) {}

    let result;
    if (hasDataColumn) {
      [result] = await db.query(
        'INSERT INTO notifications (user_id, target_role, title, message, type, reference_id, data, is_read) VALUES (?, ?, ?, ?, ?, ?, ?, 0)',
        [cleanUserId, cleanTargetRole, cleanTitle, cleanMessage, cleanType, cleanRefId, serializedData]
      );
    } else {
      [result] = await db.query(
        'INSERT INTO notifications (user_id, target_role, title, message, type, reference_id, is_read) VALUES (?, ?, ?, ?, ?, ?, 0)',
        [cleanUserId, cleanTargetRole, cleanTitle, cleanMessage, cleanType, cleanRefId]
      );
    }

    // Attempt push notification safely without waiting if preferred, or await safely
    try {
      const [uRows] = await db.query('SELECT device_id FROM users WHERE user_id = ?', [cleanUserId]);
      const pushToken = uRows[0]?.device_id;
      if (pushToken) {
        const fcmData = {
          type: cleanType,
          reference_id: String(cleanRefId || ''),
          target_role: cleanTargetRole || ''
        };
        if (data && typeof data === 'object') {
          for (const [k, v] of Object.entries(data)) {
            if (v != null) fcmData[k] = String(v);
          }
        }
        sendFcmPush({
          token: pushToken,
          title: cleanTitle,
          body: cleanMessage,
          data: fcmData
        }).catch((pushErr) => {
          logger.warn(`[Notification] FCM push send failed safely for user ${cleanUserId}:`, pushErr.message);
        });
      }
    } catch (pushErr) {
      logger.warn(`[Notification] Device token lookup failed safely for user ${cleanUserId}:`, pushErr.message);
    }

    logger.info(`[Notification] Inserted notification #${result.insertId} for user #${cleanUserId} [${cleanType}] [role: ${cleanTargetRole || 'any'}]`);
    return { success: true, notificationId: result.insertId };
  } catch (err) {
    logger.error(`[Notification] Failed to insert notification for user #${cleanUserId}:`, err.message);
    return { success: false, error: err.message };
  }
}

/**
 * Sends a notification to all users with role = 'admin'.
 * NEVER throws or crashes callers.
 */
async function notifyAdmins({ title, message, type = 'general', referenceId = null, data = null }) {
  try {
    const [admins] = await db.query(
      "SELECT user_id, device_id FROM users WHERE LOWER(role) = 'admin'"
    );

    if (!admins || admins.length === 0) {
      logger.info('[Notification] No admins found to notify');
      return { success: true, count: 0 };
    }

    const cleanTitle = String(title || 'Admin Alert').trim().slice(0, 150);
    const cleanMessage = String(message || '').trim();
    const cleanType = String(type || 'general').trim().slice(0, 50);
    const cleanRefId = (referenceId != null && !isNaN(Number(referenceId))) ? Number(referenceId) : null;
    const serializedData = (data != null && typeof data === 'object') ? JSON.stringify(data) : (typeof data === 'string' ? data : null);

    let hasDataColumn = false;
    try {
      const [cols] = await db.query("SHOW COLUMNS FROM notifications LIKE 'data'");
      hasDataColumn = cols.length > 0;
    } catch (_) {}

    if (hasDataColumn) {
      const values = admins.map((admin) => [
        admin.user_id,
        'admin',
        cleanTitle,
        cleanMessage,
        cleanType,
        cleanRefId,
        serializedData,
        0
      ]);
      await db.query(
        'INSERT INTO notifications (user_id, target_role, title, message, type, reference_id, data, is_read) VALUES ?',
        [values]
      );
    } else {
      const values = admins.map((admin) => [
        admin.user_id,
        'admin',
        cleanTitle,
        cleanMessage,
        cleanType,
        cleanRefId,
        0
      ]);
      await db.query(
        'INSERT INTO notifications (user_id, target_role, title, message, type, reference_id, is_read) VALUES ?',
        [values]
      );
    }

    // Dispatch FCM for each admin with a token
    for (const admin of admins) {
      if (admin.device_id) {
        const fcmData = { type: cleanType, reference_id: String(cleanRefId || ''), target_role: 'admin' };
        if (data && typeof data === 'object') {
          for (const [k, v] of Object.entries(data)) {
            if (v != null) fcmData[k] = String(v);
          }
        }
        sendFcmPush({
          token: admin.device_id,
          title: cleanTitle,
          body: cleanMessage,
          data: fcmData
        }).catch(() => {});
      }
    }

    logger.info(`[Notification] Dispatched notification to ${admins.length} admin(s) [${cleanType}]`);
    return { success: true, count: admins.length };
  } catch (err) {
    logger.error('[Notification] Error in notifyAdmins:', err.message);
    return { success: false, error: err.message };
  }
}

/**
 * Sends a notification to all approved/verified NGO accounts.
 * Falls back to all registered NGOs if none are explicitly verified in dev/test.
 * Excludes optional excludeUserId.
 * NEVER throws or crashes callers.
 */
async function notifyVerifiedNgos({ title, message, type = 'general', referenceId = null, excludeUserId = null }) {
  try {
    let query = `
      SELECT user_id, device_id 
      FROM users 
      WHERE LOWER(role) = 'ngo' 
        AND (LOWER(verification_status) IN ('verified', 'approved') OR verification_status IS NULL)
    `;
    const params = [];
    if (excludeUserId) {
      query += ' AND user_id != ?';
      params.push(excludeUserId);
    }

    let [ngos] = await db.query(query, params);

    // Fallback: If no NGOs matched the verified filter, check any registered NGO
    if (!ngos || ngos.length === 0) {
      let fallbackQuery = "SELECT user_id, device_id FROM users WHERE LOWER(role) = 'ngo'";
      const fallbackParams = [];
      if (excludeUserId) {
        fallbackQuery += ' AND user_id != ?';
        fallbackParams.push(excludeUserId);
      }
      const [allNgos] = await db.query(fallbackQuery, fallbackParams);
      ngos = allNgos;
    }

    if (!ngos || ngos.length === 0) {
      logger.info('[Notification] No NGOs found to notify');
      return { success: true, count: 0 };
    }

    const cleanTitle = String(title || 'NGO Alert').trim().slice(0, 150);
    const cleanMessage = String(message || '').trim();
    const cleanType = String(type || 'general').trim().slice(0, 50);
    const cleanRefId = (referenceId != null && !isNaN(Number(referenceId))) ? Number(referenceId) : null;

    const values = ngos.map((ngo) => [
      ngo.user_id,
      'ngo',
      cleanTitle,
      cleanMessage,
      cleanType,
      cleanRefId,
      0
    ]);

    await db.query(
      'INSERT INTO notifications (user_id, target_role, title, message, type, reference_id, is_read) VALUES ?',
      [values]
    );

    // Dispatch FCM for each NGO with a token
    for (const ngo of ngos) {
      if (ngo.device_id) {
        sendFcmPush({
          token: ngo.device_id,
          title: cleanTitle,
          body: cleanMessage,
          data: { type: cleanType, reference_id: String(cleanRefId || ''), target_role: 'ngo' }
        }).catch(() => {});
      }
    }

    logger.info(`[Notification] Dispatched notification to ${ngos.length} NGO(s) [${cleanType}]`);
    return { success: true, count: ngos.length };
  } catch (err) {
    logger.error('[Notification] Error in notifyVerifiedNgos:', err.message);
    return { success: false, error: err.message };
  }
}

/**
 * Dispatches stray alert notifications to all registered NGOs/Shelters.
 * Retains backward compatibility for existing stray workflows & tests.
 */
async function notifyNgosForStray({
  reportId,
  species,
  detectedBreed,
  locationLabel,
  severity,
  excludeUserId
}) {
  try {
    let query = "SELECT user_id, device_id FROM users WHERE LOWER(role) = 'ngo'";
    const params = [];
    if (excludeUserId) {
      query += " AND user_id != ?";
      params.push(excludeUserId);
    }

    const [ngos] = await db.query(query, params);
    if (!ngos || ngos.length === 0) {
      logger.info('No NGOs found to notify for stray report #' + reportId);
      return;
    }

    const isCritical = String(severity || '').trim().toLowerCase() === 'critical';
    const title = isCritical
      ? '🚨 New Critical Stray Alert'
      : '🐾 New Stray Reported Nearby';

    const breedPart = (detectedBreed && detectedBreed.trim().length > 0)
      ? ` (${detectedBreed.trim()})`
      : '';
    const locPart = (locationLabel && locationLabel.trim().length > 0)
      ? locationLabel.trim()
      : 'Nearby Area';
    const cleanSeverity = severity || (isCritical ? 'Critical' : 'Injured');

    const message = `${species}${breedPart} reported at ${locPart} — Severity: ${cleanSeverity}.`;

    const values = ngos.map((ngo) => [
      ngo.user_id,
      'ngo',
      title,
      message,
      'stray_alert',
      reportId || null,
      0 // is_read = false
    ]);

    await db.query(
      'INSERT INTO notifications (user_id, target_role, title, message, type, reference_id, is_read) VALUES ?',
      [values]
    );

    for (const ngo of ngos) {
      if (ngo.device_id) {
        sendFcmPush({
          token: ngo.device_id,
          title,
          body: message,
          data: { type: 'stray_alert', reference_id: String(reportId || ''), target_role: 'ngo' }
        }).catch(() => {});
      }
    }

    logger.info(`Successfully dispatched ${values.length} stray alert notification(s) for report #${reportId}`);
  } catch (err) {
    logger.error('Error dispatching NGO stray alert notifications:', err);
  }
}

/**
 * Evaluates lifestyle match score for a newly listed pet against all Adopters
 * with saved lifestyle preferences. Sends notification to every adopter scoring >= 80%.
 * NEVER throws or crashes callers.
 */
async function notifyMatchingAdoptersForPet({ petId }) {
  try {
    if (!petId) return;

    const [petRows] = await db.query('SELECT * FROM pets WHERE pet_id = ?', [petId]);
    if (!petRows.length) return;
    const pet = petRows[0];

    const donorId = pet.donor_id || pet.user_id;

    // Fetch all adopter preferences
    const [preferences] = await db.query(`
      SELECT ap.* 
      FROM adopter_preferences ap
      JOIN users u ON u.user_id = ap.user_id
      WHERE ap.user_id != ?
    `, [donorId || 0]);

    if (!preferences || preferences.length === 0) return;

    let matchingHelper;
    try {
      matchingHelper = require('../recommendation/matching');
    } catch (_) {
      return;
    }

    let matchCount = 0;
    for (const pref of preferences) {
      try {
        const result = matchingHelper.match(pref, pet, []);
        const score = result?.score ?? result?.match_score ?? 0;

        if (score >= 80) {
          const petName = pet.name || 'A pet';
          const breedOrCategory = pet.breed || pet.category || 'Pet';
          await sendNotification({
            userId: pref.user_id,
            targetRole: 'adopter',
            title: `New ${score}% Pet Match!`,
            message: `${petName} (${breedOrCategory}) matches your lifestyle preferences with an ${score}% compatibility score!`,
            type: 'match',
            referenceId: pet.pet_id
          });
          matchCount++;
        }
      } catch (matchErr) {
        logger.warn(`[Match Notification] Error checking match for adopter #${pref.user_id}:`, matchErr.message);
      }
    }

    logger.info(`[Notification] Dispatched ${matchCount} >=80% match notification(s) for pet #${petId}`);
  } catch (err) {
    logger.error('[Notification] Error in notifyMatchingAdoptersForPet:', err.message);
  }
}

module.exports = {
  sendNotification,
  notifyAdmins,
  notifyVerifiedNgos,
  notifyNgosForStray,
  notifyMatchingAdoptersForPet,
};
