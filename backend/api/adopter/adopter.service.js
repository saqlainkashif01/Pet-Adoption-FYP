const pool = require("../../config/database");

module.exports = {
  createAdopterProfile: (data, callBack) => {
    pool.query(
      `INSERT INTO adopters (adopter_id, name, location, is_active) VALUES (?, ?, ?, ?)`,
      [data.user_id, data.name, data.location, data.is_active],
      (err, results) => {
        if (err) return callBack(err);
        return callBack(null, results);
      }
    );
  },

  getAdopterById: (id, callBack) => {
    pool.query(
      `SELECT * FROM adopters WHERE adopter_id = ?`,
      [id],
      (err, results) => {
        if (err) return callBack(err);
        return callBack(null, results[0]);
      }
    );
  },

  getAllAdopters: (callBack) => {
    pool.query(`SELECT * FROM adopters`, [], (err, results) => {
      if (err) return callBack(err);
      return callBack(null, results);
    });
  },

  updateAdopter: (data, callBack) => {
    pool.query(
      `UPDATE adopters SET name = ?, location = ?, is_active = ? WHERE adopter_id = ?`,
      [data.name, data.location, data.is_active, data.user_id],
      (err, results) => {
        if (err) return callBack(err);
        return callBack(null, results);
      }
    );
  },

  deleteAdopter: (data, callBack) => {
    pool.query(
      `DELETE FROM adopters WHERE adopter_id = ?`,
      [data.user_id],
      (err, results) => {
        if (err) return callBack(err);
        return callBack(null, results);
      }
    );
  },
};
