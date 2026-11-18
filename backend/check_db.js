const pool = require("./config/database");

pool.query("SHOW TABLES", (err, results) => {
    if (err) {
        console.error("Error showing tables:", err);
        process.exit(1);
    }
    console.log("Tables in database:");
    console.log(JSON.stringify(results, null, 2));
    process.exit(0);
});
