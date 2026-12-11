const router = require('express').Router();
const db = require('../config/database').promise();
const logger = require('../config/logger');
const { success, failure, fileUrl } = require('../api/common/response');
const { attachAdopterTrustSummaries } = require('../api/common/adopter_trust');
const { checkToken } = require('../api/auth/token_validation');
const petsStore = require('../api/pet/pet.store');
const { match: computePetMatch } = require('../api/recommendation/matching');

// Authenticated router
router.use(checkToken);

/**
 * Determine adoption status according to specification:
 * - 'Completed / Adopted'
 * - 'Approved Meetup'
 * - 'Pending Request'
 * - 'Rejected'
 */
function resolveAdoptionStatus(meetupStatus, petStatus, isAdopted, isDonorAccepted, isAdopterAccepted, appStatus) {
  const mStatus = String(meetupStatus || '').toLowerCase();
  const pStatus = String(petStatus || '').toLowerCase();
  const aStatus = String(appStatus || '').toLowerCase();

  // Completed / Adopted
  if (isAdopted === 1 || isAdopted === true || pStatus === 'adopted' || mStatus === 'completed' || mStatus === 'adopted') {
    return 'Completed / Adopted';
  }

  // Rejected / Cancelled
  if (mStatus === 'rejected' || mStatus === 'cancelled' || isDonorAccepted === -1 || aStatus === 'rejected') {
    return 'Rejected';
  }

  // Approved Meetup
  if ((Boolean(isDonorAccepted) && Boolean(isAdopterAccepted)) ||
      ['approved', 'accepted', 'scheduled'].includes(mStatus) ||
      ['approved', 'accepted'].includes(aStatus)) {
    return 'Approved Meetup';
  }

  // Default: Pending Request
  return 'Pending Request';
}

/**
 * Check if applicant is verified (CNIC approved or role === 'ngo' or users.verification_status === 'Verified')
 */
function isApplicantVerified(userRow, uvRow) {
  const role = String(userRow?.role || '').toLowerCase();
  if (role === 'ngo') return true;
  const userVer = String(userRow?.verification_status || '').toLowerCase();
  if (['verified', 'approved', 'valid', 'done'].includes(userVer)) return true;
  const uvStatus = String(uvRow?.verification_status || '').toLowerCase();
  if (['verified', 'approved', 'valid', 'done'].includes(uvStatus)) return true;
  return false;
}

/**
 * Normalize application status: if applicant is verified and status is pending verification, advance to 'pending'
 */
async function normalizeAppStatusIfNeeded(appId, currentStatus, isVerified) {
  const s = String(currentStatus || '').toLowerCase();
  const isPendingVer = s === 'pending_verification' || s === 'pending_identity_verification' || s === 'pending identity verification';
  if (isPendingVer && isVerified) {
    try {
      await db.query(
        "UPDATE adoption_applications SET status = 'pending' WHERE application_id = ?",
        [appId]
      );
    } catch (_) {}
    return 'pending';
  }
  return currentStatus;
}

/**
 * Compute 6-D weighted cosine similarity + favorite affinity match for (adopterId, petId).
 */
async function computeApplicantCompatibility(adopterId, petId) {
  try {
    const [adopterPrefs] = await db.query(
      'SELECT * FROM adopter_preferences WHERE user_id = ? AND is_completed = 1 LIMIT 1',
      [adopterId]
    );
    if (!adopterPrefs.length) return null;
    const petRow = await petsStore.find(petId);
    if (!petRow) return null;
    const [favorites] = await db.query(
      'SELECT f.pet_id, p.category, COALESCE(a.type_name, p.category) AS animal, p.breed, p.care_profile ' +
        'FROM favorites f JOIN pets p ON f.pet_id = p.pet_id LEFT JOIN animaltypes a ON a.type_id = p.type_id WHERE f.user_id = ?',
      [adopterId]
    );
    return computePetMatch(adopterPrefs[0], petRow, favorites);
  } catch (_) {
    return null;
  }
}

function parseBreakdownJson(raw) {
  if (!raw) return null;
  if (typeof raw === 'object') return raw;
  try {
    const parsed = JSON.parse(String(raw));
    return parsed && typeof parsed === 'object' ? parsed : null;
  } catch (_) {
    return null;
  }
}

async function resolveApplicationCompatibility(app) {
  let breakdown = parseBreakdownJson(app.compatibility_breakdown);
  let score = app.compatibility_score;
  if (!breakdown) {
    const computed = await computeApplicantCompatibility(app.adopter_id, app.pet_id);
    if (computed) {
      breakdown = computed;
      if (score === null || score === undefined) {
        const num = Number(computed.match_score ?? computed.score);
        if (Number.isFinite(num)) {
          score = Math.round(num * 100) / 100;
        }
      }
    }
  }
  return {
    compatibility_score: score,
    compatibility_breakdown: breakdown,
  };
}

/**
 * GET /api/adoptions/my-adoptions
 * Returns all pets adopted by or requested by the logged-in user.
 */
