const db = require('../../config/database').promise();
const logger = require('../../config/logger');

/**
 * Idempotently creates or updates tables for Pet Return & Rehoming Workflow:
 * - adoptions (if not exists)
 * - pet_return_requests
 * - rehoming_listings
 * - return_request_photos
 * - pets column extensions: is_rehoming, previous_pet_id, has_active_return
 */
async function setupPetReturnTables(customConn = null) {
  const conn = customConn || db;
  try {
    // 1. Ensure adoptions table exists
    await conn.query(`
      CREATE TABLE IF NOT EXISTS adoptions (
        adoption_id INT AUTO_INCREMENT PRIMARY KEY,
        pet_id INT NOT NULL,
        adopter_id INT NOT NULL,
        donor_id INT NOT NULL,
        meetup_id INT NULL,
        application_id INT NULL,
        status VARCHAR(50) DEFAULT 'Completed',
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_pet (pet_id),
        INDEX idx_adopter (adopter_id),
        INDEX idx_donor (donor_id)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
    `);

    // Backfill any existing completed meetups into adoptions if empty
    try {
      await conn.query(`
        INSERT IGNORE INTO adoptions (adoption_id, pet_id, adopter_id, donor_id, meetup_id, status, created_at)
        SELECT m.meetup_id, m.pet_id, m.adopter_id, m.donor_id, m.meetup_id, 'Completed', COALESCE(m.time, NOW())
        FROM meetuprequest m
        WHERE LOWER(m.status) IN ('completed', 'adopted')
          AND m.pet_id IS NOT NULL AND m.adopter_id IS NOT NULL AND m.donor_id IS NOT NULL
      `);
    } catch (_) {}

    // 2. Safe additions to pets table: is_rehoming, previous_pet_id, has_active_return
    const [petCols] = await conn.query('SHOW COLUMNS FROM pets');
    const existingPetCols = new Set(petCols.map((c) => c.Field));

    if (!existingPetCols.has('is_rehoming')) {
      await conn.query('ALTER TABLE pets ADD COLUMN is_rehoming TINYINT(1) NOT NULL DEFAULT 0');
      logger.info('Added is_rehoming column to pets table');
    }
    if (!existingPetCols.has('previous_pet_id')) {
      await conn.query('ALTER TABLE pets ADD COLUMN previous_pet_id INT NULL');
      logger.info('Added previous_pet_id column to pets table');
    }
    if (!existingPetCols.has('has_active_return')) {
      await conn.query('ALTER TABLE pets ADD COLUMN has_active_return TINYINT(1) NOT NULL DEFAULT 0');
      logger.info('Added has_active_return column to pets table');
    }

    // 3. Create pet_return_requests table
    await conn.query(`
      CREATE TABLE IF NOT EXISTS pet_return_requests (
        request_id INT AUTO_INCREMENT PRIMARY KEY,
        pet_id INT NOT NULL,
        original_adoption_id INT NULL,
        current_adopter_id INT NOT NULL,
        original_donor_id INT NOT NULL,
        request_type ENUM('return_to_donor', 'public_rehoming') NOT NULL,
        reason VARCHAR(255) NOT NULL,
        description TEXT NOT NULL,
        additional_info TEXT NULL,
        status VARCHAR(50) NOT NULL DEFAULT 'Pending',
        donor_response ENUM('pending', 'accepted', 'declined') DEFAULT 'pending',
        donor_response_note TEXT NULL,
        admin_notes TEXT NULL,
        handover_confirmed_by_adopter BOOLEAN NOT NULL DEFAULT FALSE,
        handover_confirmed_by_receiver BOOLEAN NOT NULL DEFAULT FALSE,
        admin_handover_confirmation BOOLEAN NOT NULL DEFAULT FALSE,
        status_timeline JSON NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        completed_at DATETIME NULL,
        INDEX idx_pet (pet_id),
        INDEX idx_adopter (current_adopter_id),
        INDEX idx_donor (original_donor_id),
        INDEX idx_status (status),
        INDEX idx_request_type (request_type)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
    `);

    // 4. Create rehoming_listings table
    await conn.query(`
      CREATE TABLE IF NOT EXISTS rehoming_listings (
        rehoming_id INT AUTO_INCREMENT PRIMARY KEY,
        request_id INT NOT NULL,
        pet_id INT NOT NULL,
        previous_adopter_id INT NOT NULL,
        original_donor_id INT NOT NULL,
        new_pet_id INT NULL,
        listing_data JSON NOT NULL,
        listing_status VARCHAR(50) NOT NULL DEFAULT 'Draft',
        admin_approved_by INT NULL,
        published_at DATETIME NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_request (request_id),
        INDEX idx_pet (pet_id),
        INDEX idx_listing_status (listing_status)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
    `);

    // 5. Create return_request_photos table
    await conn.query(`
      CREATE TABLE IF NOT EXISTS return_request_photos (
        photo_id INT AUTO_INCREMENT PRIMARY KEY,
        request_id INT NOT NULL,
        photo_url VARCHAR(500) NOT NULL,
        photo_type ENUM('current_condition', 'rehoming_listing', 'handover_proof') NOT NULL,
        uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_request (request_id),
        INDEX idx_type (photo_type)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
    `);

    // Ensure foreign key constraints safely if not present
    const addFkSafe = async (table, constraint, ddl) => {
      try {
        const [existing] = await conn.query(
          `SELECT CONSTRAINT_NAME FROM information_schema.TABLE_CONSTRAINTS 
           WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND CONSTRAINT_NAME = ?`,
          [table, constraint]
        );
        if (!existing.length) {
          await conn.query(`ALTER TABLE ${table} ADD CONSTRAINT ${constraint} ${ddl}`);
        }
      } catch (_) {}
    };

    await addFkSafe('pet_return_requests', 'fk_prr_pet', 'FOREIGN KEY (pet_id) REFERENCES pets(pet_id) ON DELETE CASCADE');
    await addFkSafe('pet_return_requests', 'fk_prr_adopter', 'FOREIGN KEY (current_adopter_id) REFERENCES users(user_id) ON DELETE CASCADE');
    await addFkSafe('pet_return_requests', 'fk_prr_donor', 'FOREIGN KEY (original_donor_id) REFERENCES users(user_id) ON DELETE CASCADE');
    await addFkSafe('pet_return_requests', 'fk_prr_adoption', 'FOREIGN KEY (original_adoption_id) REFERENCES adoptions(adoption_id) ON DELETE SET NULL');

    await addFkSafe('rehoming_listings', 'fk_rl_request', 'FOREIGN KEY (request_id) REFERENCES pet_return_requests(request_id) ON DELETE CASCADE');
    await addFkSafe('rehoming_listings', 'fk_rl_pet', 'FOREIGN KEY (pet_id) REFERENCES pets(pet_id) ON DELETE CASCADE');
    await addFkSafe('rehoming_listings', 'fk_rl_adopter', 'FOREIGN KEY (previous_adopter_id) REFERENCES users(user_id) ON DELETE CASCADE');
    await addFkSafe('rehoming_listings', 'fk_rl_donor', 'FOREIGN KEY (original_donor_id) REFERENCES users(user_id) ON DELETE CASCADE');
    await addFkSafe('rehoming_listings', 'fk_rl_new_pet', 'FOREIGN KEY (new_pet_id) REFERENCES pets(pet_id) ON DELETE SET NULL');

    await addFkSafe('return_request_photos', 'fk_rrp_request', 'FOREIGN KEY (request_id) REFERENCES pet_return_requests(request_id) ON DELETE CASCADE');

    logger.info('Pet return and rehoming tables and columns verified successfully.');
  } catch (error) {
    logger.error('Error in setupPetReturnTables:', error);
    throw error;
  }
}

module.exports = { setupPetReturnTables };
