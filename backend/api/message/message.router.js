const router = require('express').Router();
const db = require('../../config/database').promise();
const { checkToken } = require('../auth/token_validation');
const { success, failure, isAdmin, fileUrl } = require('../common/response');

router.use(checkToken);

const participant = (req, a, b) =>
  isAdmin(req) || [a, b].map(String).includes(String(req.user.id));
const validContent = (value) =>
  typeof value === 'string' && value.trim().length > 0 && value.length <= 5000;

// Rate limiting & spam detection map: userId -> [timestamps]
const recentMessageTimes = new Map();
const lastMessageContent = new Map();

function checkRateAndSpam(userId, content) {
  const now = Date.now();
  const times = recentMessageTimes.get(userId) || [];
  // Keep only timestamps from last 60 seconds
  const windowTimes = times.filter((t) => now - t < 60000);
  if (windowTimes.length >= 30) {
    return 'Too many messages sent. Please slow down and try again shortly.';
  }
  const last = lastMessageContent.get(userId);
  if (last && last.content === content && now - last.time < 2000) {
    return 'Duplicate message detected. Please wait a moment before sending.';
  }
  windowTimes.push(now);
  recentMessageTimes.set(userId, windowTimes);
  lastMessageContent.set(userId, { content, time: now });
  return null;
}

function normalizeParticipantPair(u1, u2) {
  const n1 = Number(u1);
  const n2 = Number(u2);
  if (!Number.isNaN(n1) && !Number.isNaN(n2)) {
    return n1 <= n2 ? [n1, n2] : [n2, n1];
  }
  const s1 = String(u1);
  const s2 = String(u2);
  return s1 <= s2 ? [s1, s2] : [s2, s1];
}

let columnsReadyPromise = null;
async function ensureMessageColumns() {
  if (!columnsReadyPromise) {
    columnsReadyPromise = (async () => {
      const [existing] = await db.query('SHOW COLUMNS FROM Message');
      const names = new Set(existing.map((col) => col.Field));
      const additions = {
        pet_id: 'INT NULL',
        donor_id: 'INT NULL',
        adopter_id: 'INT NULL',
        is_read: 'TINYINT(1) NOT NULL DEFAULT 0',
      };
      for (const [column, definition] of Object.entries(additions)) {
        if (!names.has(column)) {
          try {
            await db.query(`ALTER TABLE Message ADD COLUMN ?? ${definition}`, [
              column,
            ]);
          } catch (err) {
            if (err.code !== 'ER_DUP_FIELDNAME') throw err;
          }
        }
      }
      await db.query(`
        CREATE TABLE IF NOT EXISTS hidden_conversations (
          id INT AUTO_INCREMENT PRIMARY KEY,
          user_id INT NOT NULL,
          other_user_id INT NOT NULL,
          pet_key VARCHAR(255) NOT NULL DEFAULT 'direct',
          is_hidden TINYINT(1) NOT NULL DEFAULT 1,
          deleted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          UNIQUE KEY uniq_user_conv (user_id, other_user_id, pet_key),
          INDEX idx_user_deleted (user_id, deleted_at)
        )
      `);
      try {
        const [hcCols] = await db.query('SHOW COLUMNS FROM hidden_conversations');
        const hcNames = new Set(hcCols.map((c) => c.Field));
        if (!hcNames.has('is_hidden')) {
          await db.query(
            'ALTER TABLE hidden_conversations ADD COLUMN is_hidden TINYINT(1) NOT NULL DEFAULT 1'
          );
        }
      } catch (_) {}
    })().catch((err) => {
      columnsReadyPromise = null;
      throw err;
    });
  }
  return columnsReadyPromise;
}

function normalizeRole(raw) {
  if (raw == null) return null;
  const value = String(raw).trim().toLowerCase();
  if (value === 'donor' || value === 'adopter') return value;
  return null;
}

