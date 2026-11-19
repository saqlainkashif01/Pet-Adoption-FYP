const db = require('../../config/database').promise();
const logger = require('../../config/logger');

async function setupStrayReportsTable() {
  try {
    // 1. Ensure stray_reports table exists
    await db.query(`
      CREATE TABLE IF NOT EXISTS stray_reports (
        id INT AUTO_INCREMENT PRIMARY KEY,
        reporter_email VARCHAR(255) NOT NULL,
        species VARCHAR(50) NOT NULL,
        detected_breed VARCHAR(100) NULL,
        condition_severity ENUM('Critical', 'Injured', 'Needs Shelter') DEFAULT 'Injured',
        description TEXT,
        photo_url TEXT,
        latitude DOUBLE NOT NULL,
        longitude DOUBLE NOT NULL,
        location_label VARCHAR(255),
        report_count INT DEFAULT 1,
        status ENUM('Reported', 'Claimed', 'Rescued', 'ListedForAdoption', 'Dismissed') DEFAULT 'Reported',
        claimed_by_email VARCHAR(255) NULL,
        claimed_by_name VARCHAR(150) NULL,
        rescue_proof_url TEXT NULL,
        converted_pet_id INT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
    `);

    // 2. Safely add is_rescuer and organization_name to users table if missing
    const [userColumns] = await db.query('SHOW COLUMNS FROM users');
    const existingCols = new Set(userColumns.map((col) => col.Field));

    if (!existingCols.has('is_rescuer')) {
      await db.query('ALTER TABLE users ADD COLUMN is_rescuer BOOLEAN DEFAULT FALSE');
      logger.info('Added is_rescuer column to users table');
    }
    if (!existingCols.has('organization_name')) {
      await db.query('ALTER TABLE users ADD COLUMN organization_name VARCHAR(150) NULL');
      logger.info('Added organization_name column to users table');
    }
    if (!existingCols.has('org_name')) {
      await db.query('ALTER TABLE users ADD COLUMN org_name VARCHAR(255) NULL');
      logger.info('Added org_name column to users table');
    }
    if (!existingCols.has('registration_number')) {
      await db.query('ALTER TABLE users ADD COLUMN registration_number VARCHAR(100) NULL');
      logger.info('Added registration_number column to users table');
    }
    if (!existingCols.has('verification_doc_url')) {
      await db.query('ALTER TABLE users ADD COLUMN verification_doc_url TEXT NULL');
      logger.info('Added verification_doc_url column to users table');
    }
    if (!existingCols.has('verification_status')) {
      await db.query("ALTER TABLE users ADD COLUMN verification_status VARCHAR(50) DEFAULT 'Not Required'");
      logger.info('Added verification_status column to users table');
    }

    // 3. Seed 3 realistic Lahore demo alerts if stray_reports has 0 rows
    const [rows] = await db.query('SELECT COUNT(*) as count FROM stray_reports');
    if (rows[0].count === 0) {
      const demoReports = [
        [
          'bystander1@gmail.com',
          'Dog',
          'German Shepherd',
          'Critical',
          'Found severely injured stray dog near Shaukat Khanum Hospital. Urgent medical rescue and emergency surgery needed.',
          '/uploads/demo-dog.png',
          31.4697,
          74.2728,
          'Johar Town, near Shaukat Khanum, Lahore',
          1,
          'Reported',
          null,
          null
        ],
        [
          'bystander2@gmail.com',
          'Cat',
          'Persian',
          'Injured',
          'Limping stray cat spotted near MM Alam Road eateries with paw injury. Multiple bystanders reported.',
          '/uploads/demo-cat.png',
          31.5102,
          74.3441,
          'Gulberg III, MM Alam Road, Lahore',
          3,
          'Reported',
          null,
          null
        ],
        [
          'bystander3@gmail.com',
          'Dog',
          'Indie / Local Rescue',
          'Needs Shelter',
          'Young abandoned stray puppy seeking refuge around Central Park, shivering in the cold.',
          '/uploads/demo-dog.png',
          31.4839,
          74.3257,
          'Model Town, Central Park, Lahore',
          1,
          'Reported',
          null,
          null
        ]
      ];

      for (const report of demoReports) {
        await db.query(
          `INSERT INTO stray_reports
            (reporter_email, species, detected_breed, condition_severity, description, photo_url, latitude, longitude, location_label, report_count, status, claimed_by_email, claimed_by_name)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
          report
        );
      }
      logger.info('Seeded 3 Lahore demo stray alerts successfully');
    }
  } catch (error) {
    logger.error('Error during stray reports setup:', error);
    console.error('❌ stray_reports setup error:', error.message);
  }
}

module.exports = { setupStrayReportsTable };
