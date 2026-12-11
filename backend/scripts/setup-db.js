const fs = require('fs');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../.env') });
const mysql = require('mysql2/promise');

async function main() {
  const database = process.env.MYSQL_DB;
  if (!database || !/^[a-zA-Z0-9_]+$/.test(database)) throw new Error('Set a valid MYSQL_DB in backend/.env');
  const connection = await mysql.createConnection({
    host: process.env.DB_HOST, port: process.env.DB_PORT || 3306,
    user: process.env.DB_USER, password: process.env.DB_PASS,
    multipleStatements: true,
  });
  try {
    await connection.query('CREATE DATABASE IF NOT EXISTS ??', [database]);
    await connection.changeUser({ database });
    const [tables] = await connection.query('SHOW TABLES');
    if (tables.length === 0) {
      const cleanBootstrap = path.join(__dirname, '../../database/bootstrap.sql');
      const source = fs.existsSync(cleanBootstrap) ? cleanBootstrap : path.join(__dirname, '../../database/pet_adoption_db.sql');
      await connection.query(fs.readFileSync(source, 'utf8'));
      console.log('Imported database bootstrap.');
    } else {
      console.log('Existing database preserved; skipping original dump.');
    }
    await connection.query(fs.readFileSync(path.join(__dirname, '../../database/001_complete_schema.sql'), 'utf8'));
    const additions = {
      SecureMeetup: { approval:"VARCHAR(20) NOT NULL DEFAULT 'Pending'", rejection_reason:'TEXT NULL', donor_confirmed:'TINYINT(1) NOT NULL DEFAULT 0', adopter_confirmed:'TINYINT(1) NOT NULL DEFAULT 0', latitude:'DECIMAL(10,7) NULL', longitude:'DECIMAL(10,7) NULL' },
      MeetupRequest: { latitude:'DECIMAL(10,7) NULL', longitude:'DECIMAL(10,7) NULL', add_verification:"VARCHAR(20) NOT NULL DEFAULT 'Pending'", status:"VARCHAR(50) NOT NULL DEFAULT 'pending'" },
      pets: { breed_id: 'INT NULL', is_approved: "VARCHAR(20) NOT NULL DEFAULT 'Pending'", is_live: 'BOOLEAN NOT NULL DEFAULT FALSE', rejection_reason: 'TEXT NULL', care_profile: 'JSON NULL', recognition: 'JSON NULL', is_adopted: 'BOOLEAN NOT NULL DEFAULT FALSE', latitude: 'DECIMAL(10,7) NULL', longitude: 'DECIMAL(10,7) NULL', location_label: 'VARCHAR(255) NULL', adopted_by: 'INT NULL', is_special_needs: 'TINYINT(1) NOT NULL DEFAULT 0', special_needs_details: 'TEXT NULL' },
      Message: { pet_id: 'INT NULL', donor_id: 'INT NULL', adopter_id: 'INT NULL', is_read: 'TINYINT(1) NOT NULL DEFAULT 0' },
      favorites: { created_at: 'TIMESTAMP DEFAULT CURRENT_TIMESTAMP' },
      healthinfo: { details: 'TEXT NULL', vaccination_id: 'INT NULL', disease_id: 'INT NULL', disability_id: 'INT NULL' },
      user_verifications: { cnic_back_pic:'TEXT NULL',verification_status:"VARCHAR(30) NOT NULL DEFAULT 'Pending'",rejection_reason:'TEXT NULL' },
      users: { org_name: 'VARCHAR(255) NULL', registration_number: 'VARCHAR(100) NULL', verification_doc_url: 'TEXT NULL', verification_status: "VARCHAR(50) NOT NULL DEFAULT 'Not Required'" },
    };
    for (const [table, columns] of Object.entries(additions)) {
      const [existing] = await connection.query('SHOW COLUMNS FROM ??', [table]);
      for (const [column, definition] of Object.entries(columns)) {
        if (!existing.some(row => row.Field === column)) {
          await connection.query('ALTER TABLE ?? ADD COLUMN ?? ' + definition, [table, column]);
        }
      }
    }
    await connection.query(fs.readFileSync(path.join(__dirname, '../../database/002_workflow_tables.sql'), 'utf8'));
    await connection.query(fs.readFileSync(path.join(__dirname, '../../database/003_sessions.sql'), 'utf8'));
    await connection.query(fs.readFileSync(path.join(__dirname, '../../database/004_transfer_payments.sql'), 'utf8'));
    const [paymentColumns]=await connection.query('SHOW COLUMNS FROM transfer_payment_requests');
    if(!paymentColumns.some(c=>c.Field==='payment_id'))await connection.query('ALTER TABLE transfer_payment_requests ADD COLUMN payment_id INT NULL');
    if(paymentColumns.find(c=>c.Field==='meetup_id')?.Null==='NO')await connection.query('ALTER TABLE transfer_payment_requests MODIFY meetup_id INT NULL');
    await connection.query("ALTER TABLE adopter_preferences MODIFY preferred_species ENUM('dog','cat','bird','any') NOT NULL DEFAULT 'any'");
    await connection.query('ALTER TABLE adopter_preferences MODIFY walk_time_minutes SMALLINT UNSIGNED NOT NULL DEFAULT 30');
    // Populate only supported taxonomy labels; never infer individual pet traits.
    const { speciesForIndex } = require('../api/recognition/inference');
    const taxonomy = require('../models/pet_recognition_model.json').labels.map(label => [label.species, label.breed.replaceAll('_', ' ')]);
    const labelsPath = path.join(__dirname, '../models/imagenet-classes.json');
    if (fs.existsSync(labelsPath)) JSON.parse(fs.readFileSync(labelsPath,'utf8')).forEach((label,i) => {
      if (speciesForIndex(i) === 'bird') taxonomy.push(['bird', label.split(',')[0]]);
    });
    const manualBreeds = [
      ['cat', 'Domestic Shorthair'], ['cat', 'Domestic Longhair'], ['cat', 'Himalayan'],
      ['cat', 'Turkish Angora'], ['cat', 'Turkish Van'], ['cat', 'Scottish Fold'],
      ['cat', 'Munchkin'], ['cat', 'American Shorthair'], ['cat', 'Norwegian Forest Cat'],
      ['cat', 'Exotic Shorthair'], ['cat', 'Mixed Breed'], ['cat', 'Unknown / Local Rescue'], ['cat', 'Unknown'],
      ['dog', 'German Shepherd'], ['dog', 'Labrador Retriever'], ['dog', 'Golden Retriever'],
      ['dog', 'Siberian Husky'], ['dog', 'Rottweiler'], ['dog', 'Doberman Pinscher'],
      ['dog', 'Bully Kutta'], ['dog', 'Gull Terr'], ['dog', 'Poodle'],
      ['dog', 'Shih Tzu'], ['dog', 'French Bulldog'], ['dog', 'Dachshund'],
      ['dog', 'Border Collie'], ['dog', 'Maltese'], ['dog', 'Indie / Local Rescue'],
      ['dog', 'Mixed Breed'], ['dog', 'Unknown'],
      ['bird', 'Budgerigar (Budgie)'], ['bird', 'Cockatiel'], ['bird', 'Ringneck Parakeet'],
      ['bird', 'Lovebird'], ['bird', 'African Grey Parrot'], ['bird', 'Cockatoo'],
      ['bird', 'Sun Conure'], ['bird', 'Finch'], ['bird', 'Canary'],
      ['bird', 'Dove / Pigeon'], ['bird', 'Other Bird'], ['bird', 'Mixed Breed'], ['bird', 'Unknown'],
    ];
    for (const item of manualBreeds) taxonomy.push(item);
    for (const [species, label] of taxonomy) {
      const [types] = await connection.query('SELECT type_id FROM animaltypes WHERE LOWER(type_name)=? LIMIT 1',[species]);
      if (!types.length) continue;
      const [existing] = await connection.query('SELECT breed_id FROM breeds WHERE type_id=? AND LOWER(breed_name)=LOWER(?) LIMIT 1',[types[0].type_id,label]);
      if (!existing.length) await connection.query('INSERT INTO breeds (type_id,breed_name) VALUES (?,?)',[types[0].type_id,label.replace(/\b\w/g,c=>c.toUpperCase())]);
    }
    await require('./seed_breeds').seedBreeds(connection);
    await require('./sync-model-breeds')(connection);
    const [petColumns] = await connection.query("SHOW COLUMNS FROM pets LIKE 'category'");
    if (petColumns[0].Type.startsWith('enum(')) await connection.query('ALTER TABLE pets MODIFY category VARCHAR(100) NOT NULL');
    for (const [table, index, columns] of [
      ['favorites','favorite_user_pet',['user_id','pet_id']],
      ['SecureMeetup','secure_meetup_meetup',['meetup_id']],
    ]) {
      const [indexes] = await connection.query('SHOW INDEX FROM ?? WHERE Key_name=?', [table, index]);
      if (!indexes.length) {
        const [duplicates] = await connection.query(`SELECT 1 FROM ${table} GROUP BY ${columns.join(',')} HAVING COUNT(*)>1 LIMIT 1`);
        if (!duplicates.length) await connection.query(`ALTER TABLE ${table} ADD UNIQUE KEY ${index} (${columns.join(',')})`);
        else console.warn(`Existing duplicate records in ${table} were preserved; unique index was skipped.`);
      }
    }
    for (const email of ['saqlain12@gmail.com', 'saqlain15@gmail.com']) {
      const [u] = await connection.query('SELECT user_id FROM users WHERE email=?', [email]);
      if (u.length) {
        await connection.query(`INSERT INTO user_verifications (user_id, address, verification_status)
          VALUES (?, 'Lahore, Pakistan', 'Approved')
          ON DUPLICATE KEY UPDATE verification_status='Approved'`, [u[0].user_id]);
      }
    }
    const [notifCols] = await connection.query("SHOW COLUMNS FROM notifications LIKE 'target_role'");
    if (notifCols.length === 0) {
      await connection.query("ALTER TABLE notifications ADD COLUMN target_role VARCHAR(20) DEFAULT NULL AFTER reference_id");
      try {
        await connection.query("ALTER TABLE notifications ADD INDEX idx_user_role (user_id, target_role)");
      } catch (_) {}
    }
    await require('../api/pet-return/pet-return.setup').setupPetReturnTables(connection);
    console.log('Database setup complete. Existing rows were retained.');
  } finally { await connection.end(); }
}
main().catch(error => { console.error('Database setup failed:', error.code || error.message); process.exitCode = 1; });
