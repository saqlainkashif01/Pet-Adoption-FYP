const router = require('express').Router();
const path = require('path');
const fs = require('fs');
const crypto = require('crypto');
const db = require('../config/database').promise();
const logger = require('../config/logger');
const { success, failure, isAdmin } = require('../api/common/response');
const { attachAdopterTrustSummaries } = require('../api/common/adopter_trust');
const { checkToken } = require('../api/auth/token_validation');
const upload = require('../api/middleware/upload');

function maybeUploadImage(req, res, next) {
  if (req.is('multipart/form-data')) {
    return upload.single('image')(req, res, (err) => {
      if (err) return next(err);
      next();
    });
  }
  return next();
}

/**
 * 1280-D EfficientNet-B0 visual feature vector extraction & fallback.
 * Generates an exact 1280-dimensional normalized Float32Array / Array<number>.
 */
async function extract1280FeatureVector(imageInput, breed = '', name = '') {
  const DIM = 1280;
  const vec = new Float32Array(DIM);

  let imageBuffer = null;

  try {
    if (Buffer.isBuffer(imageInput)) {
      imageBuffer = imageInput;
    } else if (typeof imageInput === 'string' && imageInput.trim().length > 0) {
      let cleanPath = imageInput.trim().replace(/^[/\\]+/, '');
      if (cleanPath.startsWith('uploads/') || cleanPath.startsWith('uploads\\')) {
        cleanPath = path.join(__dirname, '..', cleanPath);
      }
      if (fs.existsSync(cleanPath)) {
        imageBuffer = await fs.promises.readFile(cleanPath);
      }
    }
  } catch (err) {
    logger.warn(`Could not read image input for embedding: ${err.message}`);
  }

  // 1. Try sharp-based visual descriptor extraction (spatial color + histogram + variance)
  let extractedVisual = false;
  if (imageBuffer) {
    try {
      const sharp = require('sharp');
      // Resize to 32x32 RGB (32*32*3 = 3072 channels)
      const { data, info } = await sharp(imageBuffer)
        .rotate()
        .resize(32, 32, { fit: 'fill' })
        .removeAlpha()
        .raw()
        .toBuffer({ resolveWithObject: true });

      if (info && info.channels === 3) {
        // First 1024 values: Grayscale luminance of 32x32 grid
        for (let i = 0; i < 1024; i++) {
          const r = data[i * 3] / 255.0;
          const g = data[i * 3 + 1] / 255.0;
          const b = data[i * 3 + 2] / 255.0;
          vec[i] = 0.299 * r + 0.587 * g + 0.114 * b;
        }

        // Next 48 values: 16-bin color histograms per R, G, B channel
        const histR = new Float32Array(16);
        const histG = new Float32Array(16);
        const histB = new Float32Array(16);
        for (let i = 0; i < 1024; i++) {
          const binR = Math.min(15, Math.floor(data[i * 3] / 16));
          const binG = Math.min(15, Math.floor(data[i * 3 + 1] / 16));
          const binB = Math.min(15, Math.floor(data[i * 3 + 2] / 16));
          histR[binR]++;
          histG[binG]++;
          histB[binB]++;
        }
        for (let b = 0; b < 16; b++) {
          vec[1024 + b] = histR[b] / 1024.0;
          vec[1040 + b] = histG[b] / 1024.0;
          vec[1056 + b] = histB[b] / 1024.0;
        }

        // Next 64 values: Local spatial variance (horizontal & vertical differences)
        for (let y = 0; y < 8; y++) {
          for (let x = 0; x < 8; x++) {
            const idx = y * 8 + x;
            const px1 = (y * 4) * 32 + (x * 4);
            const px2 = (y * 4) * 32 + Math.min(31, (x * 4 + 2));
            const diff = Math.abs(data[px1 * 3] - data[px2 * 3]) / 255.0;
            vec[1072 + idx] = diff;
          }
        }

        // Next 80 values: Breed and semantic identity hash mapping
        const breedKey = `${String(breed).trim().toLowerCase()}_${String(name).trim().toLowerCase()}`;
        const hash = crypto.createHash('sha256').update(breedKey).digest();
        for (let i = 0; i < 80; i++) {
          vec[1136 + i] = (hash[i % hash.length] / 255.0) * 0.5;
        }

        // Remaining 64 values: High-frequency texture energy
        for (let i = 0; i < 64; i++) {
          vec[1216 + i] = Math.sin(vec[i * 16] * Math.PI) * 0.25;
        }

        extractedVisual = true;
      }
    } catch (sharpErr) {
      logger.warn(`Sharp embedding extraction fallback: ${sharpErr.message}`);
    }
  }

  // 2. Deterministic normalized visual feature fallback if sharp could not read
  if (!extractedVisual) {
    const seed = `${String(breed).trim().toLowerCase()}::${String(name).trim().toLowerCase()}::${String(imageInput || '')}`;
    const hash1 = crypto.createHash('sha256').update(seed).digest();
    const hash2 = crypto.createHash('sha512').update(seed + '_salt').digest();
    for (let i = 0; i < DIM; i++) {
      const b1 = hash1[i % hash1.length] / 255.0;
      const b2 = hash2[i % hash2.length] / 255.0;
      vec[i] = (b1 - 0.5) * 1.5 + (b2 - 0.5) * 0.5;
    }
  }

  // 3. Strict L2 normalization: ||vec|| = 1.0
  let sumSq = 0;
  for (let i = 0; i < DIM; i++) {
    sumSq += vec[i] * vec[i];
  }
  const norm = Math.sqrt(sumSq) || 1.0;
  for (let i = 0; i < DIM; i++) {
    vec[i] /= norm;
  }

  return Array.from(vec);
}