async function resolveMessageContext(req, receiverId) {
  const senderId = req.user.id;
  let rawPetId = req.body.pet_id;
  const rawPetName = req.body.pet_name || req.body.petName;
  const [userA, userB] = normalizeParticipantPair(senderId, receiverId);

  let pet = null;
  if (rawPetId != null && String(rawPetId).trim() !== '') {
    const [pets] = await db.query(
      'SELECT pet_id, name, user_id, donor_id, adopted_by FROM pets WHERE pet_id=?',
      [rawPetId]
    );
    if (pets.length) {
      pet = pets[0];
    }
  }

  if (!pet && rawPetName && String(rawPetName).trim() !== '') {
    const [petsByName] = await db.query(
      `SELECT pet_id, name, user_id, donor_id, adopted_by FROM pets
       WHERE LOWER(TRIM(name)) = LOWER(TRIM(?))
         AND (donor_id IN (?, ?) OR user_id IN (?, ?))
       ORDER BY pet_id DESC LIMIT 1`,
      [rawPetName, userA, userB, userA, userB]
    );
    if (petsByName.length) {
      pet = petsByName[0];
      rawPetId = pet.pet_id;
    }
  }

  if (pet) {
    const ownerId = pet.donor_id ?? pet.user_id;
    if (!isAdmin(req) && String(ownerId) === String(senderId)) {
      // Allow the pet owner/NGO to message if the recipient is the adopter,
      // has inquired, has a meetup, has an adoption application, or has a return request.
      const isRecordedAdopter =
        pet.adopted_by != null && String(pet.adopted_by) === String(receiverId);
      const [priorInquiries] = isRecordedAdopter
        ? [[{ ok: 1 }]]
        : await db.query(
            `SELECT 1 FROM Message
             WHERE ((sender_id=? AND receiver_id=?) OR (sender_id=? AND receiver_id=?))
               AND (pet_id=? OR pet_id IS NULL)
             LIMIT 1`,
            [receiverId, senderId, senderId, receiverId, pet.pet_id]
          );
      const [priorMeetups] = priorInquiries.length
        ? [[]]
        : await db.query(
            `SELECT 1 FROM MeetupRequest
             WHERE pet_id=? AND donor_id=? AND adopter_id=?
             LIMIT 1`,
            [pet.pet_id, senderId, receiverId]
          );
      let hasAdoptionOrReturn = false;
      if (!priorInquiries.length && !priorMeetups.length) {
        try {
          const [apps] = await db.query(
            `SELECT 1 FROM AdoptionApplication
             WHERE pet_id=? AND adopter_id=? LIMIT 1`,
            [pet.pet_id, receiverId]
          );
          if (apps.length) hasAdoptionOrReturn = true;
        } catch (_) {}
        if (!hasAdoptionOrReturn) {
          try {
            const [returns] = await db.query(
              `SELECT 1 FROM pet_returns
               WHERE pet_id=? AND current_adopter_id=? LIMIT 1`,
              [pet.pet_id, receiverId]
            );
            if (returns.length) hasAdoptionOrReturn = true;
          } catch (_) {}
        }
      }
      if (!priorInquiries.length && !priorMeetups.length && !hasAdoptionOrReturn) {
        return { error: 'Cannot start a chat on your own pet listing' };
      }
      return {
        petId: pet.pet_id,
        donorId: ownerId,
        adopterId: receiverId,
      };
    }

    // Reuse existing conversation context for (user_a, user_b, pet)
    const [existingThread] = await db.query(
      `SELECT pet_id, donor_id, adopter_id FROM Message
       WHERE ((sender_id=? AND receiver_id=?) OR (sender_id=? AND receiver_id=?))
         AND pet_id=?
       ORDER BY message_id DESC LIMIT 1`,
      [userA, userB, userB, userA, pet.pet_id]
    );
    if (existingThread.length) {
      return {
        petId: pet.pet_id,
        donorId: existingThread[0].donor_id ?? ownerId,
        adopterId: existingThread[0].adopter_id ?? (String(ownerId) === String(senderId) ? receiverId : senderId),
      };
    }

    return {
      petId: pet.pet_id,
      donorId: ownerId,
      adopterId: senderId,
    };
  }

  // Carry forward thread context from prior messages or meetup requests for (user_a, user_b).
  const [priorMessages] = await db.query(
    `SELECT pet_id, donor_id, adopter_id FROM Message
     WHERE ((sender_id=? AND receiver_id=?) OR (sender_id=? AND receiver_id=?))
       AND (pet_id IS NOT NULL OR (donor_id IS NOT NULL AND adopter_id IS NOT NULL))
     ORDER BY message_id DESC LIMIT 1`,
    [userA, userB, userB, userA]
  );
  if (priorMessages.length) {
    return {
      petId: priorMessages[0].pet_id ?? null,
      donorId: priorMessages[0].donor_id ?? null,
      adopterId: priorMessages[0].adopter_id ?? null,
    };
  }

  const [meetups] = await db.query(
    `SELECT pet_id, donor_id, adopter_id FROM MeetupRequest
     WHERE ((donor_id=? AND adopter_id=?) OR (donor_id=? AND adopter_id=?))
     ORDER BY meetup_id DESC LIMIT 1`,
    [userA, userB, userB, userA]
  );
  if (meetups.length) {
    return {
      petId: meetups[0].pet_id ?? null,
      donorId: meetups[0].donor_id ?? null,
      adopterId: meetups[0].adopter_id ?? null,
    };
  }

  const bodyDonor = req.body.donor_id;
  const bodyAdopter = req.body.adopter_id;
  const participants = new Set([String(senderId), String(receiverId)]);
  if (
    bodyDonor != null &&
    bodyAdopter != null &&
    participants.has(String(bodyDonor)) &&
    participants.has(String(bodyAdopter)) &&
    String(bodyDonor) !== String(bodyAdopter)
  ) {
    return {
      petId: null,
      donorId: bodyDonor,
      adopterId: bodyAdopter,
    };
  }

  return { petId: null, donorId: null, adopterId: null };
}

