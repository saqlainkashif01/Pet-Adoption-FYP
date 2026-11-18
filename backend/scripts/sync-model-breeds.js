const metadata = require('../models/pet_recognition_model.json');
const normalize = value => value.toLowerCase().replace(/[^a-z0-9]/g, '');
const display = value => value.replaceAll('_', ' ').replace(/\b\w/g, c => c.toUpperCase());

// Keep stable database IDs. Model output indices remain in the metadata file.
module.exports = async function syncModelBreeds(connection) {
  if (metadata.labels.length !== 37) throw new Error('Expected 37 trained breed labels');
  await connection.beginTransaction();
  try {
    const [types] = await connection.query("SELECT type_id,LOWER(type_name) species FROM animaltypes WHERE LOWER(type_name) IN ('cat','dog')");
    for (const type of types) {
      const labels = metadata.labels.filter(label => label.species === type.species);
      const wanted = new Map(labels.map(label => [normalize(label.breed), display(label.breed)]));
      const [rows] = await connection.query('SELECT breed_id,breed_name FROM breeds WHERE type_id=? ORDER BY breed_id', [type.type_id]);
      const retained = new Map();
      for (const row of rows) {
        const key = normalize(row.breed_name);
        if (wanted.has(key) && !retained.has(key)) {
          retained.set(key, row.breed_id);
          await connection.query('UPDATE breeds SET breed_name=? WHERE breed_id=?', [wanted.get(key), row.breed_id]);
        }
      }
      for (const [key, name] of wanted) {
        if (!retained.has(key)) await connection.query('INSERT INTO breeds (type_id,breed_name) VALUES (?,?)', [type.type_id, name]);
      }
    }
    await connection.commit();
  } catch (error) { await connection.rollback(); throw error; }
};