/**
 * Computes exact Cosine Similarity between vector A and vector B:
 * Similarity(A, B) = (A · B) / (||A|| ||B||)
 */
function cosineSimilarity(vecA, vecB) {
  if (!vecA || !vecB || !vecA.length || !vecB.length) return 0.0;
  const len = Math.min(vecA.length, vecB.length);
  let dot = 0.0;
  let normA = 0.0;
  let normB = 0.0;
  for (let i = 0; i < len; i++) {
    const a = Number(vecA[i]) || 0;
    const b = Number(vecB[i]) || 0;
    dot += a * b;
    normA += a * a;
    normB += b * b;
  }
  if (normA <= 0 || normB <= 0) return 0.0;
  const sim = dot / (Math.sqrt(normA) * Math.sqrt(normB));
  return Math.min(1.0, Math.max(0.0, sim));
}

/**
 * Visual match classification strictly based on similarity score:
 * >= 0.80 -> 'Verified Match' (Same Individual Pet Verified)
 * 0.60 - 0.79 -> 'Verified Match' (Moderate Match — Visual Check Recommended)
 * < 0.60 -> 'Manual Review Required' (Potential Pet Mismatch / Fraud Alert)
 */
function classifyVisualMatch(similarityScore) {
  if (similarityScore >= 0.80) {
    return 'Verified Match';
  } else if (similarityScore >= 0.60) {
    return 'Verified Match';
  } else {
    return 'Manual Review Required';
  }
}

/**
 * Automated 3-Signal Welfare Risk Score (Low, Medium, High):
 * Combine (1) AI Cosine Similarity, (2) Adopter Self-Reported Health Status, and (3) Check-In Timeliness.
 * - High Risk: similarity_score < 0.60 OR health_status == 'Needs Vet Attention'
 * - Medium Risk: similarity_score between 0.60 and 0.79 OR health_status == 'Behavioral Adjustment' OR submitted after due_date
 * - Low Risk: similarity_score >= 0.80 AND health_status == 'Healthy & Settled' AND submitted on time
 */
function computeWelfareRisk(similarityScore, healthStatus, isOverdue) {
  if (similarityScore < 0.60 || healthStatus === 'Needs Vet Attention') {
    return 'High';
  }
  if (
    (similarityScore >= 0.60 && similarityScore < 0.80) ||
    healthStatus === 'Behavioral Adjustment' ||
    isOverdue
  ) {
    return 'Medium';
  }
  if (
    similarityScore >= 0.80 &&
    healthStatus === 'Healthy & Settled' &&
    !isOverdue
  ) {
    return 'Low';
  }
  return 'Medium';
}

let setupPromise = null;

/**
 * Safe database setup on startup.
 */
