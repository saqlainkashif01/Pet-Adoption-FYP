// Export schema and reference catalogues only. Never export user/private rows.
const fs = require('node:fs');
const path = require('node:path');
require('dotenv').config({path:path.join(__dirname, '../.env')});
const mysql = require('mysql2/promise');

async function main() {
  const connection = await mysql.createConnection({
    host:process.env.DB_HOST, port:process.env.DB_PORT || 3306,
    user:process.env.DB_USER, password:process.env.DB_PASS,
    database:process.env.MYSQL_DB,
  });
  try {
    const [tables] = await connection.query('SHOW FULL TABLES WHERE Table_type = "BASE TABLE"');
    const sql = [
      '-- Shareable bootstrap: schema and reference catalogues only.',
      '-- No users, pets, messages, identities, sessions or financial records.',
      'SET NAMES utf8mb4;', 'SET FOREIGN_KEY_CHECKS=0;',
    ];
    const catalogueNames = new Set(['animaltypes','breeds','vaccinations','disease','disability']);
    for (const item of tables) {
      const table = Object.values(item)[0];
      const [definition] = await connection.query('SHOW CREATE TABLE ??', [table]);
      sql.push(definition[0]['Create Table'].replace(/ AUTO_INCREMENT=\d+/g, '') + ';');
      if (catalogueNames.has(table.toLowerCase())) {
        const [rows] = await connection.query('SELECT * FROM ??', [table]);
        for (const row of rows) {
          const columns = Object.keys(row).map(column => connection.escapeId(column)).join(',');
          const values = Object.values(row).map(value => connection.escape(value)).join(',');
          sql.push(`INSERT INTO ${connection.escapeId(table)} (${columns}) VALUES (${values});`);
        }
      }
    }
    sql.push('SET FOREIGN_KEY_CHECKS=1;');
    fs.writeFileSync(path.join(__dirname, '../../database/bootstrap.sql'), sql.join('\n\n')+'\n');
    console.log('Wrote database/bootstrap.sql: schema and reference catalogues only.');
  } finally { await connection.end(); }
}
main().catch(error => { console.error(error.code || error.message); process.exitCode=1; });
