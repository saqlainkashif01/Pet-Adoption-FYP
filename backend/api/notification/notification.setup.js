const db = require('../../config/database').promise();
const logger = require('../../config/logger');

async function setupNotificationsTable() {
  try {
    await db.query(`
      CREATE TABLE IF NOT EXISTS notifications (
        id INT AUTO_INCREMENT PRIMARY KEY,
        user_id INT NOT NULL,
        title VARCHAR(150) NOT NULL,
        message TEXT NOT NULL,
        type VARCHAR(50) DEFAULT 'stray_alert',
        reference_id INT NULL,
        target_role VARCHAR(20) DEFAULT NULL,
        is_read BOOLEAN DEFAULT FALSE,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_user_read (user_id, is_read),
        INDEX idx_user_role (user_id, target_role),
        INDEX idx_created (created_at)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
    `);

    // Check if target_role column exists in notifications, if not alter table
    const [cols] = await db.query("SHOW COLUMNS FROM notifications LIKE 'target_role'");
    if (cols.length === 0) {
      await db.query("ALTER TABLE notifications ADD COLUMN target_role VARCHAR(20) DEFAULT NULL AFTER reference_id");
      try {
        await db.query("ALTER TABLE notifications ADD INDEX idx_user_role (user_id, target_role)");
      } catch (_) {}
      logger.info('Added target_role column to notifications table');
    }

    // Check if data column exists in notifications, if not alter table
    const [dataCols] = await db.query("SHOW COLUMNS FROM notifications LIKE 'data'");
    if (dataCols.length === 0) {
      try {
        await db.query("ALTER TABLE notifications ADD COLUMN data JSON NULL AFTER target_role");
        logger.info('Added data (JSON) column to notifications table');
      } catch (alterErr) {
        await db.query("ALTER TABLE notifications ADD COLUMN data TEXT NULL AFTER target_role");
        logger.info('Added data (TEXT) column to notifications table');
      }
    }

    logger.info('Checked/initialized notifications table');
  } catch (err) {
    logger.error('Failed to setup notifications table:', err);
  }
}

module.exports = { setupNotificationsTable };