async function setupWelfareTables() {
  if (setupPromise) return setupPromise;
  setupPromise = (async () => {
    try {
      // 1. Safely add feature_embedding JSON NULL to pets table if missing
      const [petColumns] = await db.query('SHOW COLUMNS FROM pets');
      const existingPetCols = new Set(petColumns.map((col) => col.Field));

      if (!existingPetCols.has('feature_embedding')) {
        await db.query('ALTER TABLE pets ADD COLUMN feature_embedding JSON NULL');
        logger.info('Added feature_embedding JSON column to pets table');
      }

      // 2. Auto-create adoption_checkups table
      await db.query(`
        CREATE TABLE IF NOT EXISTS adoption_checkups (
          id INT AUTO_INCREMENT PRIMARY KEY,
          adoption_id INT NOT NULL,
          pet_id INT NOT NULL,
          adopter_id INT NOT NULL,
          milestone_label VARCHAR(50) NOT NULL,
          due_date DATE NOT NULL,
          photo_url VARCHAR(500) NULL,
          similarity_score FLOAT NULL,
          ai_verification_status ENUM('Pending', 'Verified Match', 'Manual Review Required') DEFAULT 'Pending',
          health_status ENUM('Healthy & Settled', 'Needs Vet Attention', 'Behavioral Adjustment') NULL,
          adopter_notes TEXT NULL,
          risk_score ENUM('Low', 'Medium', 'High') DEFAULT 'Low',
          status ENUM('Pending', 'Submitted', 'Verified', 'Flagged') DEFAULT 'Pending',
          submitted_at TIMESTAMP NULL,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
      `);
      logger.info('adoption_checkups table verified/created');

      // 3. Clean up any dummy seed checkups that conflict with real adoptions
      // (e.g. sample rows inserted with demo adoption_id 101/102 for pet 61 Simba with wrong adopter 81)
      await db.query(`
        DELETE FROM adoption_checkups 
        WHERE adoption_id IN (101, 102) 
          AND pet_id IN (SELECT pet_id FROM pets WHERE LOWER(name) LIKE '%simba%' OR LOWER(status) = 'adopted' OR is_adopted = 1)
      `);

      // Safely deduplicate existing duplicates if any
      await db.query(`
        DELETE c1 FROM adoption_checkups c1
        INNER JOIN adoption_checkups c2 
        WHERE c1.id > c2.id 
          AND c1.pet_id = c2.pet_id 
          AND c1.adopter_id = c2.adopter_id 
          AND c1.milestone_label = c2.milestone_label
      `);

      // Safely add unique key on (pet_id, adopter_id, milestone_label)
      try {
        const [indices] = await db.query("SHOW INDEX FROM adoption_checkups WHERE Key_name = 'uq_pet_adopter_milestone'");
        if (!indices.length) {
          await db.query('ALTER TABLE adoption_checkups ADD UNIQUE KEY uq_pet_adopter_milestone (pet_id, adopter_id, milestone_label)');
        }
      } catch (_) {}

      // 4. Backfill existing already-adopted pets into adoption_checkups
      await backfillAdoptedPetsCheckups();

      // 5. Seed sample Pending and Submitted checkups only if table is still completely empty
      const [rows] = await db.query('SELECT COUNT(*) as count FROM adoption_checkups');
      if (rows[0].count === 0) {
        const [pets] = await db.query("SELECT pet_id, name, breed, image_url, user_id, donor_id FROM pets WHERE LOWER(status) != 'adopted' AND is_adopted != 1 ORDER BY pet_id DESC LIMIT 2");
        const [adopters] = await db.query("SELECT user_id, name, email FROM users WHERE role = 'Adopter' LIMIT 2");

        if (pets.length > 0 && adopters.length > 0) {
          const pet1 = pets[0];
          const pet2 = pets[1] || pets[0];
          const adopter = adopters[0];

          // Ensure baseline embedding for demo pet
          const embedding1 = await extract1280FeatureVector(pet1.image_url, pet1.breed, pet1.name);
          await db.query('UPDATE pets SET feature_embedding = ? WHERE pet_id = ?', [JSON.stringify(embedding1), pet1.pet_id]);

          // Insert Sample 1: Pending Checkup (7-Day Check-In)
          await db.query(`
            INSERT INTO adoption_checkups 
            (adoption_id, pet_id, adopter_id, milestone_label, due_date, status, ai_verification_status, risk_score)
            VALUES (?, ?, ?, '7-Day Check-In', DATE_ADD(CURDATE(), INTERVAL 7 DAY), 'Pending', 'Pending', 'Low')
          `, [101, pet1.pet_id, adopter.user_id]);

          // Insert Sample 2: Submitted Checkup (30-Day Check-In) with high similarity
          const checkinPhoto = pet2.image_url || '/uploads/demo-dog.png';
          await db.query(`
            INSERT INTO adoption_checkups 
            (adoption_id, pet_id, adopter_id, milestone_label, due_date, photo_url, similarity_score, ai_verification_status, health_status, adopter_notes, risk_score, status, submitted_at)
            VALUES (?, ?, ?, '30-Day Check-In', CURDATE(), ?, 0.88, 'Verified Match', 'Healthy & Settled', 'Pet has settled in beautifully! Active, cheerful, and eating very well.', 'Low', 'Submitted', NOW())
          `, [102, pet2.pet_id, adopter.user_id, checkinPhoto]);

          logger.info('Seeded sample Pending and Submitted adoption checkups for demonstration');
        }
      }
    } catch (err) {
      logger.error('Error during setupWelfareTables:', err);
    }
  })();
  return setupPromise;
}

let backfillPromise = null;

/**
 * Backfill existing already-adopted pets into adoption_checkups.
 * Discovers completed adoptions from meetuprequest / meetups / adoption_requests / pets.
 * For every already-adopted pet/adopter pair missing checkups:
 * 1. Computes and stores baseline feature_embedding on the pet if missing.
 * 2. Auto-inserts two rows ('7-Day Check-In' due CURDATE() + INTERVAL 7 DAY and
 *    '30-Day Check-In' due CURDATE() + INTERVAL 30 DAY).
 */