async function buildInboxThreads(req, targetUserId, requestedRole = null) {
  await ensureMessageColumns();

  // Heal legacy null-pet messages if a meetup exists for the pair
  try {
    await db.query(`
      UPDATE Message m
      JOIN MeetupRequest mr ON (
        ((mr.donor_id = m.sender_id AND mr.adopter_id = m.receiver_id) OR
         (mr.donor_id = m.receiver_id AND mr.adopter_id = m.sender_id))
      )
      SET m.pet_id = mr.pet_id,
          m.donor_id = COALESCE(m.donor_id, mr.donor_id),
          m.adopter_id = COALESCE(m.adopter_id, mr.adopter_id)
      WHERE m.pet_id IS NULL AND mr.pet_id IS NOT NULL
    `);
  } catch (_) {}

  const [rows] = await db.query(
    `SELECT m.*,
       u.user_id AS other_user_id,
       u.name AS other_name,
       u.email AS other_email,
       u.profile_image AS other_profile_image,
       p.pet_id AS linked_pet_id,
       p.name AS linked_pet_name,
       p.image_url AS linked_pet_image,
       p.status AS linked_pet_status,
       p.is_adopted AS linked_pet_is_adopted,
       COALESCE(
         p.adopted_by,
         (SELECT ad.adopter_id FROM adoptions ad WHERE ad.pet_id = p.pet_id ORDER BY ad.adoption_id DESC LIMIT 1),
         (SELECT a.adopter_id FROM adoption_applications a WHERE a.pet_id = p.pet_id AND LOWER(a.status) = 'completed' ORDER BY a.application_id DESC LIMIT 1)
       ) AS linked_adopted_by_user_id,
       COALESCE(p.donor_id, p.user_id) AS pet_owner_id
     FROM Message m
     JOIN users u ON u.user_id = IF(m.sender_id=?, m.receiver_id, m.sender_id)
     LEFT JOIN pets p ON p.pet_id = m.pet_id
     WHERE m.sender_id=? OR m.receiver_id=?
     ORDER BY m.timestamp DESC, m.message_id DESC`,
    [targetUserId, targetUserId, targetUserId]
  );

  const [meetupRows] = await db.query(
    `SELECT mr.meetup_id, mr.pet_id, mr.donor_id, mr.adopter_id,
       p.name AS pet_name, p.image_url AS pet_image,
       p.status AS pet_status, p.is_adopted AS pet_is_adopted,
       COALESCE(
         p.adopted_by,
         (SELECT ad.adopter_id FROM adoptions ad WHERE ad.pet_id = p.pet_id ORDER BY ad.adoption_id DESC LIMIT 1),
         (SELECT a.adopter_id FROM adoption_applications a WHERE a.pet_id = p.pet_id AND LOWER(a.status) = 'completed' ORDER BY a.application_id DESC LIMIT 1)
       ) AS adopted_by_user_id,
       COALESCE(p.donor_id, p.user_id, mr.donor_id) AS pet_owner_id
     FROM MeetupRequest mr
     LEFT JOIN pets p ON p.pet_id = mr.pet_id
     WHERE mr.donor_id=? OR mr.adopter_id=?
     ORDER BY mr.meetup_id DESC`,
    [targetUserId, targetUserId]
  );

  const meetupByPair = new Map();
  for (const mr of meetupRows) {
    const [uA, uB] = normalizeParticipantPair(mr.donor_id, mr.adopter_id);
    const key = `${uA}:${uB}`;
    if (!meetupByPair.has(key)) {
      meetupByPair.set(key, mr);
    }
  }

  const [hiddenRows] = await db.query(
    `SELECT other_user_id, pet_key, deleted_at FROM hidden_conversations WHERE user_id = ?`,
    [targetUserId]
  );
  const hiddenMap = new Map();
  for (const h of hiddenRows) {
    hiddenMap.set(`${h.other_user_id}:${h.pet_key}`, new Date(h.deleted_at));
  }

  // Group messages into thread buckets by normalized (user_a, user_b, pet)
  const threadBuckets = new Map();
  for (const row of rows) {
    const [userA, userB] = normalizeParticipantPair(row.sender_id, row.receiver_id);
    const pairKey = `${userA}:${userB}`;
    const otherId = String(row.other_user_id);
    const meetup = meetupByPair.get(pairKey);

    let effectivePetId = row.pet_id ?? row.linked_pet_id ?? null;
    let effectivePetName = row.linked_pet_name ?? null;

    if (effectivePetId == null && meetup?.pet_id != null) {
      effectivePetId = meetup.pet_id;
      effectivePetName = effectivePetName ?? meetup.pet_name;
    }

    const normPet =
      effectivePetId != null
        ? `pet:${effectivePetId}`
        : effectivePetName != null && String(effectivePetName).trim() !== ''
          ? `name:${String(effectivePetName).trim().toLowerCase()}`
          : 'direct';

    const hiddenAt = hiddenMap.get(`${otherId}:${normPet}`);
    if (hiddenAt && new Date(row.timestamp) <= hiddenAt) {
      continue;
    }

    const bucketKey = `${pairKey}:${normPet}`;

    if (!threadBuckets.has(bucketKey)) {
      threadBuckets.set(bucketKey, {
        otherId,
        userA,
        userB,
        bucketPetId: effectivePetId ? String(effectivePetId) : null,
        bucketPetName: effectivePetName,
        messages: [],
        meetup,
      });
    }
    threadBuckets.get(bucketKey).messages.push(row);
  }

  const rawThreads = [];
  for (const bucket of threadBuckets.values()) {
    // Messages were fetched DESC, so index 0 is newest and last index is earliest.
    const latest = bucket.messages[0];
    const earliest = bucket.messages[bucket.messages.length - 1];

    const withPet = bucket.messages.find((m) => m.linked_pet_id != null);
    const withExplicitRoles = bucket.messages.find(
      (m) => m.donor_id != null && m.adopter_id != null
    );

    const petId =
      withPet?.linked_pet_id ??
      (bucket.bucketPetId ? Number(bucket.bucketPetId) : null) ??
      bucket.meetup?.pet_id ??
      null;
    const petName =
      withPet?.linked_pet_name ??
      bucket.bucketPetName ??
      bucket.meetup?.pet_name ??
      null;
    const rawPetImage =
      withPet?.linked_pet_image ?? bucket.meetup?.pet_image ?? null;
    const petStatus =
      withPet?.linked_pet_status ?? bucket.meetup?.pet_status ?? null;
    const petIsAdopted =
      withPet?.linked_pet_is_adopted ?? bucket.meetup?.pet_is_adopted ?? null;
    const adoptedByUserId =
      withPet?.linked_adopted_by_user_id ?? bucket.meetup?.adopted_by_user_id ?? null;

    let donorId =
      withPet?.pet_owner_id ??
      withExplicitRoles?.donor_id ??
      bucket.meetup?.pet_owner_id ??
      bucket.meetup?.donor_id ??
      null;
    let adopterId =
      withExplicitRoles?.adopter_id ?? bucket.meetup?.adopter_id ?? null;

    if (donorId != null && adopterId == null) {
      adopterId =
        String(donorId) === String(targetUserId)
          ? bucket.otherId
          : targetUserId;
    }

    if (donorId == null || adopterId == null) {
      adopterId = earliest.sender_id;
      donorId = earliest.receiver_id;
    }

    const threadRole =
      String(donorId) === String(targetUserId) ? 'donor' : 'adopter';

    if (requestedRole === 'donor' && String(donorId) !== String(targetUserId)) {
      continue;
    }
    if (
      requestedRole === 'adopter' &&
      (String(adopterId) !== String(targetUserId) ||
        String(donorId) === String(targetUserId))
    ) {
      continue;
    }

    const unreadCount = bucket.messages.reduce(
      (acc, m) =>
        String(m.receiver_id) === String(targetUserId) && !m.is_read
          ? acc + 1
          : acc,
      0
    );

    rawThreads.push({
      user_id: latest.other_user_id,
      name: latest.other_name,
      email: latest.other_email ?? latest.other_name,
      profile_image: latest.other_profile_image,
      last_message: latest.content,
      message_time: latest.timestamp,
      verified: false,
      pet_id: petId,
      pet_name: petName,
      pet_image: rawPetImage ? fileUrl(req, rawPetImage) : null,
      pet_status: petStatus,
      is_adopted: petIsAdopted === 1 || petIsAdopted === true || String(petStatus || '').toLowerCase() === 'adopted',
      adopted_by_user_id: adoptedByUserId != null ? String(adoptedByUserId) : null,
      adopted_by: adoptedByUserId != null ? String(adoptedByUserId) : null,
      donor_id: donorId,
      adopter_id: adopterId,
      role: threadRole,
      unread_count: unreadCount,
    });
  }

  // Unified deduplication pass: strictly ONE thread per (other_user, pet)
  const dedupedThreads = new Map();
  for (const t of rawThreads) {
    const userKey = String(t.user_id);
    const petKey =
      t.pet_id != null
        ? `id:${t.pet_id}`
        : t.pet_name != null && String(t.pet_name).trim() !== ''
          ? `name:${String(t.pet_name).trim().toLowerCase()}`
          : 'direct';
    const key = `${userKey}:${petKey}`;

    if (!dedupedThreads.has(key)) {
      dedupedThreads.set(key, t);
    } else {
      const existing = dedupedThreads.get(key);
      const existingDate = new Date(existing.message_time);
      const newDate = new Date(t.message_time);
      if (newDate > existingDate) {
        existing.last_message = t.last_message;
        existing.message_time = t.message_time;
      }
      existing.unread_count = (existing.unread_count || 0) + (t.unread_count || 0);
      if (!existing.pet_id && t.pet_id) existing.pet_id = t.pet_id;
      if (!existing.pet_name && t.pet_name) existing.pet_name = t.pet_name;
      if (!existing.pet_image && t.pet_image) existing.pet_image = t.pet_image;
      if (!existing.pet_status && t.pet_status) existing.pet_status = t.pet_status;
      if (!existing.is_adopted && t.is_adopted) existing.is_adopted = t.is_adopted;
      if (!existing.adopted_by_user_id && t.adopted_by_user_id) existing.adopted_by_user_id = t.adopted_by_user_id;
      if (!existing.adopted_by && t.adopted_by) existing.adopted_by = t.adopted_by;
      if (!existing.donor_id && t.donor_id) existing.donor_id = t.donor_id;
      if (!existing.adopter_id && t.adopter_id) existing.adopter_id = t.adopter_id;
    }
  }

  const threads = Array.from(dedupedThreads.values());
  threads.sort((a, b) => new Date(b.message_time) - new Date(a.message_time));
  return threads;
}

