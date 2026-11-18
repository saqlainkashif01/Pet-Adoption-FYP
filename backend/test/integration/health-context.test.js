const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../../app');
const db = require('../../config/database').promise();
const jwt = require('jsonwebtoken');

test('new pet health form receives its species and saves unconfirmed fields as null', async () => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}/api/health`;
  let userId, petId;
  try {
    const [breeds] = await db.query("SELECT b.breed_id,b.type_id FROM breeds b JOIN animaltypes a ON a.type_id=b.type_id WHERE LOWER(a.type_name)='dog' LIMIT 1");
    const breed = breeds[0];
    const [user] = await db.query("INSERT INTO users (name,email,password,role) VALUES ('Health regression',?,'unused','Donor')", [`health.test.${Date.now()}@gmail.com`]);
    userId = user.insertId;
    await db.query("INSERT INTO donors (donor_id,name) VALUES (?,'Health regression')", [userId]);
    const [pet] = await db.query("INSERT INTO pets (donor_id,user_id,name,type_id,breed_id,breed,age,gender,description,category,is_approved,is_live) VALUES (?,?,'Health regression',?,?,'Test',1,'Male','','dog','Pending',0)", [userId,userId,breed.type_id,breed.breed_id]);
    petId = pet.insertId;
    const token = jwt.sign({id:userId}, process.env.ACCESS_TOKEN_SECRET, {algorithm:'HS256',expiresIn:'5m'});
    const headers = {Authorization:`Bearer ${token}`, 'Content-Type':'application/json'};
    let response = await fetch(`${base}/pet/${petId}`, {headers});
    assert.equal(response.status,200);
    let result = (await response.json()).data;
    assert.equal(String(result.animal_id),String(breed.type_id));
    assert.equal(result.animal_name.toLowerCase(),'dog');
    assert.equal(String(result.pet_id),String(petId));
    response = await fetch(base, {method:'POST',headers,body:JSON.stringify({pet_id:petId})});
    assert.equal(response.status,200);
    response = await fetch(`${base}/pet/${petId}`, {headers});
    result = (await response.json()).data;
    assert.ok(result.health_id);
    assert.equal(String(result.animal_id),String(breed.type_id));
    assert.equal(result.disease_id,null);
    assert.equal(result.disability_id,null);
    assert.equal(result.vaccination_id,null);
  } finally {
    if (petId) { await db.query('DELETE FROM healthinfo WHERE pet_id=?',[petId]); await db.query('DELETE FROM pets WHERE pet_id=?',[petId]); }
    if (userId) { await db.query('DELETE FROM donors WHERE donor_id=?',[userId]); await db.query('DELETE FROM users WHERE user_id=?',[userId]); }
    await new Promise(resolve => server.close(resolve));
    await db.end();
    require('../../config/logger').close();
  }
});