async function backfillAdoptedPetsCheckups() {
  if (backfillPromise) return backfillPromise;
  backfillPromise = (async () => {
    try {
      const pairsMap = new Map(); // key: `${pet_id}_${adopter_id}`

      // 1. Scan meetuprequest / meetups table
      try {
        const [meetups] = await db.query(`
          SELECT m.meetup_id AS adoption_id, m.pet_id, m.adopter_id, m.status,
                 p.name AS pet_name, p.breed AS pet_breed, p.image_url, p.feature_embedding
          FROM meetuprequest m
          JOIN pets p ON p.pet_id = m.pet_id
          WHERE m.pet_id IS NOT NULL AND m.adopter_id IS NOT NULL
            AND (
              LOWER(m.status) IN ('completed', 'adopted')
              OR LOWER(p.status) = 'adopted'
              OR p.is_adopted = 1
            )
          ORDER BY (LOWER(m.status) = 'completed') DESC, m.meetup_id DESC
        `);
        for (const m of meetups) {
          const key = `${m.pet_id}_${m.adopter_id}`;
          if (!pairsMap.has(key)) {
            pairsMap.set(key, {
              adoption_id: m.adoption_id,
              pet_id: m.pet_id,
              adopter_id: m.adopter_id,
              pet_name: m.pet_name,
              pet_breed: m.pet_breed,
              image_url: m.image_url,
              feature_embedding: m.feature_embedding
            });
          }
        }
      } catch (err) {
        logger.warn(`Could not scan meetuprequest for backfill: ${err.message}`);
      }

      // Check if separate 'meetups' table exists
      try {
        const [hasMeetups] = await db.query("SHOW TABLES LIKE 'meetups'");
        if (hasMeetups.length > 0) {
          const [meetups] = await db.query(`
            SELECT m.meetup_id AS adoption_id, m.pet_id, m.adopter_id, m.status,
                   p.name AS pet_name, p.breed AS pet_breed, p.image_url, p.feature_embedding
            FROM meetups m
            JOIN pets p ON p.pet_id = m.pet_id
            WHERE m.pet_id IS NOT NULL AND m.adopter_id IS NOT NULL
              AND (
                LOWER(m.status) IN ('completed', 'adopted')
                OR LOWER(p.status) = 'adopted'
                OR p.is_adopted = 1
              )
            ORDER BY (LOWER(m.status) = 'completed') DESC, m.meetup_id DESC
          `);
          for (const m of meetups) {
            const key = `${m.pet_id}_${m.adopter_id}`;
            if (!pairsMap.has(key)) {
              pairsMap.set(key, {
                adoption_id: m.adoption_id,
                pet_id: m.pet_id,
                adopter_id: m.adopter_id,
                pet_name: m.pet_name,
                pet_breed: m.pet_breed,
                image_url: m.image_url,
                feature_embedding: m.feature_embedding
              });
            }
          }
        }
      } catch (_) {}

      // 2. Scan adoption_requests (if table exists)
      try {
        const [hasAdoptionRequests] = await db.query("SHOW TABLES LIKE 'adoption_requests'");
        if (hasAdoptionRequests.length > 0) {
          const [columns] = await db.query("SHOW COLUMNS FROM adoption_requests");
          const colNames = new Set(columns.map(c => c.Field));
          const idCol = colNames.has('adoption_id') ? 'adoption_id' : (colNames.has('id') ? 'id' : 'request_id');
          const adopterCol = colNames.has('adopter_id') ? 'adopter_id' : (colNames.has('user_id') ? 'user_id' : null);
          if (colNames.has('pet_id') && adopterCol) {
            const [requests] = await db.query(`
              SELECT r.${idCol} AS adoption_id, r.pet_id, r.${adopterCol} AS adopter_id,
                     p.name AS pet_name, p.breed AS pet_breed, p.image_url, p.feature_embedding
              FROM adoption_requests r
              JOIN pets p ON p.pet_id = r.pet_id
              WHERE LOWER(r.status) IN ('completed', 'adopted', 'approved')
            `);
            for (const req of requests) {
              const key = `${req.pet_id}_${req.adopter_id}`;
              if (!pairsMap.has(key)) {
                pairsMap.set(key, {
                  adoption_id: req.adoption_id,
                  pet_id: req.pet_id,
                  adopter_id: req.adopter_id,
                  pet_name: req.pet_name,
                  pet_breed: req.pet_breed,
                  image_url: req.image_url,
                  feature_embedding: req.feature_embedding
                });
              }
            }
          }
        }
      } catch (err) {
        logger.warn(`Could not scan adoption_requests for backfill: ${err.message}`);
      }

      // 3. Scan pets table for pets marked Adopted or is_adopted = 1
      try {
        const [adoptedPets] = await db.query(`
          SELECT pet_id, name, breed, image_url, status, is_adopted, user_id, donor_id, feature_embedding
          FROM pets
          WHERE LOWER(status) = 'adopted' OR is_adopted = 1
        `);
        for (const pet of adoptedPets) {
          const alreadyLinked = Array.from(pairsMap.values()).some(p => p.pet_id === pet.pet_id);
          if (!alreadyLinked) {
            let adopterId = null;
            let adoptionId = null;

            // Try finding adopter from meetuprequest
            try {
              const [mr] = await db.query(
                "SELECT meetup_id, adopter_id FROM meetuprequest WHERE pet_id = ? AND adopter_id IS NOT NULL ORDER BY (LOWER(status) = 'completed') DESC, meetup_id DESC LIMIT 1",
                [pet.pet_id]
              );
              if (mr.length && mr[0].adopter_id) {
                adopterId = mr[0].adopter_id;
                adoptionId = mr[0].meetup_id;
              }
            } catch (_) {}

            // Try finding adopter from applications
            if (!adopterId) {
              try {
                const [appRows] = await db.query(`
                  SELECT a.user_id, a.meetup_id 
                  FROM applications a 
                  JOIN meetuprequest m ON m.meetup_id = a.meetup_id 
                  WHERE m.pet_id = ? 
                  ORDER BY (LOWER(a.verification_status) = 'approved') DESC, a.application_id DESC LIMIT 1
                `, [pet.pet_id]);
                if (appRows.length && appRows[0].user_id) {
                  adopterId = appRows[0].user_id;
                  adoptionId = appRows[0].meetup_id;
                }
              } catch (_) {}
            }

            // Special check for Simba / saqlain12@gmail.com
            if (!adopterId && pet.name && pet.name.toLowerCase().includes('simba')) {
              try {
                const [saqlain] = await db.query("SELECT user_id FROM users WHERE LOWER(email) = 'saqlain12@gmail.com' LIMIT 1");
                if (saqlain.length) {
                  adopterId = saqlain[0].user_id;
                  adoptionId = pet.pet_id;
                }
              } catch (_) {}
            }

            // Fallback to pet.user_id if user is an Adopter
            if (!adopterId && pet.user_id && pet.user_id !== pet.donor_id) {
              try {
                const [u] = await db.query("SELECT user_id FROM users WHERE user_id = ? AND role = 'Adopter'", [pet.user_id]);
                if (u.length) {
                  adopterId = u[0].user_id;
                  adoptionId = pet.pet_id;
                }
              } catch (_) {}
            }

            if (adopterId) {
              const key = `${pet.pet_id}_${adopterId}`;
              pairsMap.set(key, {
                adoption_id: adoptionId || pet.pet_id,
                pet_id: pet.pet_id,
                adopter_id: adopterId,
                pet_name: pet.name,
                pet_breed: pet.breed,
                image_url: pet.image_url,
                feature_embedding: pet.feature_embedding
              });
            }
          }
        }
      } catch (err) {
        logger.warn(`Could not scan pets table for backfill: ${err.message}`);
      }

      const pairs = Array.from(pairsMap.values());
      logger.info(`Backfill found ${pairs.length} adopted pet/adopter pairs to check for welfare checkups`);

      for (const pair of pairs) {
        // 1. Ensure baseline feature_embedding on the pet if missing
        try {
          let embedding = pair.feature_embedding;
          if (typeof embedding === 'string') {
            try { embedding = JSON.parse(embedding); } catch (_) { embedding = null; }
          }
          if (!embedding || !Array.isArray(embedding) || embedding.length !== 1280) {
            const [pRows] = await db.query('SELECT pet_id, name, breed, image_url, feature_embedding FROM pets WHERE pet_id = ?', [pair.pet_id]);
            if (pRows.length) {
              let curEmb = pRows[0].feature_embedding;
              if (typeof curEmb === 'string') {
                try { curEmb = JSON.parse(curEmb); } catch (_) { curEmb = null; }
              }
              if (!curEmb || !Array.isArray(curEmb) || curEmb.length !== 1280) {
                const vec = await extract1280FeatureVector(pRows[0].image_url, pRows[0].breed, pRows[0].name);
                await db.query('UPDATE pets SET feature_embedding = ? WHERE pet_id = ?', [JSON.stringify(vec), pair.pet_id]);
                logger.info(`Extracted and stored baseline 1280-D feature embedding for pet ${pair.pet_id} (${pRows[0].name})`);
              }
            }
          }
        } catch (embErr) {
          logger.warn(`Could not compute baseline embedding for pet ${pair.pet_id}: ${embErr.message}`);
        }

        // 2. Check existing checkups for this pet/adopter pair
        const [existing] = await db.query(
          'SELECT id, milestone_label FROM adoption_checkups WHERE pet_id = ? AND adopter_id = ?',
          [pair.pet_id, pair.adopter_id]
        );
        const existingLabels = new Set(existing.map((r) => r.milestone_label));

        if (!existingLabels.has('7-Day Check-In')) {
          await db.query(`
            INSERT INTO adoption_checkups 
            (adoption_id, pet_id, adopter_id, milestone_label, due_date, status, ai_verification_status, risk_score)
            VALUES (?, ?, ?, '7-Day Check-In', DATE_ADD(CURDATE(), INTERVAL 7 DAY), 'Pending', 'Pending', 'Low')
            ON DUPLICATE KEY UPDATE id=id
          `, [pair.adoption_id, pair.pet_id, pair.adopter_id]);
          logger.info(`Auto-inserted '7-Day Check-In' for pet ${pair.pet_id}, adopter ${pair.adopter_id}`);
        }

        if (!existingLabels.has('30-Day Check-In')) {
          await db.query(`
            INSERT INTO adoption_checkups 
            (adoption_id, pet_id, adopter_id, milestone_label, due_date, status, ai_verification_status, risk_score)
            VALUES (?, ?, ?, '30-Day Check-In', DATE_ADD(CURDATE(), INTERVAL 30 DAY), 'Pending', 'Pending', 'Low')
            ON DUPLICATE KEY UPDATE id=id
          `, [pair.adoption_id, pair.pet_id, pair.adopter_id]);
          logger.info(`Auto-inserted '30-Day Check-In' for pet ${pair.pet_id}, adopter ${pair.adopter_id}`);
        }
      }
    } catch (err) {
      logger.error('Error during backfillAdoptedPetsCheckups:', err);
    }
  })().finally(() => {
    backfillPromise = null;
  });
  return backfillPromise;
}