router.get('/my-adoptions', async (req, res) => {
  try {
    const userId = req.user.id;
    let userEmail = (req.user?.email || '').trim().toLowerCase();

    if (!userEmail && userId) {
      try {
        const [uRows] = await db.query('SELECT email FROM users WHERE user_id = ?', [userId]);
        if (uRows.length && uRows[0].email) {
          userEmail = uRows[0].email.trim().toLowerCase();
        }
      } catch (_) {}
    }

    const itemsByPetId = new Map();

    // 1. Fetch meetups / meetuprequest where logged-in user is the adopter
    try {
      const [meetups] = await db.query(`
        SELECT 
          m.meetup_id,
          m.pet_id,
          m.donor_id,
          m.adopter_id,
          m.location AS meetup_location,
          m.time AS meetup_time,
          m.is_accepted_by_donor,
          m.is_accepted_by_adopter,
          m.status AS meetup_status,
          m.add_verification,
          m.payment_status,
          p.pet_id,
          p.name AS pet_name,
          p.category AS species,
          p.breed,
          p.age,
          p.gender,
          p.description,
          p.image_url,
          p.location_label,
          p.status AS pet_status,
          p.is_adopted
        FROM meetuprequest m
        JOIN pets p ON p.pet_id = m.pet_id
        WHERE (
          m.adopter_id = ?
          OR (? != '' AND m.adopter_id IN (SELECT user_id FROM users WHERE LOWER(email) = ?))
        )
        ORDER BY (LOWER(m.status) = 'completed') DESC, m.meetup_id DESC
      `, [userId, userEmail, userEmail]);

      for (const m of meetups) {
        if (!itemsByPetId.has(m.pet_id)) {
          itemsByPetId.set(m.pet_id, {
            source: 'meetuprequest',
            meetup_id: m.meetup_id,
            pet_id: m.pet_id,
            pet_name: m.pet_name,
            species: m.species || 'Pet',
            breed: m.breed || 'Unknown',
            age: m.age || '',
            gender: m.gender || '',
            description: m.description || '',
            image_url: m.image_url || '',
            location_label: m.location_label || m.meetup_location || '',
            meetup_time: m.meetup_time,
            meetup_location: m.meetup_location,
            meetup_status: m.meetup_status,
            pet_status: m.pet_status,
            is_adopted: m.is_adopted,
            is_accepted_by_donor: m.is_accepted_by_donor,
            is_accepted_by_adopter: m.is_accepted_by_adopter,
            add_verification: m.add_verification,
          });
        }
      }
    } catch (err) {
      logger.warn(`Could not query meetuprequest for my-adoptions: ${err.message}`);
    }

    // 2. Also check if separate meetups table exists
    try {
      const [hasMeetups] = await db.query("SHOW TABLES LIKE 'meetups'");
      if (hasMeetups.length > 0) {
        const [mRows] = await db.query(`
          SELECT 
            m.meetup_id, m.pet_id, m.donor_id, m.adopter_id, m.location AS meetup_location,
            m.time AS meetup_time, m.is_accepted_by_donor, m.is_accepted_by_adopter,
            m.status AS meetup_status, p.name AS pet_name, p.category AS species,
            p.breed, p.age, p.gender, p.description, p.image_url, p.location_label,
            p.status AS pet_status, p.is_adopted
          FROM meetups m
          JOIN pets p ON p.pet_id = m.pet_id
          WHERE (
            m.adopter_id = ?
            OR (? != '' AND m.adopter_id IN (SELECT user_id FROM users WHERE LOWER(email) = ?))
          )
        `, [userId, userEmail, userEmail]);

        for (const m of mRows) {
          if (!itemsByPetId.has(m.pet_id)) {
            itemsByPetId.set(m.pet_id, {
              source: 'meetups',
              meetup_id: m.meetup_id,
              pet_id: m.pet_id,
              pet_name: m.pet_name,
              species: m.species || 'Pet',
              breed: m.breed || 'Unknown',
              age: m.age || '',
              gender: m.gender || '',
              description: m.description || '',
              image_url: m.image_url || '',
              location_label: m.location_label || m.meetup_location || '',
              meetup_time: m.meetup_time,
              meetup_location: m.meetup_location,
              meetup_status: m.meetup_status,
              pet_status: m.pet_status,
              is_adopted: m.is_adopted,
              is_accepted_by_donor: m.is_accepted_by_donor,
              is_accepted_by_adopter: m.is_accepted_by_adopter,
            });
          }
        }
      }
    } catch (_) {}

    // 3. Scan adoption_requests if table exists
    try {
      const [hasRequests] = await db.query("SHOW TABLES LIKE 'adoption_requests'");
      if (hasRequests.length > 0) {
        const [cols] = await db.query("SHOW COLUMNS FROM adoption_requests");
        const colNames = new Set(cols.map(c => c.Field));
        const adopterCol = colNames.has('adopter_id') ? 'adopter_id' : (colNames.has('user_id') ? 'user_id' : null);
        const idCol = colNames.has('adoption_id') ? 'adoption_id' : (colNames.has('id') ? 'id' : 'request_id');

        if (colNames.has('pet_id') && adopterCol) {
          const [requests] = await db.query(`
            SELECT r.${idCol} AS req_id, r.pet_id, r.status AS req_status,
                   ${colNames.has('created_at') ? 'r.created_at' : 'NULL'} AS req_time,
                   p.name AS pet_name, p.category AS species, p.breed, p.age, p.gender,
                   p.description, p.image_url, p.location_label, p.status AS pet_status, p.is_adopted
            FROM adoption_requests r
            JOIN pets p ON p.pet_id = r.pet_id
            WHERE r.${adopterCol} = ?
          `, [userId]);

          for (const r of requests) {
            if (!itemsByPetId.has(r.pet_id)) {
              itemsByPetId.set(r.pet_id, {
                source: 'adoption_requests',
                meetup_id: r.req_id,
                pet_id: r.pet_id,
                pet_name: r.pet_name,
                species: r.species || 'Pet',
                breed: r.breed || 'Unknown',
                age: r.age || '',
                gender: r.gender || '',
                description: r.description || '',
                image_url: r.image_url || '',
                location_label: r.location_label || '',
                meetup_time: r.req_time,
                meetup_status: r.req_status,
                pet_status: r.pet_status,
                is_adopted: r.is_adopted,
              });
            }
          }
        }
      }
    } catch (err) {
      logger.warn(`Could not scan adoption_requests: ${err.message}`);
    }

    // 4. Scan applications table
    try {
      const [appRows] = await db.query(`
        SELECT a.application_id, a.user_id, a.meetup_id, a.verification_status, a.created_at,
               m.pet_id, m.location AS meetup_location, m.time AS meetup_time, m.status AS meetup_status,
               p.name AS pet_name, p.category AS species, p.breed, p.age, p.gender,
               p.description, p.image_url, p.location_label, p.status AS pet_status, p.is_adopted
        FROM applications a
        JOIN meetuprequest m ON m.meetup_id = a.meetup_id
        JOIN pets p ON p.pet_id = m.pet_id
        WHERE a.user_id = ?
      `, [userId]);

      for (const a of appRows) {
        if (!itemsByPetId.has(a.pet_id)) {
          itemsByPetId.set(a.pet_id, {
            source: 'applications',
            meetup_id: a.meetup_id,
            pet_id: a.pet_id,
            pet_name: a.pet_name,
            species: a.species || 'Pet',
            breed: a.breed || 'Unknown',
            age: a.age || '',
            gender: a.gender || '',
            description: a.description || '',
            image_url: a.image_url || '',
            location_label: a.location_label || a.meetup_location || '',
            meetup_time: a.meetup_time || a.created_at,
            meetup_status: a.meetup_status,
            pet_status: a.pet_status,
            is_adopted: a.is_adopted,
            add_verification: a.verification_status,
          });
        }
      }
    } catch (_) {}

    // 5. Scan adoption_checkups to ensure all adopted pets assigned to this adopter appear
    try {
      const [checkupPets] = await db.query(`
        SELECT DISTINCT c.pet_id, c.adoption_id,
               p.name AS pet_name, p.category AS species, p.breed, p.age, p.gender,
               p.description, p.image_url, p.location_label, p.status AS pet_status, p.is_adopted
        FROM adoption_checkups c
        JOIN pets p ON p.pet_id = c.pet_id
        WHERE (
          c.adopter_id = ?
          OR (? != '' AND c.adopter_id IN (SELECT user_id FROM users WHERE LOWER(email) = ?))
        )
      `, [userId, userEmail, userEmail]);

      for (const cp of checkupPets) {
        if (!itemsByPetId.has(cp.pet_id)) {
          itemsByPetId.set(cp.pet_id, {
            source: 'adoption_checkups',
            meetup_id: cp.adoption_id,
            pet_id: cp.pet_id,
            pet_name: cp.pet_name,
            species: cp.species || 'Pet',
            breed: cp.breed || 'Unknown',
            age: cp.age || '',
            gender: cp.gender || '',
            description: cp.description || '',
            image_url: cp.image_url || '',
            location_label: cp.location_label || '',
            meetup_status: 'completed',
            pet_status: 'Adopted',
            is_adopted: 1,
          });
        }
      }
    } catch (_) {}

    const list = Array.from(itemsByPetId.values());

    // 6. For each pet, check if there's any pending adoption check-in
    const results = [];
    for (const item of list) {
      let hasPendingCheckin = false;
      let pendingCheckupId = null;
      let pendingMilestone = null;
      let pendingDueDate = null;

      try {
        const [cRows] = await db.query(`
          SELECT id, milestone_label, due_date, status
          FROM adoption_checkups
          WHERE pet_id = ?
            AND (
              adopter_id = ?
              OR (? != '' AND adopter_id IN (SELECT user_id FROM users WHERE LOWER(email) = ?))
            )
          ORDER BY 
            CASE status WHEN 'Pending' THEN 1 ELSE 2 END,
            due_date ASC
        `, [item.pet_id, userId, userEmail, userEmail]);

        const pendingRow = cRows.find(c => String(c.status).toLowerCase() === 'pending');
        if (pendingRow) {
          hasPendingCheckin = true;
          pendingCheckupId = pendingRow.id;
          pendingMilestone = pendingRow.milestone_label;
          pendingDueDate = pendingRow.due_date;
        }
      } catch (_) {}

      const adoptionStatus = resolveAdoptionStatus(
        item.meetup_status,
        item.pet_status,
        item.is_adopted,
        item.is_accepted_by_donor,
        item.is_accepted_by_adopter,
        item.add_verification
      );

      const handoverDate = item.meetup_time ? new Date(item.meetup_time).toISOString() : null;

      results.push({
        id: item.pet_id,
        pet_id: item.pet_id,
        name: item.pet_name,
        species: item.species,
        category: item.species,
        breed: item.breed,
        age: item.age,
        gender: item.gender,
        image_url: item.image_url,
        location_label: item.location_label,
        description: item.description,
        meetup_id: item.meetup_id,
        adoption_id: item.meetup_id,
        status: adoptionStatus,
        adoption_status: adoptionStatus,
        handover_date: handoverDate,
        meetup_time: handoverDate,
        meetup_location: item.meetup_location || item.location_label || null,
        post_adoption_checkin_pending: hasPendingCheckin,
        has_pending_checkin: hasPendingCheckin,
        is_checkin_pending: hasPendingCheckin,
        pending_checkup_id: pendingCheckupId,
        pending_milestone: pendingMilestone,
        pending_due_date: pendingDueDate,
        pet: {
          id: item.pet_id,
          pet_id: item.pet_id,
          name: item.pet_name,
          species: item.species,
          category: item.species,
          breed: item.breed,
          age: item.age,
          gender: item.gender,
          image_url: item.image_url,
          location_label: item.location_label,
          description: item.description,
        }
      });
    }

    // Sort order:
    // 1. Completed / Adopted with pending check-in first
    // 2. Completed / Adopted
    // 3. Approved Meetup
    // 4. Pending Request
    // 5. Rejected
    results.sort((a, b) => {
      const score = (r) => {
        if (r.status === 'Completed / Adopted' && r.post_adoption_checkin_pending) return 0;
        if (r.status === 'Completed / Adopted') return 1;
        if (r.status === 'Approved Meetup') return 2;
        if (r.status === 'Pending Request') return 3;
        return 4;
      };
      return score(a) - score(b);
    });

    return success(res, results);
  } catch (err) {
    logger.error('Error in GET /api/adoptions/my-adoptions:', err);
    return failure(res, 500, 'Could not retrieve your adoptions');
  }
});

