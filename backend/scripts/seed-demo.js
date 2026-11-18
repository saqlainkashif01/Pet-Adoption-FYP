const fs = require('fs');
const path = require('path');
const db = require('../config/database').promise();
const bcrypt = require('bcrypt');
const password = 'PetAdopt@123';

async function main() {
  if (process.env.MYSQL_DB !== 'pet_adoption_local') throw new Error('Demo seeding is restricted to pet_adoption_local');
  const users = {};
  for (const [role, phone] of [['Adopter','03000000001'], ['Donor','03000000002'], ['Admin','03000000003']]) {
    const email = `demo.${role.toLowerCase()}@example.com`;
    let [rows] = await db.query('SELECT user_id FROM users WHERE email=?', [email]);
    if (!rows.length) {
      await db.query('INSERT INTO users (name,email,password,phone_number,role,device_id) VALUES (?,?,?,?,?,?)',
        [`Demo ${role}`, email, await bcrypt.hash(password, 10), phone, role, `local-demo-${role}`]);
      [rows] = await db.query('SELECT user_id FROM users WHERE email=?', [email]);
    }
    users[role] = rows[0].user_id;
  }
  await db.query("INSERT IGNORE INTO adopters (adopter_id,name,location,is_active) VALUES (?, 'Demo Adopter','Lahore',1)", [users.Adopter]);
  await db.query("INSERT IGNORE INTO donors (donor_id,name,location,is_active) VALUES (?, 'Demo Donor','Lahore',1)", [users.Donor]);
  for (const [animal, breed, name, image, age] of [
    ['Dog', 'Labrador Retriever', 'Milo (Demo)', 'dog.png', 2],
    ['Cat', 'Persian', 'Luna (Demo)', 'cat.png', 1],
    ['Bird', 'Budgerigar', 'Kiwi (Demo)', 'animal.png', 1],
  ]) {
    let [types] = await db.query('SELECT type_id FROM animaltypes WHERE type_name=?', [animal]);
    if (!types.length) {
      const [result] = await db.query('INSERT INTO animaltypes (type_name) VALUES (?)', [animal]);
      types = [{ type_id: result.insertId }];
    }
    const typeId = types[0].type_id;
    let [breeds] = await db.query('SELECT breed_id FROM breeds WHERE type_id=? AND breed_name=?', [typeId, breed]);
    if (!breeds.length) {
      const [result] = await db.query('INSERT INTO breeds (type_id,breed_name) VALUES (?,?)', [typeId, breed]);
      breeds = [{ breed_id: result.insertId }];
    }
    const destination = path.join(__dirname, '../uploads', `demo-${image}`);
    fs.mkdirSync(path.dirname(destination), { recursive: true });
    fs.copyFileSync(path.join(__dirname, '../../frontend/assets/svg', image), destination);
    const [existing] = await db.query('SELECT pet_id FROM pets WHERE user_id=? AND name=?', [users.Donor, name]);
    if (!existing.length) await db.query(`INSERT INTO pets
      (name,category,breed,breed_id,age,gender,description,image_url,status,donor_id,type_id,user_id,is_approved,is_live)
      VALUES (?,?,?,?,?,'Male',?,?,'available',?,?,?,'Approved',1)`,
      [name, animal.toLowerCase(), breed, breeds[0].breed_id, age,
        'Fictional sample listing for local project testing.', `/uploads/demo-${image}`, users.Donor, typeId, users.Donor]);
    const demoCare = animal === 'Dog'
      ? {size:'large',energy:'playful',grooming:'moderate',noise:'medium',care_budget:'medium',experience:'some',children:'yes',cats:'unknown',dogs:'yes',apartment:'unknown',exercise_minutes:60,max_hours_alone:4}
      : animal === 'Cat'
      ? {size:'small',energy:'calm',grooming:'high',noise:'low',care_budget:'medium',experience:'first_time',children:'unknown',cats:'yes',dogs:'unknown',apartment:'yes',exercise_minutes:null,max_hours_alone:6}
      : {size:'small',energy:'playful',grooming:'low',noise:'medium',care_budget:'low',experience:'some',children:'unknown',cats:'no',dogs:'unknown',apartment:'yes',exercise_minutes:null,max_hours_alone:4};
    await db.query('UPDATE pets SET care_profile=? WHERE user_id=? AND name=? AND care_profile IS NULL',[JSON.stringify(demoCare),users.Donor,name]);
  }
  await db.query(`INSERT IGNORE INTO adopter_preferences
    (user_id,living_space,hours_away_per_day,activity_level,pet_experience,grooming_willingness,monthly_budget,noise_tolerance,is_completed)
    VALUES (?,'house_small_yard',4,'moderate','some','moderate','medium','medium',TRUE)`, [users.Adopter]);
  for (const email of ['saqlain12@gmail.com', 'saqlain15@gmail.com', 'demo.donor@example.com', 'demo.adopter@example.com']) {
    const [u] = await db.query('SELECT user_id FROM users WHERE email=?', [email]);
    if (u.length) {
      await db.query(`INSERT INTO user_verifications (user_id, address, verification_status)
        VALUES (?, 'Lahore, Pakistan', 'Approved')
        ON DUPLICATE KEY UPDATE verification_status='Approved'`, [u[0].user_id]);
    }
  }
  console.log('Local demo users and three sample listings are ready.');
  console.log('Accounts: demo.adopter@example.com / demo.donor@example.com / demo.admin@example.com');
  console.log('Demo password: PetAdopt@123');
}
main().catch(error => { console.error('Demo setup failed:', error.code || error.message); process.exitCode = 1; }).finally(() => db.end());
