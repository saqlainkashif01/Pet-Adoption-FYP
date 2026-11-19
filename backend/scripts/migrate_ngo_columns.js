const db = require('../config/database').promise();

async function run() {
  const [cols] = await db.query('SHOW COLUMNS FROM users');
  const existing = new Set(cols.map((c) => c.Field));

  if (!existing.has('org_name')) {
    await db.query('ALTER TABLE users ADD COLUMN org_name VARCHAR(255) NULL');
    console.log('Added org_name');
  }
  if (!existing.has('registration_number')) {
    await db.query('ALTER TABLE users ADD COLUMN registration_number VARCHAR(100) NULL');
    console.log('Added registration_number');
  }
  if (!existing.has('verification_doc_url')) {
    await db.query('ALTER TABLE users ADD COLUMN verification_doc_url TEXT NULL');
    console.log('Added verification_doc_url');
  }
  if (!existing.has('verification_status')) {
    await db.query("ALTER TABLE users ADD COLUMN verification_status VARCHAR(50) DEFAULT 'Not Required'");
    console.log('Added verification_status');
  }

  await db.query("UPDATE users SET verification_status = 'Not Required' WHERE verification_status IS NULL");
  console.log('Users table schema migration completed.');
}

if (require.main === module) {
  run().then(() => process.exit(0)).catch((e) => {
    console.error(e);
    process.exit(1);
  });
}

module.exports = { run };
