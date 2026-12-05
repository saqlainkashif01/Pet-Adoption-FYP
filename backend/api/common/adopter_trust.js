const VERIFIED_VALUES = new Set(['verified', 'approved', 'valid', 'done']);

/**
 * Derive whether an adopter/user account is identity-verified.
 */
function isUserVerified(userRow = {}) {
  if (userRow.is_verified === true || userRow.is_verified === 1) return true;
  if (userRow.is_kyc_verified === true || userRow.is_kyc_verified === 1) return true;
  const roleLower = String(userRow.role || userRow.adopter_role || '').trim().toLowerCase();
  if (roleLower === 'ngo') return true;
  const userVer = String(
    userRow.verification_status ||
      userRow.adopter_user_verification_status ||
      userRow.adopter_verification_status ||
      ''
  )
    .trim()
    .toLowerCase();
  if (VERIFIED_VALUES.has(userVer)) return true;
  const uvVer = String(
    userRow.kyc_status || userRow.adopter_kyc_status || ''
  )
    .trim()
    .toLowerCase();
  return VERIFIED_VALUES.has(uvVer);
}

/**
 * Compute Adopter Track-Record Tier and stats summary.
 *
 * Tiers:
 * - 'restricted_30d'  if max_overdue_days >= 30
 * - 'less_trusted_7d' if max_overdue_days >= 7 or trust_status === 'less_trusted' (or restricted)
 * - 'proven_adopter'  if completed_adoptions_count >= 1 and is_verified
 * - 'verified_new'    if is_verified and completed_adoptions_count === 0
 * - 'unverified'      otherwise
 */
function computeAdopterTrustSummary(userRow = {}, stats = {}) {
  const completedAdoptionsCount = Math.max(
    0,
    Number(stats.completed_adoptions_count ?? userRow.completed_adoptions_count ?? 0) || 0
  );
  const onTimeCheckinsCount = Math.max(
    0,
    Number(stats.on_time_checkins_count ?? userRow.on_time_checkins_count ?? 0) || 0
  );
  const maxOverdueDays = Math.max(
    0,
    Number(stats.max_overdue_days ?? userRow.max_overdue_days ?? 0) || 0
  );

  const trustStatusLower = String(
    userRow.trust_status ?? userRow.adopter_trust_status ?? ''
  )
    .trim()
    .toLowerCase();
  const isRestrictedFlag =
    Boolean(userRow.is_adoption_restricted) ||
    Boolean(userRow.adopter_is_adoption_restricted);
  const isVerified = isUserVerified(userRow);

  let trustTier = 'unverified';
  if (maxOverdueDays >= 30) {
    trustTier = 'restricted_30d';
  } else if (
    maxOverdueDays >= 7 ||
    trustStatusLower === 'less_trusted' ||
    isRestrictedFlag
  ) {
    trustTier = 'less_trusted_7d';
  } else if (completedAdoptionsCount >= 1 && isVerified) {
    trustTier = 'proven_adopter';
  } else if (isVerified && completedAdoptionsCount === 0) {
    trustTier = 'verified_new';
  }

  return {
    trust_tier: trustTier,
    completed_adoptions_count: completedAdoptionsCount,
    on_time_checkins_count: onTimeCheckinsCount,
    max_overdue_days: maxOverdueDays,
  };
}

/**
 * Batch-fetch adoption & check-in stats for a list of user IDs.
 * Returns a Map<string, { completed_adoptions_count, on_time_checkins_count, max_overdue_days }>.
 */
async function fetchAdopterTrustStatsMap(dbPromise, userIds) {
  const uniqueIds = Array.from(
    new Set(
      (userIds || [])
        .filter((id) => id !== null && id !== undefined && String(id).trim() !== '')
        .map((id) => Number(id))
        .filter((id) => Number.isFinite(id) && id > 0)
    )
  );

  const statsMap = new Map();
  if (!uniqueIds.length) return statsMap;

  for (const id of uniqueIds) {
    statsMap.set(String(id), {
      completed_adoptions_count: 0,
      on_time_checkins_count: 0,
      max_overdue_days: 0,
    });
  }

  // 1. Completed adoptions count (distinct pets across completed adoption_applications & meetuprequest)
  try {
    const [completedRows] = await dbPromise.query(
      `SELECT adopter_id, COUNT(DISTINCT pet_id) AS completed_adoptions_count
       FROM (
         SELECT adopter_id, pet_id
         FROM adoption_applications
         WHERE adopter_id IN (?) AND LOWER(status) = 'completed'
         UNION
         SELECT adopter_id, pet_id
         FROM meetuprequest
         WHERE adopter_id IN (?) AND LOWER(status) IN ('completed', 'adopted')
       ) completed_union
       GROUP BY adopter_id`,
      [uniqueIds, uniqueIds]
    );
    for (const row of completedRows) {
      const key = String(row.adopter_id);
      const entry = statsMap.get(key);
      if (entry) {
        entry.completed_adoptions_count = Number(row.completed_adoptions_count) || 0;
      }
    }
  } catch (_) {
    // Fallback if one of the tables does not exist yet
  }

  // 2. Check-in timeliness & max overdue days across incomplete check-ins
  try {
    const [checkupRows] = await dbPromise.query(
      `SELECT adopter_id,
              SUM(CASE WHEN LOWER(status) IN ('submitted', 'verified') THEN 1 ELSE 0 END) AS on_time_checkins_count,
              MAX(
                CASE
                  WHEN LOWER(status) NOT IN ('submitted', 'verified')
                  THEN GREATEST(0, DATEDIFF(NOW(), due_date))
                  ELSE 0
                END
              ) AS max_overdue_days
       FROM adoption_checkups
       WHERE adopter_id IN (?)
       GROUP BY adopter_id`,
      [uniqueIds]
    );
    for (const row of checkupRows) {
      const key = String(row.adopter_id);
      const entry = statsMap.get(key);
      if (entry) {
        entry.on_time_checkins_count = Number(row.on_time_checkins_count) || 0;
        entry.max_overdue_days = Math.max(0, Number(row.max_overdue_days) || 0);
      }
    }
  } catch (_) {
    // Fallback if adoption_checkups table does not exist yet
  }

  return statsMap;
}

/**
 * Enrich an array of rows with trust_tier, completed_adoptions_count, on_time_checkins_count, max_overdue_days.
 */
async function attachAdopterTrustSummaries(dbPromise, rows, idField = 'user_id') {
  if (!Array.isArray(rows) || !rows.length) return rows;
  const ids = rows.map((r) => r?.[idField]);
  const statsMap = await fetchAdopterTrustStatsMap(dbPromise, ids);
  return rows.map((row) => {
    const key = String(row?.[idField] ?? '');
    const stats = statsMap.get(key) || {};
    const summary = computeAdopterTrustSummary(row, stats);
    return {
      ...row,
      ...summary,
    };
  });
}

module.exports = {
  isUserVerified,
  computeAdopterTrustSummary,
  fetchAdopterTrustStatsMap,
  attachAdopterTrustSummaries,
};
