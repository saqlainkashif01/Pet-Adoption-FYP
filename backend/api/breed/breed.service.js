const pool = require("../../config/database");

module.exports = {
    createBreed: (data, callBack) => {
        pool.query(
            `INSERT INTO breeds (type_id, breed_name) VALUES (?, ?)`,
            [data.animal_id, data.name],
            (err, results) => {
                if (err) return callBack(err);
                return callBack(null, results);
            }
        );
    },

    getBreeds: (callBack) => {
        pool.query(
            `SELECT b.breed_id, b.type_id AS animal_id, b.breed_name AS name, a.type_name AS animal
             FROM breeds b
             LEFT JOIN animaltypes a ON a.type_id = b.type_id
             ORDER BY
               CASE
                 WHEN LOWER(a.type_name) IN ('dog', 'cat') AND LOWER(b.breed_name) = 'mixed breed' THEN 0
                 ELSE 1
               END ASC,
               b.breed_name ASC`,
            [],
            (err, results) => {
                if (err) return callBack(err);
                return callBack(null, results);
            }
        );
    },

    getBreedById: (id, callBack) => {
        pool.query(`SELECT breed_id, type_id AS animal_id, breed_name AS name FROM breeds WHERE breed_id = ?`, [id], (err, results) => {
            if (err) return callBack(err);
            return callBack(null, results[0]);
        });
    },

    updateBreed: (data, callBack) => {
        const fields = [];
        const values = [];
    
        if (data.name !== undefined && data.name !== null) {
            fields.push("breed_name = ?");
            values.push(data.name);
        }
    
        if (data.animal_id !== undefined && data.animal_id !== null) {
            fields.push("type_id = ?");
            values.push(data.animal_id);
        }
    
        // If no updatable fields are provided
        if (fields.length === 0) {
            return callBack(null, { message: "No valid fields provided for update" });
        }
    
        // Always include the WHERE clause
        values.push(data.breed_id);
    
        const sql = `UPDATE breeds SET ${fields.join(", ")} WHERE breed_id = ?`;
    
        pool.query(sql, values, (err, results) => {
            if (err) return callBack(err);
            return callBack(null, results);
        });
    },
    

    deleteBreed: (id, callBack) => {
        pool.query(`DELETE FROM breeds WHERE breed_id = ?`, [id], (err, results) => {
            if (err) return callBack(err);
            return callBack(null, results);
        });
    },

    bulkInsertBreeds: (breedList, callBack) => {
        const values = breedList.map(b => [b.animal_id, b.name]);
        pool.query(
            `INSERT INTO breeds (type_id, breed_name) VALUES ?`,
            [values],
            (err, results) => {
                if (err) return callBack(err);
                return callBack(null, results);
            }
        );
    },
};