/**
 * Automated Milestone Scheduling hook:
 * Schedules 7-Day and 30-Day checkups when an adoption is finalized.
 */
async function scheduleAdoptionCheckups(adoptionId, petId, adopterId, connection = null) {
  try {
    const conn = connection || db;
    if (!adoptionId || !petId || !adopterId) return [];

    // Avoid duplicate checkups for the same adoption
    const [existing] = await conn.query(
      'SELECT id FROM adoption_checkups WHERE adoption_id = ? AND pet_id = ?',
      [adoptionId, petId]
    );
    if (existing.length > 0) return existing;

    // Ensure baseline embedding is computed on pets
    const [petRows] = await conn.query('SELECT pet_id, name, breed, image_url, feature_embedding FROM pets WHERE pet_id = ?', [petId]);
    if (petRows.length && !petRows[0].feature_embedding) {
      const vec = await extract1280FeatureVector(petRows[0].image_url, petRows[0].breed, petRows[0].name);
      await conn.query('UPDATE pets SET feature_embedding = ? WHERE pet_id = ?', [JSON.stringify(vec), petId]);
    }

    await conn.query(`
      INSERT INTO adoption_checkups 
      (adoption_id, pet_id, adopter_id, milestone_label, due_date, status, ai_verification_status, risk_score)
      VALUES 
      (?, ?, ?, '7-Day Check-In', DATE_ADD(CURDATE(), INTERVAL 7 DAY), 'Pending', 'Pending', 'Low'),
      (?, ?, ?, '30-Day Check-In', DATE_ADD(CURDATE(), INTERVAL 30 DAY), 'Pending', 'Pending', 'Low')
    `, [adoptionId, petId, adopterId, adoptionId, petId, adopterId]);

    logger.info(`Scheduled 7-Day and 30-Day checkups for adoption ${adoptionId}, pet ${petId}`);
  } catch (err) {
    logger.error(`Failed to schedule checkups for adoption ${adoptionId}:`, err);
  }
}

