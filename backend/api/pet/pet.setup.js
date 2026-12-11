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

async function setupPetAgeColumns() {
  try {
    const [ageColRows] = await db.query(
      `SELECT DATA_TYPE, IS_NULLABLE FROM INFORMATION_SCHEMA.COLUMNS
       WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pets' AND COLUMN_NAME = 'age' LIMIT 1`
    );
    if (ageColRows.length) {
      const dataType = String(ageColRows[0].DATA_TYPE || '').toLowerCase();
      if (dataType !== 'decimal') {
        await db.query('ALTER TABLE pets MODIFY COLUMN age DECIMAL(5,2) NULL');
        logger.info('Updated pets.age column to DECIMAL(5,2)');
      }
    }

    const [displayColRows] = await db.query(
      `SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
       WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pets' AND COLUMN_NAME = 'age_display' LIMIT 1`
    );
    if (!displayColRows.length) {
      await db.query('ALTER TABLE pets ADD COLUMN age_display VARCHAR(40) NULL');
      logger.info('Added age_display column to pets table');
    }
  } catch (error) {
    logger.error('Failed to setup pet age columns:', error);
  }
}

async function setupPetBreedConfidenceColumn() {
  try {
    const [rows] = await db.query(
      `SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
       WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pets' AND COLUMN_NAME = 'breed_confidence' LIMIT 1`
    );
    if (!rows.length) {
      await db.query('ALTER TABLE pets ADD COLUMN breed_confidence DECIMAL(5,4) NULL');
      logger.info('Added breed_confidence column to pets table');
    }
  } catch (error) {
    logger.error('Failed to setup pet breed_confidence column:', error);
  }
}

async function setupPetSpecialNeedsColumns() {
  try {
    const columnsToAdd = [
      {
        name: 'is_special_needs',
        ddl: 'ALTER TABLE pets ADD COLUMN is_special_needs TINYINT(1) NOT NULL DEFAULT 0',
      },
      {
        name: 'special_needs_details',
        ddl: 'ALTER TABLE pets ADD COLUMN special_needs_details TEXT NULL',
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
    logger.error('Failed to setup pet special needs columns:', error);
  }
}

module.exports = {
  setupPetGeolocationColumns,
  setupPetAdoptionFeeColumns,
  setupPetAgeColumns,
  setupPetBreedConfidenceColumn,
  setupPetSpecialNeedsColumns,
};
