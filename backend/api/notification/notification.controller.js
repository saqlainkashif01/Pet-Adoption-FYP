const db = require('../../config/database').promise();
const { failure } = require('../common/response');

function buildRoleCondition(activeRole) {
  const role = String(activeRole || '').trim().toLowerCase();
  if (!role) {
    return { sql: '', params: [] };
  }

  if (role === 'adopter') {
    return {
      sql: `AND (
        target_role = 'adopter' 
        OR (target_role IS NULL AND (
          type IN ('match', 'adoption_status')
          OR (type = 'adoption' AND title NOT LIKE '%New Adoption%')
          OR (type = 'payment' AND title NOT LIKE '%Receipt%')
          OR (type = 'kyc' AND title NOT LIKE '%NGO%')
          OR (type = 'stray' AND title NOT LIKE '%Rescue%')
          OR type IN ('chat', 'meetup', 'general')
        ))
      )`,
      params: []
    };
  }

  if (role === 'donor') {
    return {
      sql: `AND (
        target_role = 'donor'
        OR (target_role IS NULL AND (
          type IN ('welfare')
          OR (type = 'adoption' AND (title LIKE '%New Adoption%' OR title LIKE '%Verified Adoption%'))
          OR (type = 'payment' AND title LIKE '%Receipt%')
          OR type IN ('chat', 'meetup')
        ))
      )`,
      params: []
    };
  }

  if (role === 'ngo') {
    return {
      sql: `AND (
        target_role = 'ngo'
        OR (target_role IS NULL AND (
          type IN ('stray', 'stray_alert')
          OR (type = 'kyc' AND title LIKE '%NGO%')
        ))
      )`,
      params: []
    };
  }

  if (role === 'admin') {
    return {
      sql: `AND (
        target_role = 'admin'
        OR (target_role IS NULL AND (
          type IN ('admin')
          OR title LIKE '%Alert%'
          OR title LIKE '%Admin%'
        ))
      )`,
      params: []
    };
  }

  return {
    sql: 'AND (target_role = ? OR target_role IS NULL)',
    params: [role]
  };
}

module.exports = {
  // GET /api/notifications
  getNotifications: async (req, res) => {
    try {
      const userId = req.user.id;
      const activeRole = String(req.query.role || req.user?.role || '').trim().toLowerCase();
      const roleCond = buildRoleCondition(activeRole);

      const [notifications] = await db.query(
        `SELECT id, user_id, target_role, title, message, type, reference_id, is_read, created_at
         FROM notifications
         WHERE user_id = ? ${roleCond.sql}
         ORDER BY created_at DESC, id DESC
         LIMIT 30`,
        [userId, ...roleCond.params]
      );

      const [countRows] = await db.query(
        `SELECT COUNT(*) AS unread_count 
         FROM notifications 
         WHERE user_id = ? AND is_read = FALSE ${roleCond.sql}`,
        [userId, ...roleCond.params]
      );
      const unreadCount = Number(countRows[0]?.unread_count || 0);

      // Normalize is_read as boolean
      const normalized = notifications.map((n) => ({
        ...n,
        is_read: Boolean(n.is_read)
      }));

      return res.status(200).json({
        success: true,
        unread_count: unreadCount,
        notifications: normalized,
        data: {
          unread_count: unreadCount,
          notifications: normalized
        }
      });
    } catch (err) {
      console.error('Error fetching notifications:', err);
      return failure(res, 500, 'Failed to fetch notifications: ' + err.message);
    }
  },

  // PATCH /api/notifications/read-all
  markAllRead: async (req, res) => {
    try {
      const userId = req.user.id;
      const activeRole = String(req.query.role || req.body?.role || req.user?.role || '').trim().toLowerCase();
      const roleCond = buildRoleCondition(activeRole);

      await db.query(
        `UPDATE notifications 
         SET is_read = TRUE 
         WHERE user_id = ? AND is_read = FALSE ${roleCond.sql}`,
        [userId, ...roleCond.params]
      );

      return res.status(200).json({
        success: true,
        message: 'All notifications marked as read'
      });
    } catch (err) {
      console.error('Error marking all notifications as read:', err);
      return failure(res, 500, 'Failed to mark notifications as read: ' + err.message);
    }
  },

  // PATCH /api/notifications/:id/read
  markSingleRead: async (req, res) => {
    try {
      const userId = req.user.id;
      const notificationId = Number(req.params.id);

      if (isNaN(notificationId)) {
        return failure(res, 400, 'Invalid notification id');
      }

      await db.query(
        'UPDATE notifications SET is_read = TRUE WHERE id = ? AND user_id = ?',
        [notificationId, userId]
      );

      return res.status(200).json({
        success: true,
        message: 'Notification marked as read'
      });
    } catch (err) {
      console.error('Error marking notification as read:', err);
      return failure(res, 500, 'Failed to mark notification as read: ' + err.message);
    }
  }
};