router.post('/', async (req, res) => {
  await ensureMessageColumns();
  if (
    req.body.sender_id != null &&
    String(req.body.sender_id) !== String(req.user.id)
  ) {
    return failure(res, 403, 'You cannot send a message as another user');
  }
  if (!validContent(req.body.content)) {
    return failure(res, 400, 'Enter a message of 1 to 5000 characters');
  }

  // Rate & spam protection
  const spamErr = checkRateAndSpam(req.user.id, req.body.content.trim());
  if (spamErr) {
    return failure(res, 429, spamErr);
  }

  // Scam / Block check
  const [blockRows] = await db.query(
    'SELECT 1 FROM user_blocks WHERE (blocker_id = ? AND blocked_id = ?) OR (blocker_id = ? AND blocked_id = ?) LIMIT 1',
    [req.user.id, req.body.receiver_id, req.body.receiver_id, req.user.id]
  );
  if (blockRows.length) {
    return failure(res, 403, 'Communication between these accounts is restricted.');
  }

  const context = await resolveMessageContext(req, req.body.receiver_id);
  if (context.error) {
    return failure(res, 400, context.error);
  }
  if (context.petId != null) {
    const [adoptedPets] = await db.query(
      `SELECT p.pet_id, p.user_id, p.donor_id, p.status, p.is_adopted, p.adopted_by,
              COALESCE(
                p.adopted_by,
                (SELECT ad.adopter_id FROM adoptions ad WHERE ad.pet_id = p.pet_id ORDER BY ad.adoption_id DESC LIMIT 1),
                (SELECT a.adopter_id FROM adoption_applications a WHERE a.pet_id = p.pet_id AND LOWER(a.status) = 'completed' ORDER BY a.application_id DESC LIMIT 1),
                (SELECT m.adopter_id FROM MeetupRequest m WHERE m.pet_id = p.pet_id AND LOWER(m.status) IN ('completed', 'adopted') ORDER BY m.meetup_id DESC LIMIT 1)
              ) AS adopted_by_user_id
       FROM pets p WHERE p.pet_id = ? LIMIT 1`,
      [context.petId]
    );
    if (adoptedPets.length) {
      const ap = adoptedPets[0];
      const isPetAdopted =
        Boolean(ap.is_adopted) ||
        String(ap.status || '').trim().toLowerCase() === 'adopted';
      if (isPetAdopted) {
        const ownerId = ap.donor_id ?? ap.user_id;
        const winnerId = ap.adopted_by_user_id ?? ap.adopted_by ?? null;
        const senderStr = String(req.user.id);
        const receiverStr = String(req.body.receiver_id);
        const isWinningPair =
          ownerId != null &&
          winnerId != null &&
          ((senderStr === String(ownerId) && receiverStr === String(winnerId)) ||
            (senderStr === String(winnerId) && receiverStr === String(ownerId)));
        if (!isWinningPair) {
          return failure(
            res,
            403,
            'This pet has already been adopted and messaging is closed.'
          );
        }
      }
    }
  }
  const [users] = await db.query('SELECT user_id FROM users WHERE user_id=?', [
    req.body.receiver_id,
  ]);
  if (!users.length) return failure(res, 404, 'Recipient not found');
  if (String(req.user.id) === String(req.body.receiver_id)) {
    return failure(res, 400, 'Choose another recipient');
  }
  const [result] = await db.query(
    `INSERT INTO Message (sender_id, receiver_id, content, timestamp, pet_id, donor_id, adopter_id, is_read)
     VALUES (?, ?, ?, NOW(), ?, ?, ?, 0)`,
    [
      req.user.id,
      req.body.receiver_id,
      req.body.content.trim(),
      context.petId,
      context.donorId,
      context.adopterId,
    ]
  );

  // Unhide the conversation for the sender by removing any hidden_conversations row
  try {
    const senderPetKey = context.petId != null ? `pet:${context.petId}` : 'direct';
    await db.query(
      'DELETE FROM hidden_conversations WHERE user_id = ? AND other_user_id = ? AND (pet_key = ? OR pet_key = ?)',
      [req.user.id, req.body.receiver_id, senderPetKey, 'direct']
    );
  } catch (_) {}

  // Dispatch cross-role chat notification safely
  try {
    const { sendNotification } = require('../notification/notification.service');
    const [senderRows] = await db.query('SELECT name FROM users WHERE user_id = ?', [req.user.id]);
    const senderName = senderRows[0]?.name || 'Someone';
    const previewText = req.body.content.trim().slice(0, 100);
    const targetRole = (context.donorId && String(context.donorId) === String(req.body.receiver_id))
      ? 'donor'
      : (context.adopterId && String(context.adopterId) === String(req.body.receiver_id))
        ? 'adopter'
        : (String(req.user.role || '').toLowerCase() === 'donor' ? 'adopter' : 'donor');

    sendNotification({
      userId: req.body.receiver_id,
      targetRole: targetRole,
      title: `New Message from ${senderName}`,
      message: previewText,
      type: 'MESSAGE',
      referenceId: context.petId || result.insertId || req.user.id,
      data: {
        conversation_id: `${req.user.id}_${context.petId || ''}`,
        sender_id: req.user.id,
        pet_id: context.petId || null,
        sender_name: senderName
      }
    }).catch(() => {});
  } catch (_) {}

  const [rows] = await db.query('SELECT * FROM Message WHERE message_id=?', [
    result.insertId,
  ]);
  return success(res, rows[0]);
});