// ==========================================
// FORMAL ADOPTION WORKFLOW & APPLICATIONS
// ==========================================

/**
 * POST /api/adoptions or POST /api/adoptions/apply
 * Formal adoption application submission by an adopter.
 * Resolves pet ownership strictly from MySQL (pets.owner_id / user_id / donor_id).
 */
router.post(['/', '/apply'], async (req, res) => {
  try {
    const adopterId = req.user.id;
    const petId = req.body.pet_id || req.body.petId;
    const profession = (req.body.profession || '').trim();
    const reason = (req.body.reason || '').trim();
    const experience = (req.body.experience || req.body.previous_pet_experience || '').trim();
    const livingEnvironment = (req.body.living_environment || req.body.livingEnvironment || '').trim();

    if (!petId) {
      return failure(res, 400, 'pet_id is required');
    }
    if (!profession || profession.length > 255) {
      return failure(res, 400, 'Please enter your profession (up to 255 characters)');
    }
    if (!reason || reason.length > 5000) {
      return failure(res, 400, 'Please provide your reason for adopting (up to 5000 characters)');
    }

    // 0. Check if adopter is restricted / marked Less Trusted due to 7+ or 30+ day overdue check-in
    const [requesterRows] = await db.query(
      `SELECT u.user_id, u.role, u.verification_status, uv.verification_status AS kyc_status,
              u.trust_status, u.is_adoption_restricted
       FROM users u
       LEFT JOIN user_verifications uv ON uv.user_id = u.user_id
       WHERE u.user_id = ? LIMIT 1`,
      [adopterId]
    );
    const requester = requesterRows[0];
    if (requester) {
      const [requesterSummary] = await attachAdopterTrustSummaries(db, [requester], 'user_id');
      if (
        requesterSummary.trust_tier === 'restricted_30d' ||
        requesterSummary.trust_tier === 'less_trusted_7d'
      ) {
        return failure(
          res,
          403,
          requesterSummary.trust_tier === 'restricted_30d'
            ? 'Adoption requests are restricted because you have a post-adoption check-in overdue by 30+ days.'
            : 'Adoption requests are restricted because your account is marked Less Trusted due to a post-adoption check-in overdue by 7+ days.'
        );
      }
    }

    // 1. Resolve pet and ownership strictly from MySQL (NEVER trust donor_id from frontend)
    const [pets] = await db.query(
      'SELECT pet_id, name, user_id, donor_id, image_url, status, is_adopted, has_active_return FROM pets WHERE pet_id = ?',
      [petId]
    );
    if (!pets.length) {
      return failure(res, 404, 'Pet not found');
    }
    const pet = pets[0];
    const donorId = pet.owner_id ?? pet.user_id ?? pet.donor_id;

    // Guardrail: Pet with active return hold cannot be applied for by new adopters (409)
    if (pet.has_active_return) {
      return failure(res, 409, 'This pet is currently in an active return or rehoming process and is not available for adoption');
    }

    // Prevent owner from applying to own pet
    if (String(donorId) === String(adopterId)) {
      return failure(res, 400, 'You cannot apply to adopt your own pet listing');
    }

    const petStatusLower = String(pet.status || '').toLowerCase().trim();
    const isAdopted = Boolean(pet.is_adopted) || petStatusLower === 'adopted';

    // Verify target pet's status is still 'available' (and has no completed adoption record)
    if (isAdopted || petStatusLower === 'adopted') {
      return failure(res, 400, 'This pet has already been adopted.');
    }

    const [completedAdoptions] = await db.query(
      'SELECT adoption_id FROM adoptions WHERE pet_id = ? LIMIT 1',
      [petId]
    );
    if (completedAdoptions.length > 0) {
      return failure(res, 400, 'This pet has already been adopted.');
    }

    // Check if pet has a completed adoption record in meetuprequest or adoption_applications
    const [completedMeetups] = await db.query(
      `SELECT meetup_id FROM meetuprequest WHERE pet_id = ? AND LOWER(status) IN ('completed', 'adopted') LIMIT 1`,
      [petId]
    );
    if (completedMeetups.length > 0) {
      return failure(res, 400, 'This pet has already been adopted.');
    }

    const [completedApps] = await db.query(
      `SELECT application_id FROM adoption_applications WHERE pet_id = ? AND LOWER(status) = 'completed' LIMIT 1`,
      [petId]
    );
    // Guardrail: Pet with active return hold cannot be applied for by new adopters (409)
    if (pet.has_active_return) {
      return failure(res, 409, 'This pet is currently in an active return or rehoming process and is not available for adoption');
    }

    if (completedApps.length > 0) {
      return failure(res, 400, 'This pet has already been adopted.');
    }

    if (petStatusLower !== 'available' && petStatusLower !== '') {
      return failure(res, 400, 'This pet has already been adopted.');
    }

    // 2. Block duplicate active applications for the same (adopter_id, pet_id)
    const [existing] = await db.query(
      `SELECT application_id, status FROM adoption_applications
       WHERE pet_id = ? AND adopter_id = ? AND LOWER(status) NOT IN ('rejected', 'cancelled', 'withdrawn')
       ORDER BY application_id DESC LIMIT 1`,
      [petId, adopterId]
    );
    if (existing.length) {
      return failure(
        res,
        409,
        `You already have an active application for this pet (Status: ${existing[0].status})`
      );
    }

    // 3. Resolve Adopter's verified KYC state (Exempt registered NGOs/Shelters from CNIC gate)
    const [userRows] = await db.query(
      'SELECT role, verification_status FROM users WHERE user_id = ? LIMIT 1',
      [adopterId]
    );
    const applicantUser = userRows[0] || {};
    const isApplicantNgo = String(applicantUser.role || req.user?.role || '').toLowerCase() === 'ngo';

    const [uvRows] = await db.query(
      'SELECT verification_status, cnic_pic, cnic_back_pic FROM user_verifications WHERE user_id = ? LIMIT 1',
      [adopterId]
    );
    const uv = uvRows[0] || {};
    const uvStatus = (uv.verification_status || '').trim().toLowerCase();
    const isUserVerified = ['verified', 'approved', 'valid', 'done'].includes(
      String(applicantUser.verification_status || '').toLowerCase()
    );
    const isKycVerified = isApplicantNgo || isUserVerified || ['approved', 'verified', 'valid', 'done'].includes(uvStatus);

    // Initial status gate:
    // If Adopter CNIC is not yet verified -> 'pending_verification'
    // If Adopter is Admin-verified or Applicant is a registered NGO/Shelter -> 'pending'
    const initialStatus = isKycVerified ? 'pending' : 'pending_verification';

    // 4. Capture passed compatibility_score & breakdown or compute via the 6-D weighted cosine matcher
    let compatibilityScore = null;
    const rawPassedScore = req.body.compatibility_score ?? req.body.compatibilityScore;
    if (rawPassedScore !== undefined && rawPassedScore !== null && String(rawPassedScore).trim() !== '') {
      const parsedScore = Number(rawPassedScore);
      if (Number.isFinite(parsedScore) && parsedScore >= 0 && parsedScore <= 100) {
        compatibilityScore = Math.round(parsedScore * 100) / 100;
      }
    }

    let compatibilityBreakdown = parseBreakdownJson(
      req.body.compatibility_breakdown ?? req.body.compatibilityBreakdown
    );

    if (compatibilityScore === null || !compatibilityBreakdown) {
      const matchResult = await computeApplicantCompatibility(adopterId, petId);
      if (matchResult) {
        if (!compatibilityBreakdown) {
          compatibilityBreakdown = matchResult;
        }
        if (compatibilityScore === null) {
          const computed = Number(matchResult.match_score ?? matchResult.score);
          if (Number.isFinite(computed)) {
            compatibilityScore = Math.round(computed * 100) / 100;
          }
        }
      }
    }

    const serializedBreakdown = compatibilityBreakdown ? JSON.stringify(compatibilityBreakdown) : null;

    // 5. Insert into adoption_applications
    const [result] = await db.query(
      `INSERT INTO adoption_applications
       (adopter_id, donor_id, pet_id, profession, reason, experience, living_environment, status, compatibility_score, compatibility_breakdown)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        adopterId,
        donorId,
        petId,
        profession,
        reason,
        experience,
        livingEnvironment,
        initialStatus,
        compatibilityScore,
        serializedBreakdown,
      ]
    );

    const applicationId = result.insertId;

    // Unhide any hidden conversation between adopter and donor for this pet
    try {
      const petKey = `pet:${petId}`;
      await db.query(
        `DELETE FROM hidden_conversations
         WHERE ((user_id = ? AND other_user_id = ?) OR (user_id = ? AND other_user_id = ?))
           AND (pet_key = ? OR pet_key = 'direct')`,
        [adopterId, donorId, donorId, adopterId, petKey]
      );
    } catch (_) {}

    // Sync into applications table for backward compatibility
    try {
      await db.query(
        `INSERT INTO applications (user_id, profession, reason, verification_status)
         VALUES (?, ?, ?, ?)`,
        [adopterId, profession, reason, initialStatus]
      );
    } catch (_) {}

    // 6. Cross-role notifications
    try {
      const { sendNotification, notifyAdmins } = require('../api/notification/notification.service');
      const [adopterRows] = await db.query('SELECT name, email FROM users WHERE user_id = ?', [adopterId]);
      const adopterName = adopterRows[0]?.name || 'An adopter';

      // Notify Adopter
      sendNotification({
        userId: adopterId,
        title: 'Adoption Application Submitted',
        message: isKycVerified
          ? `Your application for ${pet.name} was successfully submitted and is awaiting owner review.`
          : `Your application for ${pet.name} was submitted! Please upload your CNIC identity documents to complete verification.`,
        type: 'adoption',
        referenceId: applicationId,
      }).catch(() => {});

      if (isKycVerified) {
        // Notify Donor/NGO
        sendNotification({
          userId: donorId,
          title: 'New Verified Adoption Application',
          message: `${adopterName} submitted a verified application to adopt ${pet.name}. Review it now!`,
          type: 'adoption',
          referenceId: applicationId,
        }).catch(() => {});
      } else {
        // Notify Admins to review KYC once uploaded
        notifyAdmins({
          title: 'Adoption Application (KYC Pending)',
          message: `${adopterName} applied for ${pet.name}. Application is pending CNIC identity verification.`,
          type: 'kyc',
          referenceId: applicationId,
        }).catch(() => {});
      }
    } catch (_) {}

    return success(
      res,
      {
        application_id: applicationId,
        pet_id: pet.pet_id,
        pet_name: pet.name,
        pet_image: pet.image_url ? fileUrl(req, pet.image_url) : null,
        donor_id: donorId,
        adopter_id: adopterId,
        profession,
        reason,
        experience,
        living_environment: livingEnvironment,
        status: initialStatus,
        compatibility_score: compatibilityScore,
        compatibility_breakdown: compatibilityBreakdown,
        is_kyc_verified: isKycVerified,
        kyc_prompt_required: !isKycVerified,
      },
      201
    );
  } catch (err) {
    logger.error('Error in POST /api/adoptions/apply:', err);
    return failure(res, 500, 'Could not submit adoption application: ' + err.message);
  }
});

/**
 * GET /api/adoptions/applications
 * Returns applications filtered by user role (Adopter gets submitted, Donor gets received, Admin gets all).
 */
router.get('/applications', async (req, res) => {
  try {
    const userId = req.user.id;
    const userRole = String(req.user.role || '').toLowerCase();
    const isAdminUser = userRole === 'admin';

    let sql = `
      SELECT a.*,
             p.name AS pet_name, p.category AS species, p.breed, p.image_url AS pet_image,
             p.status AS pet_status, p.is_adopted,
             p.user_id AS pet_user_id, p.donor_id AS pet_donor_id,
             p.is_free AS pet_is_free, p.adoption_fee_pkr AS pet_adoption_fee_pkr,
             (SELECT COUNT(*) FROM MeetupRequest m
              WHERE m.pet_id = a.pet_id AND m.donor_id = a.donor_id AND m.adopter_id = a.adopter_id
                AND LOWER(COALESCE(m.status, 'proposed')) NOT IN ('declined', 'cancelled', 'rejected')) AS active_meetup_count,
             (SELECT m.meetup_id FROM MeetupRequest m
              WHERE m.pet_id = a.pet_id AND m.donor_id = a.donor_id AND m.adopter_id = a.adopter_id
                AND LOWER(COALESCE(m.status, 'proposed')) NOT IN ('declined', 'cancelled', 'rejected')
              ORDER BY m.meetup_id DESC LIMIT 1) AS existing_meetup_id,
             (SELECT COALESCE(mv.payment_status, m.payment_status)
              FROM MeetupRequest m
              LEFT JOIN meetup_verifications mv ON mv.meetup_id = m.meetup_id
              WHERE m.pet_id = a.pet_id AND m.donor_id = a.donor_id AND m.adopter_id = a.adopter_id
                AND LOWER(COALESCE(m.status, 'proposed')) NOT IN ('declined', 'cancelled', 'rejected')
              ORDER BY m.meetup_id DESC LIMIT 1) AS payment_status,
             adopter.name AS adopter_name, adopter.email AS adopter_email, adopter.role AS adopter_role,
             adopter.verification_status AS adopter_user_verification_status,
             adopter.profile_image AS adopter_profile_image,
             COALESCE(adopter.trust_status, 'trusted') AS adopter_trust_status,
             COALESCE(adopter.is_adoption_restricted, 0) AS adopter_is_adoption_restricted,
             adopter.trust_flag_reason AS adopter_trust_flag_reason,
             donor.name AS donor_name, donor.email AS donor_email,
             uv.verification_status AS adopter_kyc_status, uv.cnic_number, uv.address AS adopter_address
      FROM adoption_applications a
      JOIN pets p ON p.pet_id = a.pet_id
      JOIN users adopter ON adopter.user_id = a.adopter_id
      JOIN users donor ON donor.user_id = a.donor_id
      LEFT JOIN user_verifications uv ON uv.user_id = a.adopter_id
    `;
    const params = [];

    const scopeAll = String(req.query.scope || '').toLowerCase() === 'all';
    if (!isAdminUser) {
      if (scopeAll || userRole === 'ngo') {
        sql += ' WHERE (a.donor_id = ? OR a.adopter_id = ?)';
        params.push(userId, userId);
      } else if (userRole === 'donor') {
        sql += ' WHERE a.donor_id = ?';
        params.push(userId);
      } else {
        sql += ' WHERE a.adopter_id = ?';
        params.push(userId);
      }
    }

    sql += ' ORDER BY a.application_id DESC';

    const [rows] = await db.query(sql, params);

    const candidateMeetupIds = rows
      .filter((r) => String(r.status || '').trim().toLowerCase() !== 'completed' && r.existing_meetup_id)
      .map((r) => r.existing_meetup_id);
    const confirmedSecByMeetup = new Map();
    if (candidateMeetupIds.length) {
      try {
        const [secRows] = await db.query(
          'SELECT meetup_id, donor_confirmed, adopter_confirmed, approval FROM SecureMeetup WHERE meetup_id IN (?) ORDER BY secure_meetup_id DESC',
          [candidateMeetupIds]
        );
        for (const s of secRows) {
          if (!confirmedSecByMeetup.has(String(s.meetup_id))) {
            confirmedSecByMeetup.set(String(s.meetup_id), s);
          }
        }
      } catch (_) {}
    }

    const enrichedRows = await attachAdopterTrustSummaries(db, rows, 'adopter_id');
    const data = await Promise.all(enrichedRows.map(async (r) => {
      const isVerified = isApplicantVerified(
        { role: r.adopter_role, verification_status: r.adopter_user_verification_status },
        { verification_status: r.adopter_kyc_status }
      );
      let normalizedStatus = await normalizeAppStatusIfNeeded(r.application_id, r.status, isVerified);
      let petStatus = r.pet_status;
      let isAdopted = r.is_adopted;

      if (String(normalizedStatus || '').toLowerCase() !== 'completed' && r.existing_meetup_id) {
        const sec = confirmedSecByMeetup.get(String(r.existing_meetup_id));
        const secConfirmed = Boolean(sec) &&
          ((Boolean(sec.donor_confirmed) && Boolean(sec.adopter_confirmed)) ||
            String(sec.approval || '').trim().toLowerCase() === 'approved');
        if (secConfirmed) {
          const { isPaymentVerifiedForMeetup, finalizeAdoptionForMeetup } = require('../api/meetup/adoption.service');
          const payCheck = await isPaymentVerifiedForMeetup(r.existing_meetup_id);
          if (payCheck.isFreePet || payCheck.paymentApproved) {
            await finalizeAdoptionForMeetup(r.existing_meetup_id);
            normalizedStatus = 'Completed';
            petStatus = 'Adopted';
            isAdopted = 1;
          }
        }
      }

      const compat = await resolveApplicationCompatibility(r);

      return {
        ...r,
        ...compat,
        pet_status: petStatus,
        is_adopted: isAdopted,
        status: normalizedStatus,
        pet_image: r.pet_image ? fileUrl(req, r.pet_image) : null,
        adopter_profile_image: r.adopter_profile_image ? fileUrl(req, r.adopter_profile_image) : null,
        is_kyc_verified: isVerified,
      };
    }));

    return success(res, data);
  } catch (err) {
    logger.error('Error in GET /api/adoptions/applications:', err);
    return failure(res, 500, 'Could not load applications: ' + err.message);
  }
});

/**
 * GET /api/adoptions/application/:id
 * Retrieve details of a specific application.
 */
router.get('/application/:id', async (req, res) => {
  try {
    const [rows] = await db.query(
      `SELECT a.*,
              p.name AS pet_name, p.category AS species, p.breed, p.image_url AS pet_image,
              p.status AS pet_status, p.is_adopted,
              p.user_id AS pet_user_id, p.donor_id AS pet_donor_id,
              adopter.name AS adopter_name, adopter.email AS adopter_email, adopter.role AS adopter_role,
              adopter.verification_status AS adopter_user_verification_status,
              adopter.profile_image AS adopter_profile_image,
              COALESCE(adopter.trust_status, 'trusted') AS adopter_trust_status,
              COALESCE(adopter.is_adoption_restricted, 0) AS adopter_is_adoption_restricted,
              adopter.trust_flag_reason AS adopter_trust_flag_reason,
              donor.name AS donor_name, donor.email AS donor_email,
              uv.verification_status AS adopter_kyc_status, uv.cnic_number, uv.address AS adopter_address
       FROM adoption_applications a
       JOIN pets p ON p.pet_id = a.pet_id
       JOIN users adopter ON adopter.user_id = a.adopter_id
       JOIN users donor ON donor.user_id = a.donor_id
       LEFT JOIN user_verifications uv ON uv.user_id = a.adopter_id
       WHERE a.application_id = ?`,
      [req.params.id]
    );

    if (!rows.length) {
      return failure(res, 404, 'Application not found');
    }

    const [enrichedApps] = await Promise.all([
      attachAdopterTrustSummaries(db, [rows[0]], 'adopter_id'),
    ]);
    const app = enrichedApps[0];
    const isParticipant =
      String(req.user.id) === String(app.adopter_id) ||
      String(req.user.id) === String(app.donor_id) ||
      String(req.user.role).toLowerCase() === 'admin';

    if (!isParticipant) {
      return failure(res, 403, 'This adoption application is private');
    }

    const isVerified = isApplicantVerified(
      { role: app.adopter_role, verification_status: app.adopter_user_verification_status },
      { verification_status: app.adopter_kyc_status }
    );
    const normalizedStatus = await normalizeAppStatusIfNeeded(app.application_id, app.status, isVerified);
    const compat = await resolveApplicationCompatibility(app);

    return success(res, {
      ...app,
      ...compat,
      status: normalizedStatus,
      pet_image: app.pet_image ? fileUrl(req, app.pet_image) : null,
      adopter_profile_image: app.adopter_profile_image ? fileUrl(req, app.adopter_profile_image) : null,
      is_kyc_verified: isVerified,
    });
  } catch (err) {
    logger.error('Error in GET /api/adoptions/application/:id:', err);
    return failure(res, 500, 'Could not load application details');
  }
});

/**
 * POST /api/adoptions/application/:id/review
 * Donor / NGO Application Review (or Admin)
 * Once KYC is verified, Donor/NGO reviews application + compatibility and clicks Approve or Reject.
 */
router.post('/application/:id/review', async (req, res) => {
  try {
    const applicationId = req.params.id;
    const rawStatus = (req.body.status || '').trim();
    const reason = (req.body.reason || req.body.rejection_reason || '').trim();

    const normalizedStatus =
      rawStatus.toLowerCase() === 'approved' ? 'Approved' :
      rawStatus.toLowerCase() === 'rejected' ? 'Rejected' : null;

    if (!normalizedStatus) {
      return failure(res, 400, "Status must be 'Approved' or 'Rejected'");
    }
    if (normalizedStatus === 'Rejected' && !reason) {
      return failure(res, 400, 'Please provide a rejection reason');
    }

    const [rows] = await db.query(
      `SELECT a.*, p.name AS pet_name,
              p.is_free AS pet_is_free, p.adoption_fee_pkr AS pet_adoption_fee_pkr,
              p.user_id AS pet_user_id, p.donor_id AS pet_donor_id,
              u.role AS adopter_role,
              u.verification_status AS adopter_user_status,
              uv.verification_status AS adopter_kyc_status
       FROM adoption_applications a
       JOIN pets p ON p.pet_id = a.pet_id
       LEFT JOIN users u ON u.user_id = a.adopter_id
       LEFT JOIN user_verifications uv ON uv.user_id = a.adopter_id
       WHERE a.application_id = ?`,
      [applicationId]
    );

    if (!rows.length) {
      return failure(res, 404, 'Application not found');
    }

    const [enrichedApps] = await Promise.all([
      attachAdopterTrustSummaries(db, [rows[0]], 'adopter_id'),
    ]);
    const app = enrichedApps[0];

    // Strict per-application ownership guard: explicitly block applicants (including NGOs) from approving/rejecting their own requests
    if (String(req.user.id) === String(app.adopter_id)) {
      return failure(res, 403, "Only the pet's listing owner can approve or reject this request.");
    }

    const petOwnerId = app.pet_owner_id ?? app.pet_user_id ?? app.pet_donor_id ?? app.donor_id;
    const isOwner =
      String(req.user.id) === String(petOwnerId) &&
      String(req.user.id) === String(app.donor_id) &&
      String(req.user.id) !== String(app.adopter_id);
    const isAdminUser = String(req.user.role).toLowerCase() === 'admin';

    if (!isOwner && !isAdminUser) {
      return failure(res, 403, "Only the pet's listing owner can approve or reject this request.");
    }

    // Donor can only approve if adopter KYC is verified (or adopter is a registered NGO/Shelter)
    const isAdopterNgo = String(app.adopter_role || '').toLowerCase() === 'ngo';
    const verifiedStatuses = ['approved', 'verified', 'valid', 'done'];
    const isKycVerified =
      isAdopterNgo ||
      verifiedStatuses.includes(String(app.adopter_kyc_status || '').trim().toLowerCase()) ||
      verifiedStatuses.includes(String(app.adopter_user_status || '').trim().toLowerCase());

    if (normalizedStatus === 'Approved' && !isKycVerified && !isAdminUser) {
      return failure(
        res,
        400,
        'Cannot approve application: Adopter identity verification (CNIC) must be Admin-verified first.'
      );
    }

    // Update adoption_applications strictly for this application_id and pet_id
    await db.query(
      'UPDATE adoption_applications SET status = ?, rejection_reason = ? WHERE application_id = ? AND pet_id = ?',
      [normalizedStatus, normalizedStatus === 'Rejected' ? reason : null, applicationId, app.pet_id]
    );

    // Sync with applications table if exists
    try {
      await db.query(
        'UPDATE applications SET verification_status = ? WHERE user_id = ? AND verification_status LIKE "Pending%"',
        [normalizedStatus, app.adopter_id]
      );
    } catch (_) {}

    // Cross-role notification to Adopter
    try {
      const { sendNotification } = require('../api/notification/notification.service');
      const isFreePet = Number(app.pet_is_free) === 1 || app.pet_is_free === true || Number(app.pet_adoption_fee_pkr || 0) <= 0;
      sendNotification({
        userId: app.adopter_id,
        title: normalizedStatus === 'Approved' ? 'Adoption Application Approved! 🎉' : 'Application Update',
        message: normalizedStatus === 'Approved'
          ? (isFreePet
              ? `Your application to adopt ${app.pet_name} was APPROVED by the owner! You can now proceed to meetup scheduling.`
              : `Your application to adopt ${app.pet_name} was APPROVED by the owner! You can now proceed to payment and meetup scheduling.`)
          : `Your application to adopt ${app.pet_name} was declined: ${reason}`,
        type: 'adoption',
        referenceId: applicationId,
      }).catch(() => {});
    } catch (_) {}

    return success(res, {
      application_id: applicationId,
      status: normalizedStatus,
      rejection_reason: normalizedStatus === 'Rejected' ? reason : null,
      message: `Application ${normalizedStatus.toLowerCase()} successfully`,
    });
  } catch (err) {
    logger.error('Error in POST /api/adoptions/application/:id/review:', err);
    return failure(res, 500, 'Could not review application: ' + err.message);
  }
});

/**
 * POST / PATCH /api/adoptions/application/:id/withdraw
 * Allows an adopter to withdraw/cancel their own Pending adoption application.
 */
async function withdrawAdoptionApplication(req, res) {
  try {
    const applicationId = req.params.id;
    const [rows] = await db.query(
      `SELECT a.*, p.name AS pet_name
       FROM adoption_applications a
       JOIN pets p ON p.pet_id = a.pet_id
       WHERE a.application_id = ?`,
      [applicationId]
    );

    if (!rows.length) {
      return failure(res, 404, 'Application not found');
    }

    const app = rows[0];
    if (String(req.user.id) !== String(app.adopter_id)) {
      return failure(res, 403, 'Only the applicant can withdraw this adoption request.');
    }

    const currentStatus = String(app.status || '').trim().toLowerCase();
    const pendingStatuses = new Set([
      'pending',
      'pending_verification',
      'pending_identity_verification',
      'pending identity verification',
      'pending owner approval',
      'pending donor approval',
    ]);

    if (!pendingStatuses.has(currentStatus)) {
      return failure(res, 400, 'Only pending applications can be withdrawn.');
    }

    await db.query(
      "UPDATE adoption_applications SET status = 'Withdrawn' WHERE application_id = ?",
      [applicationId]
    );

    try {
      await db.query(
        'UPDATE applications SET verification_status = ? WHERE user_id = ? AND verification_status LIKE "Pending%"',
        ['Withdrawn', app.adopter_id]
      );
    } catch (_) {}

    try {
      const { sendNotification } = require('../api/notification/notification.service');
      sendNotification({
        userId: app.donor_id,
        title: 'Application Withdrawn',
        message: `An adopter withdrew their pending application for ${app.pet_name}.`,
        type: 'adoption',
        referenceId: applicationId,
      }).catch(() => {});
    } catch (_) {}

    return success(res, {
      application_id: applicationId,
      status: 'Withdrawn',
      message: 'Application withdrawn successfully',
    });
  } catch (err) {
    logger.error('Error in withdraw adoption application:', err);
    return failure(res, 500, 'Could not withdraw application: ' + err.message);
  }
}

router.post('/application/:id/withdraw', withdrawAdoptionApplication);
router.patch('/application/:id/withdraw', withdrawAdoptionApplication);

/**
 * GET /api/adoptions/for-pet/:pet_id
 * Returns current user's application for the specified pet (if any).
 */
router.get('/for-pet/:pet_id', async (req, res) => {
  try {
    const petId = req.params.pet_id;
    const userId = req.user.id;
    const otherUserId = (
      req.query.other_user_id ||
      req.query.otherUserId ||
      req.query.adopter_id ||
      ''
    ).toString().trim();

    // Resolve pet owner to determine if requester is donor
    const [pets] = await db.query(
      'SELECT pet_id, user_id, donor_id FROM pets WHERE pet_id = ? LIMIT 1',
      [petId]
    );
    const pet = pets[0] || {};
    const petOwnerId = pet.owner_id ?? pet.user_id ?? pet.donor_id;
    const isDonor = String(userId) === String(petOwnerId);

    // Scope strictly to the chat participants:
    // pet_id = ? AND ((adopter_id = ? AND donor_id = ?) OR (adopter_id = ? AND donor_id = ?))
    if (isDonor && !otherUserId) {
      return success(res, null);
    }

    let query = `
      SELECT a.*,
             p.user_id AS pet_user_id, p.donor_id AS pet_donor_id,
             p.status AS pet_status, p.is_adopted AS pet_is_adopted,
             COALESCE(
               p.adopted_by,
               (SELECT ad.adopter_id FROM adoptions ad WHERE ad.pet_id = p.pet_id ORDER BY ad.adoption_id DESC LIMIT 1),
               (SELECT aa.adopter_id FROM adoption_applications aa WHERE aa.pet_id = p.pet_id AND LOWER(aa.status) = 'completed' ORDER BY aa.application_id DESC LIMIT 1)
             ) AS adopted_by_user_id,
             adopter.name AS adopter_name, adopter.email AS adopter_email, adopter.role AS adopter_role,
             adopter.verification_status AS adopter_user_verification_status,
             COALESCE(adopter.trust_status, 'trusted') AS adopter_trust_status,
             COALESCE(adopter.is_adoption_restricted, 0) AS adopter_is_adoption_restricted,
             adopter.trust_flag_reason AS adopter_trust_flag_reason,
             uv.verification_status AS adopter_kyc_status
      FROM adoption_applications a
      JOIN pets p ON p.pet_id = a.pet_id
      JOIN users adopter ON adopter.user_id = a.adopter_id
      LEFT JOIN user_verifications uv ON uv.user_id = a.adopter_id
      WHERE a.pet_id = ?
        AND LOWER(COALESCE(a.status, '')) NOT IN ('withdrawn', 'cancelled')
    `;
    const params = [petId];

    if (otherUserId) {
      query += ' AND ((a.adopter_id = ? AND a.donor_id = ?) OR (a.adopter_id = ? AND a.donor_id = ?))';
      params.push(userId, otherUserId, otherUserId, userId);
    } else {
      query += ' AND a.adopter_id = ?';
      params.push(userId);
    }
    query += ' ORDER BY a.application_id DESC LIMIT 1';

    const [rows] = await db.query(query, params);

    if (!rows.length) {
      return success(res, null);
    }

    const [enrichedApps] = await Promise.all([
      attachAdopterTrustSummaries(db, [rows[0]], 'adopter_id'),
    ]);
    const app = enrichedApps[0];
    const isVerified = isApplicantVerified(
      { role: app.adopter_role, verification_status: app.adopter_user_verification_status },
      { verification_status: app.adopter_kyc_status }
    );
    const normalizedStatus = await normalizeAppStatusIfNeeded(app.application_id, app.status, isVerified);
    const compat = await resolveApplicationCompatibility(app);

    return success(res, {
      ...app,
      ...compat,
      status: normalizedStatus,
      is_kyc_verified: isVerified,
    });
  } catch (err) {
    logger.error('Error in GET /api/adoptions/for-pet/:pet_id:', err);
    return failure(res, 500, 'Could not check application status');
  }
});

module.exports = router;
