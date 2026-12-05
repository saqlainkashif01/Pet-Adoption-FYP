const db = require('../../config/database').promise();
const logger = require('../../config/logger');

async function setupUserTrustColumns() {
  try {
    const columnsToAdd = [
      {
        name: 'trust_status',
        ddl: "ALTER TABLE users ADD COLUMN trust_status VARCHAR(32) NOT NULL DEFAULT 'trusted'",
      },
      {
        name: 'is_adoption_restricted',
        ddl: 'ALTER TABLE users ADD COLUMN is_adoption_restricted TINYINT(1) NOT NULL DEFAULT 0',
      },
      {
        name: 'trust_flag_reason',
        ddl: 'ALTER TABLE users ADD COLUMN trust_flag_reason VARCHAR(255) NULL',
      },
    ];

    for (const col of columnsToAdd) {
      const [rows] = await db.query(
        `SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
         WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users' AND COLUMN_NAME = ? LIMIT 1`,
        [col.name]
      );
      if (!rows.length) {
        await db.query(col.ddl);
        logger.info(`Added ${col.name} column to users table`);
      }
    }
  } catch (error) {
    logger.error('Failed to setup user trust columns:', error);
  }
}

module.exports = { setupUserTrustColumns };