async function handleMarkRead(req, res) {
  await ensureMessageColumns();
  const otherUserId = req.body.sender_id ?? req.body.other_user_id;
  if (otherUserId == null || String(otherUserId).trim() === '') {
    return failure(res, 400, 'sender_id is required');
  }
  const petId =
    req.body.pet_id != null && String(req.body.pet_id).trim() !== ''
      ? req.body.pet_id
      : null;

  const [result] = await db.query(
    `UPDATE Message
     SET is_read = 1
     WHERE receiver_id = ? AND sender_id = ? AND is_read = 0
       AND (? IS NULL OR pet_id = ? OR (pet_id IS NULL AND NOT EXISTS (
         SELECT 1 FROM (
           SELECT m2.pet_id FROM Message m2
           WHERE ((m2.sender_id=? AND m2.receiver_id=?) OR (m2.sender_id=? AND m2.receiver_id=?))
             AND m2.pet_id IS NOT NULL AND m2.pet_id <> ?
         ) AS conflict_pets
       )))`,
    [
      req.user.id,
      otherUserId,
      petId,
      petId,
      req.user.id,
      otherUserId,
      otherUserId,
      req.user.id,
      petId,
    ]
  );
  return success(res, { updated: result.affectedRows || 0 });
}

router.post('/read', handleMarkRead);
router.patch('/read', handleMarkRead);

router.get('/', async (req, res) => {
  await ensureMessageColumns();
  const [rows] = await db.query(
    'SELECT * FROM Message' +
      (isAdmin(req) ? '' : ' WHERE sender_id=? OR receiver_id=?') +
      ' ORDER BY timestamp,message_id',
    isAdmin(req) ? [] : [req.user.id, req.user.id]
  );
  return success(res, visibleRows);
});

router.get('/user/:user_id', async (req, res) => {
  if (!isAdmin(req) && String(req.user.id) !== req.params.user_id) {
    return failure(res, 403, 'This inbox is private');
  }
  const requestedRole = normalizeRole(req.query.role ?? req.query.mode);
  const threads = await buildInboxThreads(req, req.params.user_id, requestedRole);
  return success(res, threads);
});

router.get('/unread/:user_id', async (req, res) => {
  if (!isAdmin(req) && String(req.user.id) !== req.params.user_id) {
    return failure(res, 403, 'This inbox is private');
  }
  const requestedRole = normalizeRole(req.query.role ?? req.query.mode);
  const threads = await buildInboxThreads(req, req.params.user_id, requestedRole);
  const totalUnread = threads.reduce((sum, t) => sum + (t.unread_count || 0), 0);
  const unreadThreads = threads.filter((t) => (t.unread_count || 0) > 0).length;
  return success(res, {
    total_unread: totalUnread,
    unread_threads: unreadThreads,
    role: requestedRole,
  });
});

