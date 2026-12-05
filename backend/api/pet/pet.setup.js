const db = require('../../config/database').promise();
const logger = require('../../config/logger');

async function setupPetGeolocationColumns() {
  try {
    const [columns] = await db.query('SHOW COLUMNS FROM pets');
    const existingCols = new Set(columns.map((col) => col.Field));

    if (!existingCols.has('latitude')) {
      await db.query('ALTER TABLE pets ADD COLUMN latitude DOUBLE NULL');
      logger.info('Added latitude column to pets table');
    }
    if (!existingCols.has('longitude')) {
      await db.query('ALTER TABLE pets ADD COLUMN longitude DOUBLE NULL');
      logger.info('Added longitude column to pets table');
    }
    if (!existingCols.has('location_label')) {
      await db.query('ALTER TABLE pets ADD COLUMN location_label VARCHAR(255) NULL');
      logger.info('Added location_label column to pets table');
    }
  } catch (error) {
    logger.error('Failed to setup pet geolocation columns:', error);
  }
}

async function setupPetAdoptionFeeColumns() {
  try {
    const columnsToAdd = [
      {
        name: 'is_free',
        ddl: 'ALTER TABLE pets ADD COLUMN is_free TINYINT(1) NOT NULL DEFAULT 1',
      },
      {
        name: 'adoption_fee_pkr',
        ddl: 'ALTER TABLE pets ADD COLUMN adoption_fee_pkr INT UNSIGNED NOT NULL DEFAULT 0',
      },
      {
        name: 'fee_reason',
        ddl: 'ALTER TABLE pets ADD COLUMN fee_reason VARCHAR(120) NULL',
      },
    ];
    for (const col of columnsToAdd) {
      const [rows] = await db.query(
        `SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
         WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pets' AND COLUMN_NAME = ? LIMIT 1`,
        [col.name]
      );
      if (!rows.length) {
        await db.query(col.ddl);
        logger.info(`Added ${col.name} column to pets table`);
      }
    }
  } catch (error) {
    logger.error('Failed to setup pet adoption fee columns:', error);
  }
}

module.exports = { setupPetGeolocationColumns, setupPetAdoptionFeeColumns };
