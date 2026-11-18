const router = require('express').Router();
const db = require('../../config/database').promise();
const { checkToken } = require('../auth/token_validation');
const { success, failure, isAdmin, fileUrl } = require('../common/response');

router.use(checkToken);

const participant = (req, a, b) =>
  isAdmin(req) || [a, b].map(String).includes(String(req.user.id));
const validContent = (value) =>
  typeof value === 'string' && value.trim().length > 0 && value.length <= 5000;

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
      'SELECT pet_id, name, user_id, donor_id FROM pets WHERE pet_id=?',
      [rawPetId]
    );
    if (pets.length) {
      pet = pets[0];
    }
  }

  if (!pet && rawPetName && String(rawPetName).trim() !== '') {
    const [petsByName] = await db.query(
      `SELECT pet_id, name, user_id, donor_id FROM pets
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
      // Allow the pet owner to reply only if the recipient has already
      // inquired about this listing (message or meetup request).
      const [priorInquiries] = await db.query(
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
      if (!priorInquiries.length && !priorMeetups.length) {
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
  const context = await resolveMessageContext(req, req.body.receiver_id);
  if (context.error) {
    return failure(res, 400, context.error);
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
  return success(res, rows);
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

  return success(res, rows);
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

router.delete('/:message_id', async (req, res) => {
  const row = await ownMessage(req, res);
  if (!row) return;
  await db.query('DELETE FROM Message WHERE message_id=?', [row.message_id]);
  return success(res, { message_id: row.message_id });
});

module.exports = router;