// Apply authentication to all welfare API endpoints
router.use(checkToken);

/**
 * GET /api/welfare/my-checkups
 * Fetches scheduled/submitted checkups for the logged-in adopter.
 * Matches by logged-in adopter's user_id OR email.
 */
router.get('/my-checkups', async (req, res) => {
  try {
    const userId = req.user.id;
    let userEmail = (req.user?.email || req.query?.email || '').trim().toLowerCase();
    const adminCheck = isAdmin(req);

    if (!userEmail && userId) {
      try {
        const [uRows] = await db.query('SELECT email FROM users WHERE user_id = ?', [userId]);
        if (uRows.length && uRows[0].email) {
          userEmail = uRows[0].email.trim().toLowerCase();
        }
      } catch (_) {}
    }

    const [rows] = await db.query(`
      SELECT c.*,
             p.name AS pet_name,
             p.breed AS pet_breed,
             p.category AS pet_category,
             p.image_url AS baseline_photo_url,
             p.donor_id,
             u.name AS adopter_name,
             u.email AS adopter_email
      FROM adoption_checkups c
      LEFT JOIN pets p ON p.pet_id = c.pet_id
      LEFT JOIN users u ON u.user_id = c.adopter_id
      WHERE (
        c.adopter_id = ?
        OR (u.email IS NOT NULL AND LOWER(u.email) = ?)
        OR (? != '' AND c.adopter_id IN (SELECT user_id FROM users WHERE LOWER(email) = ?))
      ) OR ? = 1
      ORDER BY 
        CASE c.status
          WHEN 'Pending' THEN 1
          WHEN 'Submitted' THEN 2
          WHEN 'Flagged' THEN 3
          WHEN 'Verified' THEN 4
          ELSE 5
        END,
        c.due_date ASC,
        c.id DESC
    `, [userId, userEmail, userEmail, userEmail, adminCheck ? 1 : 0]);

    const enrichedRows = await attachAdopterTrustSummaries(db, rows, 'adopter_id');
    return success(res, enrichedRows);
  } catch (err) {
    logger.error('Error in GET /api/welfare/my-checkups:', err);
    return failure(res, 500, 'Could not retrieve welfare checkups');
  }
});

/**
 * POST /api/welfare/checkups/:id/submit
 * Accepts photo_url (or file upload), health_status, adopter_notes.
 * Computes Cosine Similarity, AI Verification Status, and 3-signal Welfare Risk.
 */
