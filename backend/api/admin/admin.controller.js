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
        COALESCE(missed_claims_count, 0) AS missed_claims_count,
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

      if (targetStatus === 'Verified') {
        try {
          await db.query(
            `UPDATE adoption_applications SET status = 'pending'
             WHERE adopter_id = ? AND (
               LOWER(status) = 'pending_verification'
               OR LOWER(status) = 'pending_identity_verification'
               OR LOWER(status) = 'pending identity verification'
             )`,
            [ngoId]
          );
          await db.query(
            `UPDATE applications SET verification_status = 'pending'
             WHERE user_id = ? AND (
               LOWER(verification_status) = 'pending_verification'
               OR LOWER(verification_status) = 'pending_identity_verification'
               OR LOWER(verification_status) = 'pending identity verification'
             )`,
            [ngoId]
          );
        } catch (_) {}
      }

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
  },

  updateUserTrustStatus: async (req, res) => {
    try {
      if (!isAdmin(req)) {
        return failure(res, 403, 'Only administrators can update user trust status');
      }

      const targetUserId = req.params.id;
      const trustStatusRaw = String(req.body?.trust_status || '').trim().toLowerCase();
      if (!['trusted', 'less_trusted'].includes(trustStatusRaw)) {
        return failure(res, 400, "trust_status must be either 'less_trusted' or 'trusted'");
      }

      const [existing] = await db.query(
        'SELECT user_id, name, email, role FROM users WHERE user_id = ? LIMIT 1',
        [targetUserId]
      );
      if (!existing.length) {
        return failure(res, 404, 'User not found');
      }

      const isRestricted = trustStatusRaw === 'less_trusted' ? 1 : 0;
      const reasonInput = req.body?.reason != null ? String(req.body.reason).trim() : '';
      const reason = isRestricted
        ? (reasonInput || 'Post-adoption check-in overdue by 7+ days').slice(0, 255)
        : (reasonInput ? reasonInput.slice(0, 255) : null);

      await db.query(
        'UPDATE users SET trust_status = ?, is_adoption_restricted = ?, trust_flag_reason = ? WHERE user_id = ?',
        [trustStatusRaw, isRestricted, reason, targetUserId]
      );

      // Non-blocking notification to the user
      try {
        const { sendNotification } = require('../notification/notification.service');
        sendNotification({
          userId: targetUserId,
          targetRole: String(existing[0].role || 'adopter').toLowerCase(),
          title: isRestricted ? 'Adoption Requests Restricted' : 'Trusted Status Restored',
          message: isRestricted
            ? 'Your account has been marked Less Trusted due to a post-adoption check-in overdue by 7+ days. Please submit your overdue check-in.'
            : 'Your account trust status has been restored. You may now submit adoption requests again.',
          type: 'welfare',
          referenceId: targetUserId,
        }).catch(() => {});
      } catch (_) {}

      const [updated] = await db.query(
        `SELECT user_id, name, email, role, trust_status, is_adoption_restricted, trust_flag_reason
         FROM users WHERE user_id = ? LIMIT 1`,
        [targetUserId]
      );

      return success(res, updated[0]);
    } catch (error) {
      console.error('Error in updateUserTrustStatus:', error);
      return failure(res, 500, 'Failed to update user trust status: ' + error.message);
    }
  }
};
