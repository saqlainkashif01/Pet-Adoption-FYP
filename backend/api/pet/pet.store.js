const pool = require('../../config/database').promise();
const { fileUrl } = require('../common/response');
const select = `SELECT p.*, p.type_id AS animal_id,
  COALESCE(a.type_name, p.category) AS animal,
  COALESCE(b.breed_name, p.breed) AS breed, u.email AS user_email,
  COALESCE(NULLIF(u.name,''),NULLIF(d.name,''),'Pet owner') AS owner_name,
  COALESCE(d.location, '') AS location
  FROM pets p LEFT JOIN animaltypes a ON a.type_id=p.type_id
  LEFT JOIN breeds b ON b.breed_id=p.breed_id
  LEFT JOIN users u ON u.user_id=p.user_id
  LEFT JOIN donors d ON d.donor_id=p.donor_id`;
function present(req, row) {
  if (!row) return row;
  const { parseProfile } = require('../recommendation/profile');
  return { ...row, care_profile: parseProfile(row.care_profile), recognition: parseProfile(row.recognition), image_url: fileUrl(req, row.image_url), image: fileUrl(req, row.image_url) };
}
async function find(id) {
  const [rows] = await pool.query(`${select} WHERE p.pet_id=?`, [id]);
  return rows[0];
}
module.exports = { select, present, find };
