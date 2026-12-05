const fs = require('fs');
const path = require('path');
const db = require('../../config/database').promise();
const { success, failure, isAdmin, normalizeMedia } = require('../common/response');
const inference = require('../recognition/inference');

// Haversine formula to compute distance in km
function haversineDistanceKm(lat1, lon1, lat2, lon2) {
  const toRad = (x) => (x * Math.PI) / 180;
  const R = 6371; // Earth radius in km
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Number((R * c).toFixed(2));
}

// Helper to get user email and name
async function getUserInfo(userId) {
  const [users] = await db.query(
    'SELECT user_id, name, email, role, is_rescuer, organization_name, org_name, verification_status FROM users WHERE user_id=? LIMIT 1',
    [userId]
  );
  return users[0] || null;
}

// Helper to notify the user who originally reported the stray
async function notifyReportingUser(reportId, title, message) {
  try {
    const [rows] = await db.query('SELECT reporter_email, species FROM stray_reports WHERE id = ?', [reportId]);
    if (!rows.length || !rows[0].reporter_email) return;
    const [uRows] = await db.query('SELECT user_id FROM users WHERE LOWER(email) = LOWER(?)', [rows[0].reporter_email]);
    if (uRows.length) {
      const { sendNotification } = require('../notification/notification.service');
      await sendNotification({
        userId: uRows[0].user_id,
        targetRole: 'adopter',
        title,
        message,
        type: 'stray',
        referenceId: reportId
      });
    }
  } catch (err) {
    console.warn('[Stray] Safe error notifying reporter:', err.message);
  }
}

// Helper to check verified rescuer/shelter status
async function isVerifiedRescuer(req) {
  if (isAdmin(req)) return true;
  const user = await getUserInfo(req.user.id);
  if (!user) return false;

  const [verifications] = await db.query(
    'SELECT verification_status FROM user_verifications WHERE user_id=? LIMIT 1',
    [req.user.id]
  );
  const vStatus = (verifications[0]?.verification_status || '').trim().toLowerCase();
  const isVerified = ['approved', 'verified', 'valid', 'done'].includes(vStatus);

  const isRescuerRole =
    Boolean(user.is_rescuer) ||
    Boolean(user.organization_name && user.organization_name.trim().length > 0) ||
    user.role === 'Admin';

  return isVerified && isRescuerRole;
}

// Auto-expire claimed reports older than 24h with no rescue photo uploaded
async function expireStaleClaims() {
  try {
    const [staleRows] = await db.query(
      `SELECT id, COALESCE(claimed_by_ngo_id, claimed_by) AS ngo_id
       FROM stray_reports
       WHERE LOWER(status) = 'claimed'
         AND (rescue_photo_url IS NULL OR rescue_photo_url = '')
         AND (rescue_proof_url IS NULL OR rescue_proof_url = '')
         AND claimed_at IS NOT NULL
         AND TIMESTAMPDIFF(HOUR, claimed_at, NOW()) >= 24`
    );

    if (!staleRows.length) return;

    for (const row of staleRows) {
      if (row.ngo_id) {
        await db.query(
          'UPDATE users SET missed_claims_count = COALESCE(missed_claims_count, 0) + 1 WHERE user_id = ?',
          [row.ngo_id]
        );
      }
      await db.query(
        "UPDATE stray_reports SET status = 'Reported', claimed_by = NULL, claimed_by_ngo_id = NULL, claimed_by_email = NULL, claimed_by_name = NULL, claimed_at = NULL WHERE id = ? AND LOWER(status) = 'claimed'",
        [row.id]
      );
    }
  } catch (err) {
    console.warn('[Stray] Safe error expiring stale claims:', err.message);
  }
}

