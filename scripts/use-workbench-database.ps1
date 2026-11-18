$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Push-Location $projectRoot
try {
  @'
const fs = require('fs');
const mysql = require('./backend/node_modules/mysql2/promise');
(async () => {
  const state = JSON.parse(fs.readFileSync('.tools/mysql-local-state.json', 'utf8'));
  let connection;
  try {
    connection = await mysql.createConnection({host:'127.0.0.1',port:3306,user:state.user,password:state.password,database:'pet_adoption',connectTimeout:5000});
    const [tables] = await connection.query('SHOW TABLES');
    if (tables.length < 21) throw new Error('Import the complete migration SQL in Workbench first.');
    await connection.query('SELECT user_id FROM users LIMIT 1');
    const file = 'backend/.env';
    const original = fs.readFileSync(file, 'utf8');
    if (!fs.existsSync('.tools/backend.env.before-workbench')) fs.writeFileSync('.tools/backend.env.before-workbench', original);
    let text = original;
    for (const [key,value] of Object.entries({DB_HOST:'127.0.0.1',DB_PORT:'3306',DB_USER:state.user,DB_PASS:state.password,MYSQL_DB:'pet_adoption',DB_SERVER_MODE:'existing'})) {
      const regex = new RegExp('^'+key+'=.*$', 'm');
      text = regex.test(text) ? text.replace(regex, () => key+'='+value) : text+'\n'+key+'='+value+'\n';
    }
    fs.writeFileSync(file, text);
    console.log('Connection verified. Project configured for 127.0.0.1:3306 / pet_adoption. Restart the backend to apply.');
  } finally { if (connection) await connection.end(); }
})().catch(error => { console.error(error.code || error.message); process.exitCode=1; });
'@ | node
  if ($LASTEXITCODE -ne 0) { throw 'Database switch did not complete; current configuration was preserved if connection verification failed.' }
} finally { Pop-Location }
