const { createPool } = require("mysql2"); // Updated to mysql2
require('dotenv').config({ path: require('path').join(__dirname, '../.env') });

const pool = createPool({
    port: process.env.DB_PORT,
    host: process.env.DB_HOST,
    user: process.env.DB_USER,
    password: process.env.DB_PASS,
    database: process.env.MYSQL_DB,
    connectionLimit: 10,
});

module.exports = pool; // Export the pool directly to support callback-based queries used in services
