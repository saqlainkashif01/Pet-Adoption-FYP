const db = require('../../config/database').promise();
const { success, failure, isAdmin, normalizeMedia } = require('../common/response');

module.exports = {
  getNgos: async (req, res) => {
    try {
      if (!isAdmin(req)) {
        return failure(res, 403, 'Only administrators can view NGO registration approvals');
      }

      const statusFilter = req.query.status;
      let sql = `SELECT user_id, name, email, phone_number, role,
        COALESCE(org_name, organization_name) AS org_name,
        organization_name, registration_number, verification_doc_url,
        COALESCE(verification_status, 'Pending') AS verification_status,
        created_at
        FROM users WHERE LOWER(role) = 'ngo'`;
      const params = [];

      if (statusFilter) {
        sql += ' AND LOWER(verification_status) = LOWER(?)';
        params.push(statusFilter);
      }

      sql += ' ORDER BY created_at DESC';

      const [rows] = await db.query(sql, params);
      return success(res, normalizeMedia(req, rows));
    } catch (error) {
      console.error('Error in getNgos:', error);
      return failure(res, 500, 'Failed to fetch NGO registrations: ' + error.message);
    }
  },

  verifyNgo: async (req, res) => {
    try {
      if (!isAdmin(req)) {
        return failure(res, 403, 'Only administrators can verify or reject NGO registrations');
      }

      const ngoId = req.params.id;
      const rawStatus = (req.body.status || req.body.verification_status || '').trim();
      const sLower = rawStatus.toLowerCase();

      let targetStatus = null;
      if (sLower === 'verified' || sLower === 'approved') {
        targetStatus = 'Verified';
      } else if (sLower === 'rejected') {
        targetStatus = 'Rejected';
      } else if (sLower === 'pending') {
        targetStatus = 'Pending';
      }

      if (!targetStatus || !['Verified', 'Rejected'].includes(targetStatus)) {
        return failure(res, 400, "Status must be 'Verified' or 'Rejected'");
      }

      const [users] = await db.query('SELECT * FROM users WHERE user_id = ? AND LOWER(role) = "ngo"', [ngoId]);
      if (!users.length) {
        return failure(res, 404, 'NGO account not found');
      }

      const isRescuer = targetStatus === 'Verified' ? 1 : 0;
      await db.query(
        'UPDATE users SET verification_status = ?, is_rescuer = ? WHERE user_id = ?',
        [targetStatus, isRescuer, ngoId]
      );

      // Notify the NGO of Admin verification status
      try {
        const { sendNotification } = require('../notification/notification.service');
        const isApproved = targetStatus === 'Verified';
        sendNotification({
          userId: ngoId,
          targetRole: 'ngo',
          title: isApproved ? 'NGO Registration Approved' : 'NGO Registration Rejected',
          message: isApproved
            ? 'Your Animal Shelter / NGO registration has been verified and approved!'
            : 'Your Animal Shelter / NGO registration request was not approved.',
          type: 'kyc',
          referenceId: ngoId
        }).catch(() => {});
      } catch (_) {}

      const [updated] = await db.query(
        `SELECT user_id, name, email, phone_number, role,
          COALESCE(org_name, organization_name) AS org_name,
          organization_name, registration_number, verification_doc_url,
          verification_status, created_at
         FROM users WHERE user_id = ?`,
        [ngoId]
      );

      return success(res, normalizeMedia(req, updated[0]));
    } catch (error) {
      console.error('Error in verifyNgo:', error);
      return failure(res, 500, 'Failed to update NGO verification status: ' + error.message);
    }
  }
};
