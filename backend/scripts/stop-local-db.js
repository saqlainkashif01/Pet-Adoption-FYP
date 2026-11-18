const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
const root = path.resolve(__dirname, '../..');
async function main() {
  const state = JSON.parse(fs.readFileSync(path.join(root, '.tools/mysql-local-state.json'), 'utf8'));
  const connection = await mysql.createConnection({ host: '127.0.0.1', port: state.port || 3307, user: 'root', password: state.rootPassword });
  try {
    const [[server]] = await connection.query('SELECT @@datadir AS dataDirectory');
    const expected = fs.realpathSync(path.join(root, '.tools/mysql-data')).toLowerCase();
    const actual = fs.realpathSync(server.dataDirectory).toLowerCase();
    if (expected !== actual) throw new Error('Refusing to stop a database outside this project');
    await connection.query('SHUTDOWN');
    console.log('Project database stopped; data files were retained.');
  } finally { try { await connection.end(); } catch {} }
}
main().catch(error => { console.error(error.code || error.message); process.exitCode = 1; });
