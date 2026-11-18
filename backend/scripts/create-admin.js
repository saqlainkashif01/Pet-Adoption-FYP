// Administrator accounts are provisioned locally, never through public signup.
require('dotenv').config({ path: require('path').join(__dirname, '../.env') });
const bcrypt = require('bcrypt');
const mysql = require('mysql2/promise');

async function main() {
  const email = (process.env.ADMIN_EMAIL || '').trim().toLowerCase();
  const password = process.env.ADMIN_PASSWORD || '';
  if (!require('../validation/users/email')(email)) throw new Error('Set ADMIN_EMAIL to a valid email address.');
  if (password.length < 12 || Buffer.byteLength(password, 'utf8') > 72) throw new Error('Set ADMIN_PASSWORD to 12–72 bytes.');
  const connection = await mysql.createConnection({ host: process.env.DB_HOST, port: process.env.DB_PORT,
    user: process.env.DB_USER, password: process.env.DB_PASS, database: process.env.MYSQL_DB });
  try {
    await connection.execute('INSERT INTO users (name,email,password,role) VALUES (?,?,?,?)',
      [process.env.ADMIN_NAME || 'Administrator', email, await bcrypt.hash(password, 12), 'Admin']);
    console.log('Administrator created. Sign in through the existing login screen.');
  } finally { await connection.end(); }
}
main().catch(error => { console.error(error.code || error.message); process.exitCode = 1; });
