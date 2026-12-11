const db = require('../config/database').promise();
const logger = require('../config/logger');

async function setupAdoptionTables() {
  try {
    // 1. Ensure adoption_applications table exists
    await db.query(`
      CREATE TABLE IF NOT EXISTS adoption_applications (
        application_id INT AUTO_INCREMENT PRIMARY KEY,
        adopter_id INT NOT NULL,
        donor_id INT NOT NULL,
        pet_id INT NOT NULL,
        profession VARCHAR(255),
        reason TEXT,
        experience TEXT,
        living_environment VARCHAR(255),
        status VARCHAR(50) DEFAULT 'Pending Identity Verification',
        rejection_reason TEXT,
        compatibility_score DECIMAL(5,2) NULL,
        compatibility_breakdown LONGTEXT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        INDEX idx_pet_adopter (pet_id, adopter_id),
        INDEX idx_donor (donor_id),
        INDEX idx_status (status)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
    `);
    logger.info('adoption_applications table verified');

    // Ensure compatibility_breakdown column exists on adoption_applications
    try {
      const [appCols] = await db.query('SHOW COLUMNS FROM adoption_applications');
      const existingAppCols = new Set(appCols.map((c) => c.Field));
      if (!existingAppCols.has('compatibility_breakdown')) {
        await db.query('ALTER TABLE adoption_applications ADD COLUMN compatibility_breakdown LONGTEXT NULL AFTER compatibility_score');
        logger.info('Added compatibility_breakdown column to adoption_applications table');
      }
    } catch (_) {}

    // 2. Ensure cnic_number in user_verifications
    const [uvCols] = await db.query('SHOW COLUMNS FROM user_verifications');
    const existingUvCols = new Set(uvCols.map((c) => c.Field));
    if (!existingUvCols.has('cnic_number')) {
      await db.query('ALTER TABLE user_verifications ADD COLUMN cnic_number VARCHAR(20) NULL');
      logger.info('Added cnic_number column to user_verifications table');
    }

    // 3. Ensure identity_verifications view
    try {
      await db.query(`
        CREATE OR REPLACE VIEW identity_verifications AS
        SELECT verification_id, user_id, cnic_pic, cnic_back_pic, cnic_number, address,
               proof_of_residence, verification_status AS status, verification_status,
               rejection_reason, created_at
        FROM user_verifications;
      `);
      logger.info('identity_verifications view verified');
    } catch (viewErr) {
      logger.warn(`Could not create identity_verifications view: ${viewErr.message}`);
    }

    // 4. Ensure user_blocks table for chat security
    await db.query(`
      CREATE TABLE IF NOT EXISTS user_blocks (
        id INT AUTO_INCREMENT PRIMARY KEY,
        blocker_id INT NOT NULL,
        blocked_id INT NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        UNIQUE KEY uniq_block (blocker_id, blocked_id)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
    `);

    // 5. Ensure user_reports table for chat scam reporting
    await db.query(`
      CREATE TABLE IF NOT EXISTS user_reports (
        report_id INT AUTO_INCREMENT PRIMARY KEY,
        reporter_id INT NOT NULL,
        reported_user_id INT NOT NULL,
        reason VARCHAR(255) NOT NULL,
        details TEXT,
        pet_id INT NULL,
        status VARCHAR(50) DEFAULT 'Pending',
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
    `);

    logger.info('Chat security and adoption tables initialized successfully.');
  } catch (error) {
    logger.error('Error setting up adoption workflow tables:', error);
  }
}

module.exports = { setupAdoptionTables };
