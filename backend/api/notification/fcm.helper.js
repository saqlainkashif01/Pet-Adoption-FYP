const logger = require('../../config/logger');

/**
 * Dispatches an FCM push notification safely.
 * Never throws, never crashes, and never blocks primary API responses.
 *
 * @param {Object} options
 * @param {string} options.token - Target user's device_id / FCM token
 * @param {string} options.title - Notification title
 * @param {string} options.body - Notification body
 * @param {Object} [options.data] - Additional key-value payload
 * @returns {Promise<{success: boolean, simulated?: boolean, error?: string}>}
 */
async function sendFcmPush({ token, title, body, data = {} }) {
  if (!token || typeof token !== 'string' || !token.trim()) {
    return { success: false, reason: 'No push token provided' };
  }

  try {
    const serverKey = process.env.FCM_SERVER_KEY || process.env.FIREBASE_SERVER_KEY;
    const cleanToken = token.trim();

    if (!serverKey) {
      // Clean mock logging for local development / testing without server key
      logger.info(`[FCM Mock Push] Token: ${cleanToken.slice(0, 16)}... | Title: "${title}" | Body: "${body}"`);
      return { success: true, simulated: true };
    }

    const payload = {
      to: cleanToken,
      notification: {
        title: title || 'Pet Adoption Notification',
        body: body || '',
        sound: 'default'
      },
      data: {
        ...data,
        click_action: 'FLUTTER_NOTIFICATION_CLICK'
      }
    };

    const response = await fetch('https://fcm.googleapis.com/fcm/send', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `key=${serverKey}`
      },
      body: JSON.stringify(payload),
      signal: AbortSignal.timeout(6000)
    });

    const resJson = await response.json().catch(() => ({}));
    if (!response.ok) {
      logger.warn(`[FCM Push] Returned status ${response.status}: ${JSON.stringify(resJson)}`);
      return { success: false, status: response.status, resJson };
    }

    logger.info(`[FCM Push] Successfully dispatched to ${cleanToken.slice(0, 16)}...`);
    return { success: true, resJson };
  } catch (err) {
    logger.warn(`[FCM Push] Safe error: ${err.message}`);
    return { success: false, error: err.message };
  }
}

module.exports = { sendFcmPush };
