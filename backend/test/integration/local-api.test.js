const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const app = require('../../app');
const db = require('../../config/database').promise();
let server, base;
const users = [], pets = [], uploaded = [];
let meetupId, vaccineId;
const run = Date.now().toString();
const password = 'TestPet@123';
async function api(route, method = 'GET', data, token, expected = 200) {
  const multipart = data instanceof FormData;
  const response = await fetch(base + route, { method,
    headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(!multipart && data ? { 'Content-Type': 'application/json' } : {}) },
    body: data ? (multipart ? data : JSON.stringify(data)) : undefined });
  const body = await response.json();
  assert.equal(response.status, expected, `${method} ${route}: ${JSON.stringify(body)}`);
  return body.data ?? body;
}
async function account(role) {
  const email = `integration.${role.toLowerCase()}.${users.length}.${run}@example.com`;
  const user = await api('/api/users', 'POST', { name: `Integration ${role}`, email, password,
    role, phone_number: `03${crypto.randomInt(100000000,999999999)}`, device_id: `test-${run}` }, null, 201);
  users.push(user.user_id);
  const session = await api('/api/users/login', 'POST', { email, password });
  assert.equal(typeof session.user.user_id, 'string');
  return { id: session.user.user_id, token: session.accessToken, refreshToken: session.refreshToken, email };
}
function imageForm(file = '../../../frontend/assets/svg/dog.png') {
  const data = new FormData();
  data.append('image', new Blob([fs.readFileSync(path.join(__dirname, file))], { type: file.endsWith('.jpg') ? 'image/jpeg' : 'image/png' }), path.basename(file));
  return data;
}
before(async () => {
  assert.equal(process.env.MYSQL_DB, 'pet_adoption_local', 'Integration tests only use the private local database');
  server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});
