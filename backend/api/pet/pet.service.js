const pool = require("../../config/database");

module.exports = {
    createPet: (data, callBack) => {
        pool.query(
            `INSERT INTO pets (donor_id, name, type_id, breed_id, breed, age, gender, description, image_url, category, status, user_id, created_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW())`,
            [
                data.donor_id,
                data.name,
                data.type_id,
                data.breed_id,
                data.breed,
                data.age,
                data.gender,
                data.description,
                data.image_url,
                data.category,
                data.status || 'available',
                data.user_id
            ],
            (error, results) => {
                if (error) return callBack(error);
                return callBack(null, results);
            }
        );
    },

    getAllPets: callBack => {
        pool.query(`SELECT * FROM pets`, [], (error, results) => {
            if (error) return callBack(error);
            return callBack(null, results);
        });
    },

    getPetById: (id, callBack) => {
        pool.query(`SELECT * FROM pets WHERE pet_id = ?`, [id], (error, results) => {
            if (error) return callBack(error);
            return callBack(null, results[0]);
        });
    },

    deletePet: (pet_id, callBack) => {
        const sql = `DELETE FROM pets WHERE pet_id = ?`;
        pool.query(sql, [pet_id], (error, results) => {
            if (error) return callBack(error);
            return callBack(null, results);
        });
    }
};