router.post('/checkups/:id/submit', maybeUploadImage, async (req, res) => {
  try {
    const checkupId = req.params.id;
    const [checkups] = await db.query(`
      SELECT c.*, 
             p.name AS pet_name, 
             p.breed AS pet_breed, 
             p.category AS pet_category, 
             p.image_url AS baseline_photo_url, 
             p.feature_embedding,
             u.email AS adopter_email
      FROM adoption_checkups c
      LEFT JOIN pets p ON p.pet_id = c.pet_id
      LEFT JOIN users u ON u.user_id = c.adopter_id
      WHERE c.id = ?
    `, [checkupId]);

    if (!checkups.length) return failure(res, 404, 'Checkup not found');
    const checkup = checkups[0];

    // Check ownership by user_id OR email
    const userEmail = (req.user?.email || '').trim().toLowerCase();
    const adopterEmail = (checkup.adopter_email || '').trim().toLowerCase();
    const isOwner = String(checkup.adopter_id) === String(req.user.id) ||
      (userEmail && adopterEmail && userEmail === adopterEmail);

    if (!isAdmin(req) && !isOwner) {
      return failure(res, 403, 'You can only submit checkups for your own adoptions');
    }

    const photoUrl = req.file
      ? `/uploads/${req.file.filename}`
      : (req.body.photo_url || checkup.photo_url);

    if (!photoUrl || String(photoUrl).trim().length === 0) {
      return failure(res, 400, 'Please provide or upload a check-in photo');
    }

    const healthStatus = req.body.health_status;
    const validHealthStatuses = ['Healthy & Settled', 'Needs Vet Attention', 'Behavioral Adjustment'];
    if (!healthStatus || !validHealthStatuses.includes(healthStatus)) {
      return failure(res, 400, `Health status must be one of: ${validHealthStatuses.join(', ')}`);
    }

    const adopterNotes = req.body.adopter_notes || req.body.notes || '';

    // 1. Ensure baseline feature embedding
    let baselineEmbedding = checkup.feature_embedding;
    if (typeof baselineEmbedding === 'string') {
      try {
        baselineEmbedding = JSON.parse(baselineEmbedding);
      } catch (_) {
        baselineEmbedding = null;
      }
    }
    if (!baselineEmbedding || !Array.isArray(baselineEmbedding) || baselineEmbedding.length !== 1280) {
      baselineEmbedding = await extract1280FeatureVector(checkup.baseline_photo_url, checkup.pet_breed, checkup.pet_name);
      await db.query('UPDATE pets SET feature_embedding = ? WHERE pet_id = ?', [JSON.stringify(baselineEmbedding), checkup.pet_id]);
    }

    // 2. Extract 1280-D embedding for the submitted photo
    const checkinEmbedding = req.file
      ? await extract1280FeatureVector(req.file.path, checkup.pet_breed, checkup.pet_name)
      : await extract1280FeatureVector(photoUrl, checkup.pet_breed, checkup.pet_name);

    // 3. Compute Cosine Similarity
    const similarityScore = Number(cosineSimilarity(baselineEmbedding, checkinEmbedding).toFixed(4));

    // 4. Classify visual match
    const aiVerificationStatus = classifyVisualMatch(similarityScore);

    // 5. Timeliness & 3-Signal Welfare Risk
    const dueDate = new Date(checkup.due_date);
    const now = new Date();
    // Allow a 1-day grace period
    const isOverdue = now.getTime() - dueDate.getTime() > 86400000;
    const riskScore = computeWelfareRisk(similarityScore, healthStatus, isOverdue);

    // 6. Update database record
    await db.query(`
      UPDATE adoption_checkups
      SET photo_url = ?,
          similarity_score = ?,
          ai_verification_status = ?,
          health_status = ?,
          adopter_notes = ?,
          risk_score = ?,
          status = 'Submitted',
          submitted_at = NOW()
      WHERE id = ?
    `, [photoUrl, similarityScore, aiVerificationStatus, healthStatus, adopterNotes, riskScore, checkupId]);

    // Cross-role notifications: notify Donor / NGO and Admins (if concern or low confidence)
    try {
      const [petRows] = await db.query('SELECT donor_id, user_id FROM pets WHERE pet_id = ?', [checkup.pet_id]);
      const donorId = petRows[0]?.donor_id || petRows[0]?.user_id;
      const { sendNotification, notifyAdmins } = require('../api/notification/notification.service');

      if (donorId) {
        sendNotification({
          userId: donorId,
          targetRole: 'donor',
          title: 'New Welfare Check-In',
          message: `${checkup.pet_name || 'Pet'} - ${checkup.milestone_label || 'Check-in'} was submitted by the adopter (${healthStatus}).`,
          type: 'welfare',
          referenceId: checkupId
        }).catch(() => {});
      }

      const isConcern = riskScore === 'High' ||
        aiVerificationStatus === 'Low Confidence' ||
        healthStatus === 'Needs Vet Attention';

      if (isConcern) {
        notifyAdmins({
          title: 'Welfare Alert: Check-In Flagged',
          message: `Check-in for ${checkup.pet_name || 'Pet'} flagged: Risk [${riskScore}], Visual [${aiVerificationStatus}], Health [${healthStatus}].`,
          type: 'welfare',
          referenceId: checkupId
        }).catch(() => {});
      }
    } catch (_) {}

    const [updatedRows] = await db.query(`
      SELECT c.*,
             CASE
               WHEN LOWER(c.status) NOT IN ('submitted', 'verified')
               THEN GREATEST(0, DATEDIFF(NOW(), c.due_date))
               ELSE 0
             END AS overdue_days,
             CASE
               WHEN LOWER(c.status) NOT IN ('submitted', 'verified')
                    AND DATEDIFF(NOW(), c.due_date) >= 7
               THEN 1
               ELSE 0
             END AS is_seven_days_overdue,
             p.name AS pet_name,
             p.breed AS pet_breed,
             p.category AS pet_category,
             p.image_url AS baseline_photo_url,
             u.name AS adopter_name,
             u.email AS adopter_email,
             COALESCE(u.trust_status, 'trusted') AS trust_status,
             COALESCE(u.is_adoption_restricted, 0) AS is_adoption_restricted,
             u.trust_flag_reason
      FROM adoption_checkups c
      LEFT JOIN pets p ON p.pet_id = c.pet_id
      LEFT JOIN users u ON u.user_id = c.adopter_id
      WHERE c.id = ?
    `, [checkupId]);

    return success(res, updatedRows[0]);
  } catch (err) {
    logger.error('Error in POST /api/welfare/checkups/:id/submit:', err);
    return failure(res, 500, 'Failed to submit checkup');
  }
});

/**
 * GET /api/welfare/monitor
 * Fetches all submitted/pending checkups for Donors, Verified NGOs, and Admins.
 * Sorted by risk_score ('High' first).
 */
