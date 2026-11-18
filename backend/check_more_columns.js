const pool = require("./config/database");

const tables = ['animaltypes', 'breeds', 'favorites', 'adoptionrequests'];

async function check() {
    for (const table of tables) {
        try {
            const [results] = await pool.promise().query(`DESCRIBE ${table}`);
            console.log(`\nColumns in ${table}:`);
            console.table(results.map(r => ({ Field: r.Field, Type: r.Type })));
        } catch (err) {
            console.error(`Error describing ${table}:`, err.message);
        }
    }
    process.exit(0);
}

check();