router.get('/between/:sender_id/:receiver_id', async (req, res) => {
  await ensureMessageColumns();
  const { sender_id: a, receiver_id: b } = req.params;
  if (!participant(req, a, b)) {
    return failure(res, 403, 'This conversation is private');
  }
  const petId =
    req.query.pet_id != null && String(req.query.pet_id).trim() !== ''
      ? req.query.pet_id
      : null;

  const [uA, uB] = normalizeParticipantPair(a, b);

  // If petId is provided, also check if there are legacy null-pet messages for this pair
  // that belong to this pet (e.g. if a meetup exists for this pet)
  const [meetups] = await db.query(
    `SELECT pet_id FROM MeetupRequest
     WHERE ((donor_id=? AND adopter_id=?) OR (donor_id=? AND adopter_id=?))
     ORDER BY meetup_id DESC LIMIT 1`,
    [uA, uB, uB, uA]
  );
  const meetupPetId = meetups.length ? String(meetups[0].pet_id) : null;
  const isMeetupPet = petId != null && meetupPetId === String(petId);

  const [rows] = await db.query(
    `SELECT * FROM Message
     WHERE ((sender_id=? AND receiver_id=?) OR (sender_id=? AND receiver_id=?))
       AND (
         ? IS NULL 
         OR pet_id = ? 
         OR (? = 1 AND pet_id IS NULL)
         OR (pet_id IS NULL AND NOT EXISTS (
           SELECT 1 FROM Message m2
           WHERE ((m2.sender_id=? AND m2.receiver_id=?) OR (m2.sender_id=? AND m2.receiver_id=?))
             AND m2.pet_id IS NOT NULL AND m2.pet_id <> ?
         ))
       )
     ORDER BY timestamp, message_id`,
    [uA, uB, uB, uA, petId, petId, isMeetupPet ? 1 : 0, uA, uB, uB, uA, petId]
  );

  let visibleRows = rows;
  if ([a, b].map(String).includes(String(req.user.id))) {
    const otherUserId = String(req.user.id) === String(a) ? b : a;
    const normPet =
      petId != null && String(petId).trim() !== ''
        ? `pet:${String(petId).trim()}`
        : 'direct';
    const [hiddenRows] = await db.query(
      `SELECT deleted_at FROM hidden_conversations
       WHERE user_id = ? AND other_user_id = ? AND pet_key = ?
       LIMIT 1`,
      [req.user.id, otherUserId, normPet]
    );
    if (hiddenRows.length) {
      const hiddenAt = new Date(hiddenRows[0].deleted_at);
      visibleRows = rows.filter((r) => new Date(r.timestamp) > hiddenAt);
    }
  }

  const shouldMarkRead =
    req.query.mark_read !== 'false' &&
    [a, b].map(String).includes(String(req.user.id));
  if (shouldMarkRead) {
    const otherUserId = String(req.user.id) === String(a) ? b : a;
    await db.query(
      `UPDATE Message
       SET is_read = 1
       WHERE receiver_id=? AND sender_id=? AND is_read=0
         AND (
           ? IS NULL 
           OR pet_id = ? 
           OR (? = 1 AND pet_id IS NULL)
           OR (pet_id IS NULL AND NOT EXISTS (
             SELECT 1 FROM (
               SELECT m2.pet_id FROM Message m2
               WHERE ((m2.sender_id=? AND m2.receiver_id=?) OR (m2.sender_id=? AND m2.receiver_id=?))
                 AND m2.pet_id IS NOT NULL AND m2.pet_id <> ?
             ) AS conflict_pets
           ))
         )`,
      [req.user.id, otherUserId, petId, petId, isMeetupPet ? 1 : 0, uA, uB, uB, uA, petId]
    );
  }

  return success(res, visibleRows);
});

async function ownMessage(req, res) {
  const [rows] = await db.query('SELECT * FROM Message WHERE message_id=?', [
    req.params.message_id || req.body.message_id,
  ]);
  if (!rows.length) {
    failure(res, 404, 'Message not found');
    return null;
  }
  if (!isAdmin(req) && String(rows[0].sender_id) !== String(req.user.id)) {
    failure(res, 403, 'You can only change your own messages');
    return null;
  }
  return rows[0];
}

router.patch('/', async (req, res) => {
  const row = await ownMessage(req, res);
  if (!row) return;
  if (!validContent(req.body.content)) {
    return failure(res, 400, 'Enter a message of 1 to 5000 characters');
  }
  await db.query('UPDATE Message SET content=? WHERE message_id=?', [
    req.body.content.trim(),
    row.message_id,
  ]);
  return success(res, { ...row, content: req.body.content.trim() });
});

function parseConversationTarget(req) {
  let otherUserId =
    req.body?.other_user_id ??
    req.body?.otherUserId ??
    req.query?.other_user_id ??
    req.query?.otherUserId;
  let petId =
    req.body?.pet_id ??
    req.body?.petId ??
    req.query?.pet_id ??
    req.query?.petId ??
    null;
  let petName =
    req.body?.pet_name ??
    req.body?.petName ??
    req.query?.pet_name ??
    req.query?.petName ??
    null;

  const rawId = req.params?.conversationId;
  if (rawId && !otherUserId) {
    if (rawId.includes(':')) {
      const [u, ...rest] = rawId.split(':');
      otherUserId = u;
      const p = rest.join(':');
      if (p.startsWith('pet:')) petId = p.slice(4);
      else if (p.startsWith('name:')) petName = p.slice(5);
    } else if (rawId.includes('_')) {
      const [u, p] = rawId.split('_');
      otherUserId = u;
      if (p && p !== 'direct') petId = p;
    } else {
      otherUserId = rawId;
    }
  }

  const normPet =
    petId != null && String(petId).trim() !== ''
      ? `pet:${String(petId).trim()}`
      : petName != null && String(petName).trim() !== ''
        ? `name:${String(petName).trim().toLowerCase()}`
        : 'direct';

  return { otherUserId, normPet };
}