after(async () => {
  if (meetupId) {
    for (const table of ['meetup_verifications','SecureMeetup','applications','payments','payment_intents','MeetupRequest']) {
      await db.query(`DELETE FROM ${table} WHERE meetup_id=?`, [meetupId]);
    }
  }
  for (const petId of pets) {
    await db.query('DELETE FROM favorites WHERE pet_id=?', [petId]);
    await db.query('DELETE FROM healthinfo WHERE pet_id=?', [petId]);
    await db.query('DELETE FROM pets WHERE pet_id=?', [petId]);
  }
  if (vaccineId) await db.query('DELETE FROM vaccinations WHERE vaccine_id=?', [vaccineId]);
  for (const userId of users) {
    await db.query('DELETE FROM Message WHERE sender_id=? OR receiver_id=?', [userId,userId]);
    for (const table of ['user_verifications','applications','adopter_preferences']) await db.query(`DELETE FROM ${table} WHERE user_id=?`, [userId]);
    await db.query('DELETE FROM adopters WHERE adopter_id=?', [userId]);
    await db.query('DELETE FROM donors WHERE donor_id=?', [userId]);
    await db.query('DELETE FROM refresh_sessions WHERE user_id=?', [userId]);
    await db.query('DELETE FROM users WHERE user_id=?', [userId]);
  }
  for (const file of uploaded) { try { fs.unlinkSync(path.join(__dirname, '../../uploads', file)); } catch {} }
  if (server) await new Promise(resolve => server.close(resolve));
  await db.end(); require('../../config/logger').close();
});
test('real database workflow: accounts, listings, images, favourites, health, meetup, verification and messages', async () => {
  await api('/api/healthz');
  const adopter = await account('Adopter');
  const donor = await account('Donor');
  assert.equal((await api('/api/recommendations','GET',null,adopter.token)).questionnaire_required,true);
  await api('/api/recommendations','GET',null,donor.token,403);
  const outsider = await account('Adopter');
  const admin = await api('/api/users/login', 'POST', { email: 'demo.admin@example.com', password: 'PetAdopt@123' });
  await api('/api/users','POST',{name:'Invalid Admin',email:`admin.${run}@example.com`,password,role:'Admin',phone_number:'03111111111'},null,400);
  await api('/api/users','GET',null,adopter.token,403);
  await api(`/api/users/${donor.id}`,'PUT',{name:'Stolen profile'},adopter.token,403);
  await api(`/api/users/${adopter.id}`,'PUT',{role:'Admin'},adopter.token,403);
  await api(`/api/adopter/${outsider.id}`,'PUT',{name:'Stolen',location:'Other'},adopter.token,403);
  await api(`/api/donor/${donor.id}`,'PUT',{name:'Wrong donor'},adopter.token,403);
  await api('/api/adopter','GET',null,donor.token,403);
  const publicCard = await api(`/api/users/${donor.id}`,'GET',null,adopter.token);
  assert.equal(publicCard.phone_number,undefined);
  assert.equal(publicCard.device_id,undefined);
  const self = await api('/api/users/email','POST',{email:adopter.email},adopter.token);
  assert.equal(self.user_id,adopter.id);
  assert.equal(self.password,undefined);
  await api('/api/users/email','POST',{email:donor.email},adopter.token,403);
  const updatedProfile = await api(`/api/adopter/${adopter.id}`,'PUT',{name:'Updated adopter',location:'Test city'},adopter.token);
  assert.equal(updatedProfile.location,'Test city');
  await api(`/api/users/${adopter.id}`,'PUT',{phone_number:'03123456780',name:null,profile_image:null,role:'Adopter'},adopter.token);
  const savedAccount = await api(`/api/users/${adopter.id}`,'GET',null,adopter.token);
  assert.ok(savedAccount.name,'Mobile partial updates must preserve the existing account name');
  for (const route of ['/api/animal/type','/api/animal/breed','/api/vaccines','/api/diseases','/api/disabilities']) await api(route,'POST',{},donor.token,403);
  const [roleProfiles] = await db.query('SELECT * FROM adopters WHERE adopter_id=?',[adopter.id]);
  assert.equal(roleProfiles.length,1,'Signup creates the role profile');
  const refreshed = await api('/api/users/token','POST',{RefreshToken:adopter.refreshToken});
  await api('/api/users/token','POST',{RefreshToken:adopter.refreshToken},null,401);
  await api('/api/pet','GET',null,refreshed.refreshToken,401);
  await api('/api/pet','GET',null,refreshed.accessToken);
  await api('/api/users/logout','POST',{token:refreshed.refreshToken});
  await api('/api/users/token','POST',{RefreshToken:refreshed.refreshToken},null,401);
  const animalTypes = await api('/api/animal/type', 'GET', null, donor.token);
  const dog = animalTypes.find(item => item.name === 'Dog');
  assert.ok(dog);
  const breeds = await api(`/api/animal/breed/animal/${dog.animal_id}`, 'GET', null, donor.token);
  const badPhoto = new FormData(); badPhoto.append('image',new Blob(['invalid'],{type:'image/png'}),'bad.png');
  await api('/api/recognition','POST',badPhoto,donor.token,400);
  const recognition = await api('/api/recognition','POST',imageForm('../fixtures/samoyed.jpg'),donor.token);
  assert.equal(recognition.model_version,require('../../models/pet_recognition_model.json').version,'The deployed custom model is used by the API');
  assert.equal(recognition.candidates[0].label,'Samoyed');
  assert.equal(recognition.status,'suggested');
  const pet = await api('/api/pet', 'POST', { donor_id: donor.id, name: `Integration ${run}`,
    animal_id: dog.animal_id, breed_id: breeds[0].breed_id, age: 2, gender: 'Male', description: 'Temporary test fixture', is_live: false,
    image_url: '/uploads/integration-dog.jpg',
    recognition_token: recognition.recognition_token,
    care_profile: {size:'small',energy:'calm',children:'yes',cats:'yes',exercise_minutes:15,max_hours_alone:8} }, donor.token, 201);
  pets.push(pet.pet_id);
  assert.equal(typeof pet.pet_id, 'string'); assert.equal(pet.is_live, false); assert.equal(pet.is_approved, 'Pending');
  assert.equal(pet.care_profile.energy,'calm');
  assert.equal(pet.recognition.candidates[0].label,'Samoyed');
  const recognisedImage = await api(`/api/pet/upload-image/${pet.pet_id}`,'POST',imageForm('../fixtures/samoyed.jpg'),donor.token);
  uploaded.push(path.basename(recognisedImage.image_url));
  assert.equal(recognisedImage.recognition.candidates[0].label,'Samoyed');
  const bird = animalTypes.find(item => item.name === 'Bird');
  const birdBreeds = await api(`/api/animal/breed/animal/${bird.animal_id}`, 'GET', null, donor.token);
  const birdPet = await api('/api/pet', 'POST', { donor_id: donor.id, name: `Integration bird ${run}`,
    animal_id: bird.animal_id, breed_id: birdBreeds[0].breed_id, age: 1, gender: 'Male', image_url: '/uploads/integration-bird.jpg' }, donor.token, 201);
  pets.push(birdPet.pet_id);
  assert.equal(birdPet.category, 'bird');
  await api(`/api/pet/${pet.pet_id}`, 'PUT', { name: 'Unauthorized edit' }, adopter.token, 403);
  await api(`/api/pet/${pet.pet_id}`, 'PUT', { care_profile:{energy:'invalid'} }, donor.token,400);
  await api(`/api/pet/${pet.pet_id}`, 'PUT', { care_profile:{energy:'calm'} }, adopter.token,403);
  await api(`/api/users/${donor.id}`,'DELETE',null,admin.accessToken,409);
  await api(`/api/pet/${pet.pet_id}`, 'PUT', { is_approved: 'Approved', is_live: true }, admin.accessToken);
  const image = await api(`/api/pet/upload-image/${pet.pet_id}`, 'POST', imageForm(), donor.token);
  uploaded.push(path.basename(image.image_url));
  assert.deepEqual(image.recognition,{},'Replacing the analysed image removes the old prediction');
  const invalidImage = new FormData();
  invalidImage.append('image',new Blob(['not an image'],{type:'image/png'}),'fake.png');
  await api(`/api/pet/upload-image/${pet.pet_id}`,'POST',invalidImage,donor.token,400);
  assert.equal((await fetch(image.image_url)).status, 200);
  const listings = await api('/api/pet', 'GET', null, adopter.token);
  assert.ok(listings.some(item => item.pet_id === pet.pet_id && item.is_live));
  const favourite = await api('/api/favourite', 'POST', { pet_id: pet.pet_id }, adopter.token, 201);
  assert.equal(favourite.pet.pet_id, pet.pet_id);
  assert.equal((await api(`/api/favourite/user/${adopter.id}`, 'GET', null, adopter.token)).length, 1);
  await api(`/api/favourite/pet/${pet.pet_id}`, 'DELETE', null, adopter.token);
  assert.equal((await api(`/api/favourite/user/${adopter.id}`, 'GET', null, adopter.token)).length, 0);
  const profile = await api(`/api/users/profile/${donor.id}`, 'GET', null, donor.token);
  assert.equal(profile.is_active, true); assert.equal(profile.donor_id, donor.id);
  const vaccine = await api('/api/vaccines', 'POST', { animal_id: dog.animal_id, name: `Integration ${run}`, description: 'Test fixture' }, admin.accessToken);
  vaccineId = vaccine.insertId;
  await api('/api/health', 'POST', { pet_id: pet.pet_id, vaccination_id: vaccineId }, donor.token);
  await api('/api/health','POST',{pet_id:pet.pet_id,vaccination_id:vaccineId},adopter.token,403);
  const health = await api(`/api/health/pet/${pet.pet_id}`, 'GET', null, adopter.token);
  assert.equal(health.vaccination_name, `Integration ${run}`);
  const request = { pet_id:pet.pet_id, donor_id:donor.id, adopter_id:adopter.id, location:'Local test',time:'2026-11-09 10:00:00' };
  await api('/api/meetups','POST',request,adopter.token,409);
  await api('/api/meetups','POST',request,donor.token,409);
  await api('/api/applications','POST',{profession:'Test',reason:'I can care for this pet'},adopter.token,409);
  const preference = {living_space:'apartment',hours_away_per_day:4,activity_level:'sedentary',pet_experience:'first_time',grooming_willingness:'low',monthly_budget:'medium',noise_tolerance:'low',preferred_species:'bird'};
  await api('/api/preference','POST',preference,adopter.token);
  assert.equal((await api('/api/preference','GET',null,adopter.token)).preferred_species,'bird');
  await api('/api/preference','POST',{...preference,preferred_species:'dog',walk_time_minutes:180},adopter.token);
  const suggested = await api('/api/recommendations','GET',null,adopter.token);
  assert.equal(suggested.questionnaire_required,false);
  assert.ok(suggested.items.some(row=>row.pet.pet_id === pet.pet_id && row.match.score > 0));
  assert.ok(!suggested.items.some(row=>row.pet.pet_id === birdPet.pet_id));
  const meetup = await api('/api/meetups', 'POST', { pet_id: pet.pet_id, donor_id: donor.id, adopter_id: adopter.id,
    location: 'Local test', time: '2026-11-03 10:00:00' }, adopter.token, 201);
  meetupId = meetup.meetup_id; assert.ok(meetupId);
  assert.equal(meetup.donor_name,'Integration Donor');
  assert.ok(meetup.pet_name);
  await api(`/api/meetups/${meetupId}`,'GET',null,outsider.token,403);
  assert.equal((await api('/api/meetups','GET',null,outsider.token)).length,0);
  await api(`/api/meetups/${meetupId}`,'PUT',{is_accepted_by_donor:true},adopter.token,403);
  await api(`/api/meetups/${meetupId}`,'PUT',{is_accepted_by_donor:true},donor.token);
  await api(`/api/meetups/${meetupId}`,'PUT',{is_accepted_by_adopter:true},adopter.token);
  await api(`/api/meetups/${meetupId}`,'PUT',{adopter_id:outsider.id},adopter.token,400);
  assert.equal(meetup.is_accepted_by_donor, false);
  const application = await api('/api/applications', 'POST', { meetup_id: meetupId, profession: 'Tester', reason: 'Local integration fixture' }, adopter.token, 201);
  assert.equal(application.user_id, adopter.id);
  assert.equal((await api(`/api/meetup-verifications/${meetupId}`,'GET',null,adopter.token)).application_id,application.application_id,'Submission links the meetup atomically');
  const repeatApplication = await api('/api/applications','POST',{meetup_id:meetupId,profession:'Tester',reason:'Repeated click'},adopter.token,201);
  assert.equal(repeatApplication.application_id,application.application_id,'Repeated submit returns the same application');
  await api('/api/applications','POST',{meetup_id:meetupId,profession:' ',reason:'Blank profession'},adopter.token,400);
  await api(`/api/applications/${application.application_id}`,'PUT',{verification_status:'Rejected'},admin.accessToken);
  const reapply = await api(`/api/applications/${application.application_id}`,'PUT',{meetup_id:meetupId,profession:'Tester',reason:'Corrected application'},adopter.token);
  assert.equal(reapply.verification_status,'Pending');
  assert.equal((await api(`/api/applications/user/${adopter.id}?meetup_id=${meetupId}`,'GET',null,adopter.token)).application_id,application.application_id);
  await api(`/api/applications/user/${adopter.id}?meetup_id=0`,'GET',null,adopter.token,404);
  await api(`/api/applications/user/${adopter.id}?meetup_id=invalid`,'GET',null,adopter.token,400);
  await api(`/api/applications/${application.application_id}`,'GET',null,outsider.token,403);
  await api(`/api/applications/${application.application_id}`,'GET',null,donor.token);
  await api('/api/applications','POST',{meetup_id:meetupId,profession:'Tester',reason:'Stolen'},outsider.token,400);
  const verification = await api('/api/user-verifications', 'POST', { address: 'Fictional test address' }, adopter.token, 201);
  await api(`/api/user-verifications/${verification.verification_id}`,'GET',null,donor.token,403);
  const proof = await api(`/api/users/upload-cnic/${adopter.id}`,'POST',imageForm(),adopter.token);
  const proofUrl = new URL(proof.cnic_pic); uploaded.push(path.basename(proofUrl.pathname));
  assert.equal((await fetch(proofUrl)).status,200,'Authorized response contains a signed document URL');
  assert.equal((await fetch(proofUrl.origin+proofUrl.pathname)).status,403,'Raw identity-document URL is private');
  proofUrl.searchParams.set('signature','0'.repeat(64));
  assert.equal((await fetch(proofUrl)).status,403,'Tampered document signature is rejected');
  await api('/api/meetup-verifications', 'POST', { meetup_id: meetupId, application_id: application.application_id, verification_id: verification.verification_id }, adopter.token, 201);
  await api(`/api/meetup-verifications/${meetupId}`, 'PUT', { adopter_verification_status: 'Approved' }, admin.accessToken);
  const verified = await api(`/api/meetup-verifications/${meetupId}`, 'GET', null, adopter.token);
  assert.equal(verified.adopter_verification_status, 'Approved');
  const secure = await api('/api/secure-meetups', 'POST', { meetup_id: meetupId, phone_number: '03000000000', current_address: 'Fictional test address' }, adopter.token, 201);
  assert.equal(secure.submitted_by, adopter.id);
  const approvedSecure = await api(`/api/secure-meetups/${secure.secure_meetup_id}`,'PUT',{approval:'Valid',current_address:'Admin reviewed'},admin.accessToken);
  assert.equal(approvedSecure.approval,'Valid');
  const resubmitted = await api(`/api/secure-meetups/${secure.secure_meetup_id}`,'PUT',{current_address:'Updated by adopter',approval:'Valid'},adopter.token);
  assert.equal(resubmitted.approval,'Pending','Editing evidence requires a new admin review');
  await api(`/api/secure-meetups/meetup/${meetupId}`,'GET',null,outsider.token,403);
  await api(`/api/secure-meetups/${secure.secure_meetup_id}`,'PUT',{current_address:'Stolen'},outsider.token,403);
  await api(`/api/secure-meetups/${secure.secure_meetup_id}`,'PUT',{current_address:'Changed by donor'},donor.token,403);
  assert.equal((await api('/api/secure-meetups','GET',null,outsider.token)).length,0);
  assert.equal((await api(`/api/secure-meetups/meetup/${meetupId}`, 'GET', null, donor.token)).meetup_id, meetupId);
  const message = await api('/api/messages', 'POST', { sender_id: adopter.id, receiver_id: donor.id, content: `Integration ${run}`, timestamp: '2026-11-02 12:00:00' }, adopter.token);
  assert.ok((await api(`/api/messages/between/${adopter.id}/${donor.id}`, 'GET', null, donor.token)).some(item => item.content === `Integration ${run}`));
  await api('/api/messages','POST',{sender_id:donor.id,receiver_id:adopter.id,content:'Impersonated'},outsider.token,403);
  await api(`/api/messages/between/${adopter.id}/${donor.id}`,'GET',null,outsider.token,403);
  await api(`/api/messages/${message.message_id}`,'PUT',{content:'Changed by recipient'},donor.token,403);
  await api(`/api/messages/${message.message_id}`,'DELETE',null,outsider.token,403);
  assert.equal((await api('/api/messages','GET',null,outsider.token)).length,0);
  const inbox = await api(`/api/messages/user/${donor.id}`,'GET',null,donor.token);
  assert.ok(inbox.some(item => item.user_id === adopter.id && item.last_message === `Integration ${run}`));
  await api(`/api/messages/${message.message_id}`,'PUT',{content:'Updated message'},adopter.token);
  await api(`/api/adopter/${outsider.id}`,'PUT',{is_active:false},admin.accessToken);
  await api('/api/pet','GET',null,outsider.token,403);
  await api('/api/users/login','POST',{email:outsider.email,password},null,403);
  await api(`/api/adopter/${outsider.id}`,'PUT',{is_active:true},admin.accessToken);
  await api('/api/pet','GET',null,outsider.token);
  await api('/api/payment/create-intent', 'POST', { meetup_id: meetupId, amount: 100 }, adopter.token, 503);
  const [payments] = await db.query('SELECT * FROM payments WHERE meetup_id=?', [meetupId]);
  assert.equal(payments.length, 0, 'Missing provider credentials must never fabricate a successful payment');

  // Exercise the real SQL payment workflow with an isolated provider simulator.
  // No external charge is made; provider credentials are restored in finally.
  const paymentFetch = global.fetch;
  const stripeKey = process.env.STRIPE_SECRET_KEY;
  const intentId = `pi_fixture_${run}`;
  let providerStatus = 'requires_payment_method';
  let providerAmount = 10000;
  let creates = 0;
  const fixtureIntent = () => ({ id:intentId,client_secret:`${intentId}_secret_fixture`,status:providerStatus,
    amount:providerAmount,currency:'pkr',livemode:false,metadata:{user_id:adopter.id,meetup_id:meetupId} });
  process.env.STRIPE_SECRET_KEY = 'sk_test_fixture';
  global.fetch = async (url,options) => {
    if (String(url).startsWith('https://api.stripe.com/')) {
      if (options.method === 'POST') {
        creates++;
        assert.match(options.headers['Idempotency-Key'],/^[a-f0-9]{64}$/);
        assert.equal(new URLSearchParams(options.body).get('amount'),'10000');
      }
      return new Response(JSON.stringify(fixtureIntent()),{status:200});
    }
    return paymentFetch(url,options);
  };
  try {
    await api('/api/payment/create-intent','POST',{meetup_id:meetupId,amount:100},outsider.token,403);
    const intent = await api('/api/payment/create-intent','POST',{meetup_id:meetupId,amount:100},adopter.token);
    assert.equal(intent.client_secret,`${intentId}_secret_fixture`);
    await api('/api/payment/create-intent','POST',{meetup_id:meetupId,amount:100},adopter.token);
    assert.equal(creates,1,'Retry reuses the same payment session');
    await api('/api/payment/create-intent','POST',{meetup_id:meetupId,amount:200},adopter.token,409);
    await api('/api/payments','POST',{meetup_id:meetupId,amount:100},adopter.token,409);
    providerStatus = 'succeeded';
    providerAmount = 9999;
    await api('/api/payments','POST',{meetup_id:meetupId,amount:100},adopter.token,409);
    providerAmount = 10000;
    const confirmed = await api('/api/payments','POST',{meetup_id:meetupId,amount:100},adopter.token,201);
    const retry = await api('/api/payments','POST',{meetup_id:meetupId,amount:100},adopter.token,201);
    assert.equal(confirmed.payment_id,retry.payment_id,'Confirmation retries do not duplicate payments');
    const status = await api(`/api/meetup-verifications/${meetupId}`,'GET',null,adopter.token);
    assert.equal(status.payment_status,'Paid');
    assert.equal(status.payment_id,confirmed.payment_id);
    assert.equal((await api(`/api/payments/user/${adopter.id}?meetup_id=${meetupId}`,'GET',null,adopter.token)).payment_id,confirmed.payment_id);
    await api(`/api/payments/user/${adopter.id}?meetup_id=0`,'GET',null,adopter.token,404);
    await api('/api/payment/create-intent','POST',{meetup_id:meetupId,amount:100},adopter.token,409);
    const [saved] = await db.query('SELECT * FROM payments WHERE meetup_id=?',[meetupId]);
    assert.equal(saved.length,1);
  } finally {
    global.fetch = paymentFetch;
    if (stripeKey == null) delete process.env.STRIPE_SECRET_KEY; else process.env.STRIPE_SECRET_KEY = stripeKey;
  }
  const originalFetch = global.fetch;
  const originalKey = process.env.FIREBASE_WEB_API_KEY;
  await db.query('UPDATE users SET firebase_uid=? WHERE user_id=?',['fixture-firebase-id',outsider.id]);
  process.env.FIREBASE_WEB_API_KEY = 'fixture-key';
  global.fetch = async (url,options) => {
    if (String(url).startsWith('https://identitytoolkit.googleapis.com/')) {
      const body = JSON.parse(options.body);
      if (body.password === 'ResetPet@123') return new Response(JSON.stringify({localId:'fixture-firebase-id'}),{status:200});
      return new Response(JSON.stringify({error:{message:'INVALID_LOGIN_CREDENTIALS'}}),{status:400});
    }
    return originalFetch(url,options);
  };
  try {
    await api('/api/users/login','POST',{email:outsider.email,password},null,401);
    const resetSession = await api('/api/users/login','POST',{email:outsider.email,password:'ResetPet@123'});
    assert.equal(resetSession.user.user_id,outsider.id,'Firebase-reset password works on SQL-backed login');
  } finally {
    global.fetch = originalFetch;
    if (originalKey == null) delete process.env.FIREBASE_WEB_API_KEY; else process.env.FIREBASE_WEB_API_KEY = originalKey;
  }
});
