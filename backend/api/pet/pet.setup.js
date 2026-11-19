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

module.exports = { setupPetGeolocationColumns };