module.exports = {
  // 1. Report a Stray (POST /api/strays)
  createReport: async (req, res) => {
    try {
      const user = await getUserInfo(req.user.id);
      if (!user) return failure(res, 401, 'User account not found');
      const reporter_email = user.email || req.user.email || '';

      let photo_url = req.body.photo_url || '';
      let imageBuffer = null;

      if (req.file) {
        photo_url = `/uploads/${req.file.filename}`;
        if (req.file.buffer) {
          imageBuffer = req.file.buffer;
        } else if (req.file.path && fs.existsSync(req.file.path)) {
          imageBuffer = fs.readFileSync(req.file.path);
        }
      } else if (photo_url && photo_url.startsWith('/uploads/')) {
        const filePath = path.join(__dirname, '../../uploads', path.basename(photo_url));
        if (fs.existsSync(filePath)) {
          imageBuffer = fs.readFileSync(filePath);
        }
      }

      let species = (req.body.species || '').trim();
      let detected_breed = (req.body.detected_breed || '').trim() || null;

      // Validate animal photo with AI classifier if image buffer is available
      if (imageBuffer) {
        try {
          const aiResult = await inference.recognize(imageBuffer);
          const isAnimal =
            Boolean(aiResult.species) ||
            (Array.isArray(aiResult.candidates) && aiResult.candidates.length > 0);

          if (!isAnimal) {
            return failure(res, 400, 'Image is not recognized as a valid animal. Please upload a clear photo of the stray animal.');
          }

          if (!species && aiResult.species) {
            species = aiResult.species.charAt(0).toUpperCase() + aiResult.species.slice(1);
          }
          if (!detected_breed && aiResult.candidates && aiResult.candidates.length > 0) {
            detected_breed = aiResult.candidates[0].label;
          }
        } catch (err) {
          console.warn('AI recognition check warning in createReport:', err.message);
          // If recognition model throws, allow proceeding if species was explicitly provided
        }
      }

      if (!species) {
        return failure(res, 400, 'Species is required (e.g., Dog, Cat, Bird)');
      }

      const rawSeverity = req.body.condition_severity;
      const validSeverities = ['Critical', 'Injured', 'Needs Shelter'];
      const condition_severity = validSeverities.includes(rawSeverity) ? rawSeverity : 'Injured';

      const latitude = Number(req.body.latitude);
      const longitude = Number(req.body.longitude);
      if (isNaN(latitude) || isNaN(longitude)) {
        return failure(res, 400, 'Valid latitude and longitude coordinates are required');
      }

      const description = req.body.description || '';
      const location_label = req.body.location_label || '';

      // Haversine Spatial Deduplication:
      // Find active reports (Reported or Claimed) of the same species
      const [activeReports] = await db.query(
        "SELECT * FROM stray_reports WHERE LOWER(species)=LOWER(?) AND status IN ('Reported', 'Claimed')",
        [species]
      );

      let matchedReport = null;
      for (const report of activeReports) {
        const distance = haversineDistanceKm(latitude, longitude, report.latitude, report.longitude);
        if (distance <= 0.25) { // 250 meters
          matchedReport = report;
          break;
        }
      }

      if (matchedReport) {
        // Increment report_count and escalate severity if incoming is Critical
        let newSeverity = matchedReport.condition_severity;
        const wasCritical = String(matchedReport.condition_severity || '').toLowerCase() === 'critical';
        const isIncomingCritical = String(condition_severity || '').toLowerCase() === 'critical';
        if (isIncomingCritical) {
          newSeverity = 'Critical';
        }

        await db.query(
          'UPDATE stray_reports SET report_count = report_count + 1, condition_severity = ? WHERE id = ?',
          [newSeverity, matchedReport.id]
        );

        const [updatedRows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [matchedReport.id]);
        const updatedReport = normalizeMedia(req, updatedRows[0]);

        // Auto-notify all NGOs/Shelters if cluster escalates to Critical
        if (!wasCritical && isIncomingCritical) {
          const { notifyNgosForStray, notifyAdmins } = require('../notification/notification.service');
          notifyNgosForStray({
            reportId: matchedReport.id,
            species: matchedReport.species || species,
            detectedBreed: matchedReport.detected_breed || detected_breed,
            locationLabel: matchedReport.location_label || location_label,
            severity: 'Critical',
            excludeUserId: req.user.id
          }).catch(err => console.error('NGO notification on escalation error:', err));

          notifyAdmins({
            title: '🚨 Critical Stray Alert Escalation',
            message: `${matchedReport.species || species} at ${matchedReport.location_label || location_label || 'Nearby Area'} escalated to Critical severity!`,
            type: 'stray',
            referenceId: matchedReport.id
          }).catch(() => {});
        }

        return res.status(200).json({
          success: true,
          merged: true,
          report: updatedReport,
          message: 'Merged with existing nearby alert — sighting count updated!'
        });
      }

      // Otherwise insert new report
      const [insertResult] = await db.query(
        `INSERT INTO stray_reports
          (reporter_id, reporter_email, species, detected_breed, condition_severity, description, photo_url, latitude, longitude, location_label, report_count, status)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, 'Reported')`,
        [
          req.user.id,
          reporter_email,
          species,
          detected_breed,
          condition_severity,
          description,
          photo_url,
          latitude,
          longitude,
          location_label
        ]
      );

      const [newRows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [insertResult.insertId]);
      const newReport = normalizeMedia(req, newRows[0]);

      // Auto-notify all NGOs/Shelters on new stray report
      const { notifyNgosForStray, notifyAdmins, notifyVerifiedNgos } = require('../notification/notification.service');
      notifyNgosForStray({
        reportId: insertResult.insertId,
        species: species,
        detectedBreed: detected_breed,
        locationLabel: location_label,
        severity: condition_severity,
        excludeUserId: req.user.id
      }).catch(err => console.error('NGO notification on stray creation error:', err));

      const straySummary = `${species}${detected_breed ? ` (${detected_breed})` : ''} reported at ${location_label || 'Nearby Area'} — Severity: ${condition_severity}.`;
      notifyAdmins({
        title: condition_severity === 'Critical' ? '🚨 New Critical Stray Alert' : '🐾 New Stray Rescue Report',
        message: straySummary,
        type: 'stray',
        referenceId: insertResult.insertId
      }).catch(() => {});

      notifyVerifiedNgos({
        title: condition_severity === 'Critical' ? '🚨 New Critical Stray Alert' : '🐾 New Stray Rescue Report',
        message: straySummary,
        type: 'stray',
        referenceId: insertResult.insertId,
        excludeUserId: req.user.id
      }).catch(() => {});

      return res.status(201).json({
        success: true,
        merged: false,
        report: newReport,
        message: 'Stray reported successfully'
      });
    } catch (error) {
      console.error('Error in createReport:', error);
      return failure(res, 500, 'Failed to submit stray report: ' + error.message);
    }
  },

  // 2. Proximity & Triage Radar Feed (GET /api/strays)
  getReports: async (req, res) => {
    try {
      await expireStaleClaims();

      const userLat = Number(req.query.lat) || 31.5204;
      const userLng = Number(req.query.lng) || 74.3587;
      const radiusKm = req.query.radius_km ? Number(req.query.radius_km) : null;
      const includeAll = req.query.include_all === 'true' || req.query.include_all === true;
      const statusFilter = req.query.status;

      const role = String(req.user?.role || '').trim().toLowerCase();
      const isPrivileged = role === 'ngo' || role === 'admin';

      let sql = `
        SELECT
          sr.*,
          u_rep.name AS reporter_name,
          COALESCE(
            NULLIF(sr.claimed_by_name, ''),
            NULLIF(u_claim.org_name, ''),
            NULLIF(u_claim.organization_name, ''),
            u_claim.name
          ) AS claimed_by_ngo_name
        FROM stray_reports sr
        LEFT JOIN users u_rep ON u_rep.user_id = sr.reporter_id
        LEFT JOIN users u_claim ON u_claim.user_id = sr.claimed_by
      `;
      const params = [];

      if (isPrivileged) {
        if (!includeAll) {
          let userEmail = '';
          if (req.user?.id) {
            const user = await getUserInfo(req.user.id);
            userEmail = (user?.email || req.user?.email || '').trim().toLowerCase();
          } else if (req.user?.email) {
            userEmail = req.user.email.trim().toLowerCase();
          }

          // Return active alerts (Reported, Claimed) PLUS any 'Rescued' report claimed by current user
          sql += " WHERE (sr.status IN ('Reported', 'Claimed') OR (sr.status = 'Rescued' AND (sr.claimed_by = ? OR LOWER(sr.claimed_by_email) = ?)))";
          params.push(req.user.id, userEmail);

          if (statusFilter) {
            sql += ' AND sr.status = ?';
            params.push(statusFilter);
          }
        } else if (statusFilter) {
          sql += ' WHERE sr.status = ?';
          params.push(statusFilter);
        }
      } else {
        // Adopters & Donors only see their own reported strays
        sql += ' WHERE sr.reporter_id = ?';
        params.push(req.user.id);

        if (statusFilter) {
          sql += ' AND sr.status = ?';
          params.push(statusFilter);
        }
      }

      const [rows] = await db.query(sql, params);

      // Compute Haversine distance and filter by radius
      const severityRank = {
        Critical: 1,
        Injured: 2,
        'Needs Shelter': 3
      };

      let reports = rows.map((row) => {
        const item = normalizeMedia(req, row);
        item.distance_km = haversineDistanceKm(userLat, userLng, item.latitude, item.longitude);
        return item;
      });

      if (radiusKm && !isNaN(radiusKm)) {
        reports = reports.filter((r) => r.distance_km <= radiusKm);
      }

      // Sort by triage severity (Critical first, then Injured, then Needs Shelter), then nearest distance_km
      reports.sort((a, b) => {
        const rankA = severityRank[a.condition_severity] || 4;
        const rankB = severityRank[b.condition_severity] || 4;
        if (rankA !== rankB) return rankA - rankB;
        return a.distance_km - b.distance_km;
      });

      return success(res, reports);
    } catch (error) {
      console.error('Error in getReports:', error);
      return failure(res, 500, 'Failed to fetch stray reports: ' + error.message);
    }
  },

  // 3. Get Single Report (GET /api/strays/:id)
  getReportById: async (req, res) => {
    try {
      await expireStaleClaims();

      const [rows] = await db.query(
        `SELECT
          sr.*,
          u_rep.name AS reporter_name,
          COALESCE(
            NULLIF(sr.claimed_by_name, ''),
            NULLIF(u_claim.org_name, ''),
            NULLIF(u_claim.organization_name, ''),
            u_claim.name
          ) AS claimed_by_ngo_name
         FROM stray_reports sr
         LEFT JOIN users u_rep ON u_rep.user_id = sr.reporter_id
         LEFT JOIN users u_claim ON u_claim.user_id = sr.claimed_by
         WHERE sr.id = ?`,
        [req.params.id]
      );
      if (!rows.length) return failure(res, 404, 'Stray report not found');

      const rawReport = rows[0];
      const role = String(req.user?.role || '').trim().toLowerCase();
      const isPrivileged = role === 'ngo' || role === 'admin';
      const isOwner = rawReport.reporter_id != null && Number(rawReport.reporter_id) === Number(req.user.id);

      if (!isPrivileged && !isOwner) {
        return failure(res, 403, 'You do not have permission to view this stray report.');
      }

      const userLat = Number(req.query.lat) || 31.5204;
      const userLng = Number(req.query.lng) || 74.3587;

      const report = normalizeMedia(req, rawReport);
      report.distance_km = haversineDistanceKm(userLat, userLng, report.latitude, report.longitude);

      return success(res, report);
    } catch (error) {
      console.error('Error in getReportById:', error);
      return failure(res, 500, 'Failed to fetch stray report');
    }
  },

  // 4. Claim Custody (PATCH /api/strays/:id/claim)
  claimReport: async (req, res) => {
    try {
      const user = await getUserInfo(req.user.id);
      if (!user) return failure(res, 401, 'User account not found');

      const role = String(user.role || '').toLowerCase();
      const vStatus = String(user.verification_status || '').trim();
      const isAdminUser = role === 'admin' || isAdmin(req);
      const isVerifiedNgo = role === 'ngo' && vStatus.toLowerCase() === 'verified';

      // Restrict claim so ONLY users with (role === 'ngo' && verification_status === 'Verified') or role === 'admin' can claim
      if (!isAdminUser && !isVerifiedNgo) {
        return failure(
          res,
          403,
          'Claiming custody requires an approved Animal Shelter / NGO account or Admin privileges. Only verified NGOs or admins can claim a rescue.'
        );
      }

      const claimed_by_email = user.email || req.user.email;
      const claimed_by_name = user.org_name || user.organization_name || user.name || 'Verified Animal Shelter';

      const [rows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      if (!rows.length) return failure(res, 404, 'Stray report not found');

      const report = rows[0];
      if (report.status !== 'Reported') {
        return failure(res, 400, 'This stray report is already ' + report.status.toLowerCase());
      }

      await db.query(
        "UPDATE stray_reports SET status = 'Claimed', claimed_by = ?, claimed_by_ngo_id = ?, claimed_by_email = ?, claimed_by_name = ?, claimed_at = NOW() WHERE id = ?",
        [req.user.id, req.user.id, claimed_by_email, claimed_by_name, req.params.id]
      );

      // Notify the reporting user and notify admins
      notifyReportingUser(
        req.params.id,
        'Stray Report Update: Claimed',
        `Your reported stray #${req.params.id} (${report.species || 'animal'}) was claimed for rescue by ${claimed_by_name}.`
      ).catch(() => {});
      try {
        const { notifyAdmins } = require('../notification/notification.service');
        notifyAdmins({
          title: 'Stray Rescue Claimed',
          message: `Stray #${req.params.id} (${report.species || 'animal'}) was claimed by ${claimed_by_name}.`,
          type: 'stray',
          referenceId: req.params.id
        }).catch(() => {});
      } catch (_) {}

      const [updated] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      return success(res, normalizeMedia(req, updated[0]));
    } catch (error) {
      console.error('Error in claimReport:', error);
      return failure(res, 500, 'Failed to claim stray report: ' + error.message);
    }
  },

  // 4b. Cancel Rescue Claim (POST /api/strays/:id/cancel-claim)
  cancelClaim: async (req, res) => {
    try {
      const user = await getUserInfo(req.user.id);
      if (!user) return failure(res, 401, 'User account not found');

      const role = String(user.role || req.user.role || '').toLowerCase();
      const isAdminUser = role === 'admin' || isAdmin(req);

      // Protected by JWT auth (role === 'ngo' or 'admin' only)
      if (role !== 'ngo' && !isAdminUser) {
        return failure(res, 403, 'Only animal shelters and NGOs can cancel rescue claims.');
      }

      const [rows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      if (!rows.length) return failure(res, 404, 'Stray report not found');

      const report = rows[0];
      const statusLower = String(report.status || '').toLowerCase();

      // Return 400 if already rescued
      if (statusLower === 'rescued' || statusLower === 'listedforadoption') {
        return failure(res, 400, 'Cannot cancel claim: stray report is already rescued.');
      }

      // Verify report is currently in 'claimed' status
      if (statusLower !== 'claimed') {
        return failure(res, 400, `Cannot cancel claim: stray report is currently in '${report.status}' status, not claimed.`);
      }

      // Verify claimed_by === req.user.id (or claimed_by_email matching user email)
      const userEmail = (user.email || req.user.email || '').trim().toLowerCase();
      const claimedEmail = (report.claimed_by_email || '').trim().toLowerCase();
      const isClaimant =
        (report.claimed_by != null && String(report.claimed_by) === String(req.user.id)) ||
        (claimedEmail && claimedEmail === userEmail);

      const canCancel = isAdminUser || (role === 'ngo' && isClaimant) || isClaimant;
      if (!canCancel) {
        return failure(res, 403, 'Forbidden: Only the shelter that claimed this stray or an admin can cancel the claim.');
      }

      // Reset the alert back to its open/unclaimed state
      await db.query(
        "UPDATE stray_reports SET status = 'Reported', claimed_by = NULL, claimed_by_ngo_id = NULL, claimed_by_email = NULL, claimed_by_name = NULL, claimed_at = NULL WHERE id = ?",
        [req.params.id]
      );

      // Safe notification
      notifyReportingUser(
        req.params.id,
        'Stray Report Update: Claim Released',
        `The rescue claim on stray #${req.params.id} (${report.species || 'animal'}) was released. It is now open for other shelters to claim.`
      ).catch(() => {});

      const [updatedRows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      const stray = normalizeMedia(req, updatedRows[0]);

      return res.status(200).json({
        success: true,
        message: 'Rescue claim released.',
        stray,
        data: stray,
        report: stray
      });
    } catch (error) {
      console.error('Error in cancelClaim:', error);
      return failure(res, 500, 'Failed to cancel rescue claim: ' + error.message);
    }
  },

  // 5. Mark as Rescued with AI Proof Photo (PATCH /api/strays/:id/rescue)
  markRescued: async (req, res) => {
    try {
      const [rows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      if (!rows.length) return failure(res, 404, 'Stray report not found');
      const report = rows[0];

      const user = await getUserInfo(req.user.id);
      if (!user) return failure(res, 401, 'User account not found');

      const role = String(user.role || req.user.role || '').trim().toLowerCase();
      const isAdminUser = role === 'admin' || isAdmin(req);
      if (role !== 'ngo' && !isAdminUser) {
        return failure(res, 403, 'Only NGOs and Admins can mark a stray as rescued.');
      }

      const userEmail = (user.email || req.user.email || '').toLowerCase();
      const claimedEmail = (report.claimed_by_email || '').toLowerCase();

      // Verify single-rescuer ownership lock
      const isClaimant =
        (report.claimed_by && String(report.claimed_by) === String(req.user.id)) ||
        (claimedEmail && claimedEmail === userEmail);
      if (!isAdminUser && !isClaimant) {
        return failure(res, 403, 'Only the rescuer who claimed this stray can mark it as rescued.');
      }

      let rescue_proof_url = req.body.rescue_photo_url || req.body.rescue_proof_url || '';
      let imageBuffer = null;

      if (req.file) {
        rescue_proof_url = `/uploads/${req.file.filename}`;
        if (req.file.buffer) {
          imageBuffer = req.file.buffer;
        } else if (req.file.path && fs.existsSync(req.file.path)) {
          imageBuffer = fs.readFileSync(req.file.path);
        }
      } else if (rescue_proof_url && rescue_proof_url.startsWith('/uploads/')) {
        const filePath = path.join(__dirname, '../../uploads', path.basename(rescue_proof_url));
        if (fs.existsSync(filePath)) {
          imageBuffer = fs.readFileSync(filePath);
        }
      }

      if (!rescue_proof_url || !String(rescue_proof_url).trim()) {
        return failure(res, 400, 'Please upload a rescue intake photo before marking this stray as rescued.');
      }

      // Mandatory validation by AI pet classifier
      if (imageBuffer) {
        try {
          const aiResult = await inference.recognize(imageBuffer);
          const isAnimal =
            Boolean(aiResult.species) ||
            (Array.isArray(aiResult.candidates) && aiResult.candidates.length > 0);

          if (!isAnimal) {
            return failure(
              res,
              400,
              'The rescue proof photo must clearly show the rescued animal. The AI classifier could not confirm an animal in this image.'
            );
          }
        } catch (err) {
          console.warn('AI validation warning in markRescued:', err.message);
        }
      }

      await db.query(
        "UPDATE stray_reports SET status = 'Rescued', rescue_proof_url = ?, rescue_photo_url = ? WHERE id = ?",
        [rescue_proof_url, rescue_proof_url, req.params.id]
      );

      // Notify the reporting user and notify admins
      notifyReportingUser(
        req.params.id,
        'Stray Report Update: Rescued!',
        `Your reported stray #${req.params.id} (${report.species || 'animal'}) has been successfully rescued!`
      ).catch(() => {});
      try {
        const { notifyAdmins } = require('../notification/notification.service');
        notifyAdmins({
          title: 'Stray Animal Rescued',
          message: `Stray #${req.params.id} (${report.species || 'animal'}) has been rescued by ${user.name || user.email}.`,
          type: 'stray',
          referenceId: req.params.id
        }).catch(() => {});
      } catch (_) {}

      const [updated] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      return success(res, normalizeMedia(req, updated[0]));
    } catch (error) {
      console.error('Error in markRescued:', error);
      return failure(res, 500, 'Failed to mark stray as rescued: ' + error.message);
    }
  },

  // 6. Adoption Pipeline Bridge (POST /api/strays/:id/convert-to-adoption)
  convertToAdoption: async (req, res) => {
    try {
      const [rows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      if (!rows.length) return failure(res, 404, 'Stray report not found');
      const report = rows[0];

      const user = await getUserInfo(req.user.id);
      if (!user) return failure(res, 401, 'User account not found');

      const role = String(user.role || req.user.role || '').trim().toLowerCase();
      const isAdminUser = role === 'admin' || isAdmin(req);
      if (role !== 'ngo' && !isAdminUser) {
        return failure(res, 403, 'Only NGOs and Admins can list a rescued stray for adoption.');
      }

      const userEmail = (user.email || req.user.email || '').toLowerCase();
      const claimedEmail = (report.claimed_by_email || '').toLowerCase();

      if (!isAdminUser && userEmail !== claimedEmail) {
        return failure(res, 403, 'Only the rescuer who claimed and rescued this stray can list it for adoption.');
      }

      if (report.status !== 'Rescued' && report.status !== 'Claimed') {
        return failure(res, 400, 'Only rescued animals can be converted to adoption listings');
      }

      // 1. Resolve animal type
      const speciesName = report.species || 'Dog';
      const [typeRows] = await db.query(
        'SELECT type_id FROM animaltypes WHERE LOWER(type_name) = LOWER(?) LIMIT 1',
        [speciesName]
      );
      const typeId = typeRows.length ? typeRows[0].type_id : 1;

      // 2. Resolve breed
      let resolvedBreedId = null;
      let resolvedBreedName = report.detected_breed || 'Mixed Breed';

      if (report.detected_breed) {
        const [breedRows] = await db.query(
          'SELECT breed_id, breed_name FROM breeds WHERE type_id=? AND LOWER(breed_name)=LOWER(?) LIMIT 1',
          [typeId, report.detected_breed]
        );
        if (breedRows.length) {
          resolvedBreedId = breedRows[0].breed_id;
          resolvedBreedName = breedRows[0].breed_name;
        } else {
          try {
            const [newBreed] = await db.query(
              'INSERT INTO breeds (type_id, breed_name) VALUES (?, ?)',
              [typeId, report.detected_breed]
            );
            resolvedBreedId = newBreed.insertId;
          } catch (_) {}
        }
      }

      // 3. Ensure donor record exists
      await db.query('INSERT IGNORE INTO donors (donor_id, name) VALUES (?, ?)', [
        req.user.id,
        user.name || 'Verified Rescuer'
      ]);

      const photoUrl = report.rescue_proof_url || report.photo_url || '/uploads/demo-dog.png';
      const petName = req.body.name || `Rescued ${report.detected_breed || report.species}`;
      let age = '1';
      if (req.body.age !== undefined && req.body.age !== null) {
        const rawAge = String(req.body.age).trim();
        const lower = rawAge.toLowerCase();
        if (lower.includes('puppy') || lower.includes('kitten')) {
          age = '0';
        } else if (lower.includes('adult') || lower.includes('young') || lower.includes('senior')) {
          age = '1';
        } else if (/^\d+$/.test(rawAge)) {
          age = rawAge;
        } else {
          age = '1';
        }
      }
      const gender = req.body.gender || 'Unknown';
      const description =
        req.body.description ||
        `Rescued from ${report.location_label || 'street'}. Backstory: ${report.description || 'Saved by verified community rescuer.'}`;

      // Insert into pets with status = 'Pending' and is_approved = 'Pending'
      const [insertPetResult] = await db.query(
        `INSERT INTO pets
          (donor_id, user_id, name, type_id, breed_id, breed, age, gender, description, image_url, category, status, is_approved, is_live)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'Pending', 'Pending', 0)`,
        [
          req.user.id,
          req.user.id,
          petName,
          typeId,
          resolvedBreedId,
          resolvedBreedName,
          age,
          gender,
          description,
          photoUrl,
          speciesName.toLowerCase()
        ]
      );

      const petId = insertPetResult.insertId;

      // 4. Update stray_reports status to ListedForAdoption
      await db.query(
        "UPDATE stray_reports SET status = 'ListedForAdoption', converted_pet_id = ? WHERE id = ?",
        [petId, req.params.id]
      );

      const [updatedReportRows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);

      return res.status(201).json({
        success: true,
        message: 'Rescued pet submitted for adoption approval. Awaiting admin review.',
        pet_id: petId,
        report: normalizeMedia(req, updatedReportRows[0])
      });
    } catch (error) {
      console.error('Error in convertToAdoption:', error);
      return failure(res, 500, 'Failed to convert stray to adoption listing: ' + error.message);
    }
  },

  // 7. Admin Force-Close / Resolved (PATCH /api/strays/:id/admin-close)
  adminClose: async (req, res) => {
    try {
      if (!isAdmin(req)) {
        return failure(res, 403, 'Admin privileges required');
      }

      const [rows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      if (!rows.length) return failure(res, 404, 'Stray report not found');

      await db.query(
        "UPDATE stray_reports SET status = 'Rescued' WHERE id = ?",
        [req.params.id]
      );

      notifyReportingUser(
        req.params.id,
        'Stray Report Update: Closed',
        `Your reported stray #${req.params.id} has been marked as resolved.`
      ).catch(() => {});
      try {
        const { notifyAdmins } = require('../notification/notification.service');
        notifyAdmins({
          title: 'Stray Report Closed',
          message: `Stray #${req.params.id} was closed by Admin.`,
          type: 'stray',
          referenceId: req.params.id
        }).catch(() => {});
      } catch (_) {}

      const [updated] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      return success(res, normalizeMedia(req, updated[0]));
    } catch (error) {
      console.error('Error in adminClose:', error);
      return failure(res, 500, 'Failed to close stray report: ' + error.message);
    }
  },

  // 8. Admin Dismiss Fake Report (PATCH /api/strays/:id/dismiss)
  dismissReport: async (req, res) => {
    try {
      if (!isAdmin(req)) {
        return failure(res, 403, 'Admin privileges required');
      }

      const [rows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      if (!rows.length) return failure(res, 404, 'Stray report not found');

      await db.query(
        "UPDATE stray_reports SET status = 'Dismissed' WHERE id = ?",
        [req.params.id]
      );

      const [updated] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      return success(res, normalizeMedia(req, updated[0]));
    } catch (error) {
      console.error('Error in dismissReport:', error);
      return failure(res, 500, 'Failed to dismiss stray report: ' + error.message);
    }
  },

  // 9. Reporter or Admin Re-open Claimed Report without Rescue Photo (POST /api/strays/:id/reopen)
  reopenReport: async (req, res) => {
    try {
      const user = await getUserInfo(req.user.id);
      if (!user) return failure(res, 401, 'User account not found');

      const [rows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      if (!rows.length) return failure(res, 404, 'Stray report not found');

      const report = rows[0];
      const role = String(user.role || req.user.role || '').trim().toLowerCase();
      const isAdminUser = role === 'admin' || isAdmin(req);
      const userEmail = (user.email || req.user.email || '').trim().toLowerCase();
      const reporterEmail = (report.reporter_email || '').trim().toLowerCase();
      const isOriginalReporter =
        (report.reporter_id != null && Number(report.reporter_id) === Number(req.user.id)) ||
        (Boolean(reporterEmail) && reporterEmail === userEmail);

      if (!isAdminUser && !isOriginalReporter) {
        return failure(res, 403, 'Only the original reporter or an admin can re-open this stray report.');
      }

      if (String(report.status || '').trim().toLowerCase() !== 'claimed') {
        return failure(res, 400, 'Only claimed stray reports can be re-opened.');
      }

      const hasRescuePhoto =
        (report.rescue_photo_url && String(report.rescue_photo_url).trim().length > 0) ||
        (report.rescue_proof_url && String(report.rescue_proof_url).trim().length > 0);
      if (hasRescuePhoto) {
        return failure(res, 400, 'Cannot re-open: a rescue photo has already been uploaded.');
      }

      await db.query(
        "UPDATE stray_reports SET status = 'Reported', claimed_by = NULL, claimed_by_ngo_id = NULL, claimed_by_email = NULL, claimed_by_name = NULL, claimed_at = NULL WHERE id = ?",
        [req.params.id]
      );

      const [updatedRows] = await db.query('SELECT * FROM stray_reports WHERE id = ?', [req.params.id]);
      const updatedReport = normalizeMedia(req, updatedRows[0]);

      return res.status(200).json({
        success: true,
        message: 'Stray alert re-opened for rescue.',
        report: updatedReport,
        data: updatedReport
      });
    } catch (error) {
      console.error('Error in reopenReport:', error);
      return failure(res, 500, 'Failed to re-open stray report: ' + error.message);
    }
  }
};