async function handleDeleteConversation(req, res) {
  await ensureMessageColumns();
  const { otherUserId, normPet } = parseConversationTarget(req);
  if (!otherUserId || String(otherUserId).trim() === '') {
    return failure(res, 400, 'other_user_id is required');
  }

  // Active-Chat Guard: block hiding when an active adoption application or meetup exists
  const scopedPetId = normPet.startsWith('pet:') ? normPet.slice(4) : null;
  try {
    const appParams = [req.user.id, otherUserId, otherUserId, req.user.id];
    let appSql = `SELECT application_id FROM adoption_applications
      WHERE ((adopter_id = ? AND donor_id = ?) OR (adopter_id = ? AND donor_id = ?))
        AND LOWER(COALESCE(status, '')) IN ('pending', 'approved')`;
    if (scopedPetId) {
      appSql += ' AND pet_id = ?';
      appParams.push(scopedPetId);
    }
    appSql += ' LIMIT 1';
    const [activeApps] = await db.query(appSql, appParams);
    if (activeApps.length) {
      return failure(
        res,
        409,
        'Cannot hide this conversation while an active adoption application is pending or approved.'
      );
    }

    const meetupParams = [req.user.id, otherUserId, otherUserId, req.user.id];
    let meetupSql = `SELECT meetup_id FROM meetuprequest
      WHERE ((adopter_id = ? AND donor_id = ?) OR (adopter_id = ? AND donor_id = ?))
        AND LOWER(COALESCE(status, '')) IN ('proposed', 'scheduled', 'reschedule_requested')`;
    if (scopedPetId) {
      meetupSql += ' AND pet_id = ?';
      meetupParams.push(scopedPetId);
    }
    meetupSql += ' LIMIT 1';
    const [activeMeetups] = await db.query(meetupSql, meetupParams);
    if (activeMeetups.length) {
      return failure(
        res,
        409,
        'Cannot hide this conversation while an active meetup is scheduled or proposed.'
      );
    }
  } catch (_) {}

  await db.query(
    `INSERT INTO hidden_conversations (user_id, other_user_id, pet_key, is_hidden, deleted_at)
     VALUES (?, ?, ?, 1, NOW())
     ON DUPLICATE KEY UPDATE is_hidden = 1, deleted_at = NOW()`,
    [req.user.id, otherUserId, normPet]
  );
  return success(res, {
    success: true,
    other_user_id: otherUserId,
    pet_key: normPet,
  });
}

async function handleUnhideConversation(req, res) {
  await ensureMessageColumns();
  const { otherUserId, normPet } = parseConversationTarget(req);
  if (!otherUserId || String(otherUserId).trim() === '') {
    return failure(res, 400, 'other_user_id is required');
  }
  if (normPet === 'direct') {
    await db.query(
      'DELETE FROM hidden_conversations WHERE user_id = ? AND other_user_id = ?',
      [req.user.id, otherUserId]
    );
  } else {
    await db.query(
      'DELETE FROM hidden_conversations WHERE user_id = ? AND other_user_id = ? AND (pet_key = ? OR pet_key = ?)',
      [req.user.id, otherUserId, normPet, 'direct']
    );
  }
  return success(res, {
    success: true,
    other_user_id: otherUserId,
    pet_key: normPet,
  });
}

router.delete('/conversations/:conversationId', handleDeleteConversation);
router.delete('/conversations', handleDeleteConversation);
router.post('/conversations/unhide', handleUnhideConversation);
router.post('/unhide', handleUnhideConversation);

router.delete('/:message_id', async (req, res) => {
  const row = await ownMessage(req, res);
  if (!row) return;
  await db.query('DELETE FROM Message WHERE message_id=?', [row.message_id]);
  return success(res, { message_id: row.message_id });
});