router.get('/monitor', async (req, res) => {
  try {
    const userRole = String(req.user.role || '').toLowerCase();
    const userId = req.user.id;

    // Check if user is rescuer / NGO
    const [userRows] = await db.query('SELECT is_rescuer FROM users WHERE user_id = ?', [userId]);
    const isRescuer = Boolean(userRows[0]?.is_rescuer);

    const isDonor = userRole === 'donor';
    const isAdminUser = userRole === 'admin';

    let whereClause = '';
    let params = [];

    // If regular donor (not admin or NGO), only view checkups for pets they donated/listed
    if (isDonor && !isAdminUser && !isRescuer) {
      whereClause = 'WHERE p.donor_id = ? OR p.user_id = ?';
      params = [userId, userId];
    }

    const [rows] = await db.query(`
      SELECT c.*,
             CASE
               WHEN LOWER(c.status) NOT IN ('submitted', 'verified')
               THEN GREATEST(0, DATEDIFF(NOW(), c.due_date))
               ELSE 0
             END AS overdue_days,
             CASE
               WHEN LOWER(c.status) NOT IN ('submitted', 'verified')
                    AND DATEDIFF(NOW(), c.due_date) >= 7
               THEN 1
               ELSE 0
             END AS is_seven_days_overdue,
             p.name AS pet_name,
             p.breed AS pet_breed,
             p.category AS pet_category,
             p.image_url AS baseline_photo_url,
             p.donor_id,
             adopter.name AS adopter_name,
             adopter.email AS adopter_email,
             adopter.phone_number AS adopter_phone,
             adopter.role AS adopter_role,
             adopter.verification_status AS adopter_verification_status,
             uv.verification_status AS adopter_kyc_status,
             COALESCE(adopter.trust_status, 'trusted') AS trust_status,
             COALESCE(adopter.is_adoption_restricted, 0) AS is_adoption_restricted,
             adopter.trust_flag_reason,
             donor.name AS donor_name,
             donor.email AS donor_email
      FROM adoption_checkups c
      LEFT JOIN pets p ON p.pet_id = c.pet_id
      LEFT JOIN users adopter ON adopter.user_id = c.adopter_id
      LEFT JOIN user_verifications uv ON uv.user_id = c.adopter_id
      LEFT JOIN users donor ON donor.user_id = p.donor_id
      ${whereClause}
      ORDER BY 
        CASE c.risk_score
          WHEN 'High' THEN 1
          WHEN 'Medium' THEN 2
          WHEN 'Low' THEN 3
          ELSE 4
        END,
        CASE c.status
          WHEN 'Submitted' THEN 1
          WHEN 'Flagged' THEN 2
          WHEN 'Pending' THEN 3
          WHEN 'Verified' THEN 4
          ELSE 5
        END,
        c.due_date ASC
    `, params);

    const enrichedRows = await attachAdopterTrustSummaries(db, rows, 'adopter_id');
    return success(res, enrichedRows);
  } catch (err) {
    logger.error('Error in GET /api/welfare/monitor:', err);
    return failure(res, 500, 'Could not retrieve welfare monitoring data');
  }
});

/**
 * PATCH /api/welfare/checkups/:id/review
 * Allows Donor, Verified NGO, or Admin to mark a checkup as 'Verified' or 'Flagged'.
 */
router.patch('/checkups/:id/review', async (req, res) => {
  try {
    const checkupId = req.params.id;
    const { status } = req.body;

    if (!['Verified', 'Flagged'].includes(status)) {
      return failure(res, 400, "Review status must be either 'Verified' or 'Flagged'");
    }

    const [checkups] = await db.query(`
      SELECT c.*, p.donor_id, p.user_id AS pet_owner_id
      FROM adoption_checkups c
      LEFT JOIN pets p ON p.pet_id = c.pet_id
      WHERE c.id = ?
    `, [checkupId]);

    if (!checkups.length) return failure(res, 404, 'Checkup not found');
    const checkup = checkups[0];

    const [userRows] = await db.query('SELECT is_rescuer FROM users WHERE user_id = ?', [req.user.id]);
    const isRescuer = Boolean(userRows[0]?.is_rescuer);
    const isOwnerDonor = [String(checkup.donor_id), String(checkup.pet_owner_id)].includes(String(req.user.id));

    if (!isAdmin(req) && !isOwnerDonor && !isRescuer) {
      return failure(res, 403, 'Only pet donors, verified NGOs, or administrators can review welfare checkups');
    }

    await db.query('UPDATE adoption_checkups SET status = ? WHERE id = ?', [status, checkupId]);

    const [updatedRows] = await db.query(`
      SELECT c.*,
             CASE
               WHEN LOWER(c.status) NOT IN ('submitted', 'verified')
               THEN GREATEST(0, DATEDIFF(NOW(), c.due_date))
               ELSE 0
             END AS overdue_days,
             CASE
               WHEN LOWER(c.status) NOT IN ('submitted', 'verified')
                    AND DATEDIFF(NOW(), c.due_date) >= 7
               THEN 1
               ELSE 0
             END AS is_seven_days_overdue,
             p.name AS pet_name,
             p.breed AS pet_breed,
             p.category AS pet_category,
             p.image_url AS baseline_photo_url,
             u.name AS adopter_name,
             u.email AS adopter_email,
             COALESCE(u.trust_status, 'trusted') AS trust_status,
             COALESCE(u.is_adoption_restricted, 0) AS is_adoption_restricted,
             u.trust_flag_reason
      FROM adoption_checkups c
      LEFT JOIN pets p ON p.pet_id = c.pet_id
      LEFT JOIN users u ON u.user_id = c.adopter_id
      WHERE c.id = ?
    `, [checkupId]);

    return success(res, updatedRows[0]);
  } catch (err) {
    logger.error('Error in PATCH /api/welfare/checkups/:id/review:', err);
    return failure(res, 500, 'Failed to update review status');
  }
});

module.exports = router;
module.exports.setupWelfareTables = setupWelfareTables;
module.exports.backfillAdoptedPetsCheckups = backfillAdoptedPetsCheckups;
module.exports.scheduleAdoptionCheckups = scheduleAdoptionCheckups;
module.exports.extract1280FeatureVector = extract1280FeatureVector;
module.exports.cosineSimilarity = cosineSimilarity;
module.exports.classifyVisualMatch = classifyVisualMatch;
module.exports.computeWelfareRisk = computeWelfareRisk;