// STEP 1: Pet-Scoped In-App Chat Initiation (Supports both Adopters and Donors/NGOs)
async function handleInitiateChat(req, res) {
  await ensureMessageColumns();
  const petId = req.body.petId || req.body.pet_id;
  if (!petId) {
    return failure(res, 400, 'petId is required');
  }
  const [pets] = await db.query(
    `SELECT p.pet_id, p.name, p.user_id, p.donor_id, p.adopted_by, p.image_url, p.status, p.is_adopted,
            COALESCE(
              p.adopted_by,
              (SELECT ad.adopter_id FROM adoptions ad WHERE ad.pet_id = p.pet_id ORDER BY ad.adoption_id DESC LIMIT 1),
              (SELECT a.adopter_id FROM adoption_applications a WHERE a.pet_id = p.pet_id AND LOWER(a.status) = 'completed' ORDER BY a.application_id DESC LIMIT 1)
            ) AS adopted_by_user_id
     FROM pets p WHERE p.pet_id=?`,
    [petId]
  );
  if (!pets.length) {
    return failure(res, 404, 'Pet not found');
  }
  const pet = pets[0];
  const donorId = pet.owner_id ?? pet.user_id ?? pet.donor_id;
  const requestedTargetId =
    req.body.adopterId ||
    req.body.adopter_id ||
    req.body.otherUserId ||
    req.body.other_user_id ||
    req.body.receiverId ||
    req.body.receiver_id ||
    null;

  let adopterId = req.user.id;
  if (String(donorId) === String(req.user.id)) {
    adopterId = requestedTargetId || pet.adopted_by || null;
    if (!adopterId) {
      try {
        const [apps] = await db.query(
          `SELECT adopter_id FROM AdoptionApplication
           WHERE pet_id = ? ORDER BY application_id DESC LIMIT 1`,
          [pet.pet_id]
        );
        if (apps.length) adopterId = apps[0].adopter_id;
      } catch (_) {}
    }
    if (!adopterId) {
      try {
        const [meetups] = await db.query(
          `SELECT adopter_id FROM MeetupRequest
           WHERE pet_id = ? AND donor_id = ? ORDER BY meetup_id DESC LIMIT 1`,
          [pet.pet_id, donorId]
        );
        if (meetups.length) adopterId = meetups[0].adopter_id;
      } catch (_) {}
    }
    if (!adopterId || String(adopterId) === String(donorId)) {
      return failure(res, 400, 'Cannot start a chat on your own pet listing');
    }
  }

  const otherUserId = String(req.user.id) === String(donorId) ? adopterId : donorId;

  // Check if either participant has blocked the other
  const [blockRows] = await db.query(
    'SELECT 1 FROM user_blocks WHERE (blocker_id = ? AND blocked_id = ?) OR (blocker_id = ? AND blocked_id = ?) LIMIT 1',
    [adopterId, donorId, donorId, adopterId]
  );
  if (blockRows.length) {
    return failure(res, 403, 'Communication between these accounts is restricted.');
  }

  // Re-activate / un-hide for req.user.id by removing any matching hidden_conversations row
  const petKey = `pet:${pet.pet_id}`;
  await db.query(
    `DELETE FROM hidden_conversations
     WHERE user_id = ? AND other_user_id = ? AND (pet_key = ? OR pet_key = 'direct')`,
    [req.user.id, otherUserId, petKey]
  );

  const [hiddenRows] = await db.query(
    `SELECT deleted_at FROM hidden_conversations
     WHERE user_id = ? AND other_user_id = ? AND pet_key = ? LIMIT 1`,
    [req.user.id, otherUserId, petKey]
  );
  const hiddenAt = hiddenRows.length ? new Date(hiddenRows[0].deleted_at) : null;

  // Check if an active conversation / thread already exists for (pet_id, adopter_id, donor_id)
  const [existingMessages] = await db.query(
    `SELECT message_id, content, timestamp FROM Message
     WHERE pet_id = ? AND ((sender_id = ? AND receiver_id = ?) OR (sender_id = ? AND receiver_id = ?))
     ORDER BY message_id DESC LIMIT 1`,
    [pet.pet_id, adopterId, donorId, donorId, adopterId]
  );
  const visibleExisting = hiddenAt
    ? existingMessages.filter((m) => new Date(m.timestamp) > hiddenAt)
    : existingMessages;

  // Return public non-sensitive info (NEVER expose phone, CNIC, or private address)
  const [donorUsers] = await db.query(
    'SELECT user_id, name, email, profile_image, role FROM users WHERE user_id = ?',
    [donorId]
  );
  const donor = donorUsers[0] || {};
  const [otherUsers] = await db.query(
    'SELECT user_id, name, email, profile_image, role FROM users WHERE user_id = ?',
    [otherUserId]
  );
  const otherUser = otherUsers[0] || {};

  const adoptedByUserId = pet.adopted_by_user_id != null ? String(pet.adopted_by_user_id) : (pet.adopted_by != null ? String(pet.adopted_by) : null);

  return success(res, {
    pet_id: pet.pet_id,
    petId: pet.pet_id,
    pet_name: pet.name,
    petName: pet.name,
    pet_image: pet.image_url ? fileUrl(req, pet.image_url) : null,
    petImage: pet.image_url ? fileUrl(req, pet.image_url) : null,
    pet_status: pet.status,
    petStatus: pet.status,
    is_adopted: pet.is_adopted === 1 || pet.is_adopted === true || String(pet.status || '').toLowerCase() === 'adopted',
    adopted_by_user_id: adoptedByUserId,
    adoptedByUserId: adoptedByUserId,
    adopted_by: adoptedByUserId,
    donor_id: donorId,
    donorId: donorId,
    adopter_id: adopterId,
    adopterId: adopterId,
    other_user_id: otherUserId,
    otherUserId: otherUserId,
    other_name: otherUser.name || 'User',
    other_email: otherUser.email || '',
    other_profile_image: otherUser.profile_image ? fileUrl(req, otherUser.profile_image) : null,
    donor_name: donor.name || 'Pet Owner',
    donorName: donor.name || 'Pet Owner',
    donor_email: donor.email || '',
    donorEmail: donor.email || '',
    donor_profile_image: donor.profile_image ? fileUrl(req, donor.profile_image) : null,
    donorProfileImage: donor.profile_image ? fileUrl(req, donor.profile_image) : null,
    has_existing: visibleExisting.length > 0,
    last_message: visibleExisting[0]?.content || null,
  });
}

router.post('/initiate', handleInitiateChat);
router.post('/start', handleInitiateChat);
router.post('/conversations', handleInitiateChat);

// STEP 2: Scam Prevention - Report & Block User Actions
router.post('/report', async (req, res) => {
  const reportedUserId = req.body.reported_user_id || req.body.reportedUserId;
  const reason = (req.body.reason || '').trim();
  const details = (req.body.details || '').trim();
  const petId = req.body.pet_id || req.body.petId || null;

  if (!reportedUserId) {
    return failure(res, 400, 'reported_user_id is required');
  }
  if (!reason || reason.length > 255) {
    return failure(res, 400, 'Please provide a valid reason (up to 255 characters)');
  }
  if (String(reportedUserId) === String(req.user.id)) {
    return failure(res, 400, 'You cannot report yourself');
  }

  const [result] = await db.query(
    'INSERT INTO user_reports (reporter_id, reported_user_id, reason, details, pet_id) VALUES (?, ?, ?, ?, ?)',
    [req.user.id, reportedUserId, reason, details, petId]
  );

  try {
    const { notifyAdmins } = require('../notification/notification.service');
    notifyAdmins({
      title: 'User Report Submitted',
      message: `User #${req.user.id} reported User #${reportedUserId} for: ${reason}`,
      type: 'support',
      referenceId: result.insertId,
    }).catch(() => {});
  } catch (_) {}

  return success(res, { report_id: result.insertId, message: 'Report submitted successfully. PetMatch AI administrators will review it.' });
});

router.post('/block', async (req, res) => {
  const blockedUserId = req.body.blocked_user_id || req.body.blockedUserId;
  if (!blockedUserId) {
    return failure(res, 400, 'blocked_user_id is required');
  }
  if (String(blockedUserId) === String(req.user.id)) {
    return failure(res, 400, 'You cannot block yourself');
  }
  await db.query(
    'INSERT IGNORE INTO user_blocks (blocker_id, blocked_id) VALUES (?, ?)',
    [req.user.id, blockedUserId]
  );
  return success(res, { message: 'User blocked successfully' });
});

router.delete('/block/:id', async (req, res) => {
  await db.query(
    'DELETE FROM user_blocks WHERE blocker_id = ? AND blocked_id = ?',
    [req.user.id, req.params.id]
  );
  return success(res, { message: 'User unblocked successfully' });
});

router.get('/blocks', async (req, res) => {
  const [rows] = await db.query(
    'SELECT blocked_id, created_at FROM user_blocks WHERE blocker_id = ?',
    [req.user.id]
  );
  return success(res, visibleRows);
});

module.exports = router;
