const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const app=require('../../app');
const db=require('../../config/database').promise();
const jwt=require('jsonwebtoken');

test('private manual transfer workflow: donor invoice, adopter evidence, admin review and payment ledger',async()=>{
 const server=app.listen(0,'127.0.0.1');await new Promise(r=>server.once('listening',r));
 const base=`http://127.0.0.1:${server.address().port}`;
 const users=[],meetups=[],requests=[],files=[];let petId;
 const token={};const run=Date.now().toString();
 async function api(route,method,body,role,expected=200){
  const multipart=body instanceof FormData;
  const res=await fetch(base+route,{method,headers:{...(role?{Authorization:`Bearer ${token[role]}`} :{}),...(!multipart&&body?{'Content-Type':'application/json'}:{})},body:body?(multipart?body:JSON.stringify(body)):undefined});
  const json=await res.json();assert.equal(res.status,expected,`${method} ${route}: ${JSON.stringify(json)}`);return json.data;
 }
 function proof(reference){const form=new FormData();form.append('transaction_reference',reference);form.append('image',new Blob([fs.readFileSync(path.resolve(__dirname,'../../../frontend/assets/svg/dog.png'))],{type:'image/png'}),'test-receipt.png');return form;}
 try{
  for(const role of ['Donor','Adopter','Admin','Outsider']){
   const actual=role==='Outsider'?'Adopter':role;
   const [u]=await db.query('INSERT INTO users (name,email,password,role) VALUES (?,?,?,?)',[`Transfer ${role}`,`transfer.${role.toLowerCase()}.${run}@gmail.com`,'unused',actual]);
   users.push(u.insertId);token[role]=jwt.sign({id:u.insertId},process.env.ACCESS_TOKEN_SECRET,{expiresIn:'5m'});
   if(actual!=='Admin')await db.query(`INSERT INTO ${actual==='Donor'?'donors':'adopters'} (${actual==='Donor'?'donor_id':'adopter_id'},name) VALUES (?,?)`,[u.insertId,`Transfer ${role}`]);
  }
  await db.query("INSERT INTO user_verifications (user_id, verification_status, address) VALUES (?, 'Approved', 'Test Address')", [users[0]]);
  const [breeds]=await db.query('SELECT breed_id,type_id FROM breeds LIMIT 1');
  const [pet]=await db.query("INSERT INTO pets (donor_id,user_id,name,type_id,breed_id,breed,age,gender,description,category,is_approved,is_live) VALUES (?,?,'Transfer fixture',?,?,'Test',1,'Male','','cat','Approved',1)",[users[0],users[0],breeds[0].type_id,breeds[0].breed_id]);petId=pet.insertId;
  async function meetup(){const [m]=await db.query("INSERT INTO MeetupRequest (pet_id,donor_id,adopter_id,location,time,is_accepted_by_donor,is_accepted_by_adopter) VALUES (?,?,?,'Test public place',DATE_ADD(NOW(),INTERVAL 2 DAY),1,1)",[petId,users[0],users[1]]);meetups.push(m.insertId);return m.insertId;}
  const invoice=id=>({meetup_id:id,amount:1000,method:'bank',bank_name:'TEST ONLY',account_title:'TEST FIXTURE',account_number:'TEST-NOT-A-REAL-ACCOUNT',instructions:'Automated test only; no real funds transferred',status:'Verified'});
  await db.query(`INSERT INTO adopter_preferences
   (user_id,living_space,hours_away_per_day,activity_level,pet_experience,grooming_willingness,monthly_budget,noise_tolerance,is_completed)
   VALUES (?,'house_small_yard',2,'moderate','some','moderate','medium','medium',1)`,[users[1]]);
  const body={pet_id:petId,donor_id:users[0],adopter_id:users[1],location:'Test public place',time:new Date(Date.now()+86400000).toISOString(),is_accepted_by_donor:true,is_accepted_by_adopter:false};
  await db.query("INSERT INTO Message (sender_id,receiver_id,content) VALUES (?,?,'Payment test conversation')",[users[1],users[0]]);
  await api('/api/meetups','POST',{...body,is_accepted_by_adopter:true},'Donor',403);
  const created=await api('/api/meetups','POST',body,'Donor',201);
  const m1=created.meetup_id;meetups.push(m1);
  assert.equal(Number(created.is_accepted_by_donor),1);assert.equal(Number(created.is_accepted_by_adopter),0);
  await api('/api/meetups/'+m1,'PUT',{is_accepted_by_adopter:true},'Adopter');
  await api('/api/transfer-payments','GET',null,null,401);
  await api('/api/transfer-payments','POST',invoice(m1),'Adopter',403);
  const first=await api('/api/transfer-payments','POST',invoice(m1),'Donor',201);requests.push(first.request_id);
  assert.equal(first.status,'Requested');assert.equal(Number(first.amount),1000);
  await api('/api/transfer-payments','POST',invoice(m1),'Donor',409);
  assert.equal((await api('/api/transfer-payments','GET',null,'Outsider')).length,0);
  assert.equal((await api('/api/transfer-payments?meetup_id='+m1,'GET',null,'Adopter')).length,1);
  await api(`/api/transfer-payments/${first.request_id}/receipt`,'POST',proof('TEST-'+run),'Outsider',403);
  await api(`/api/transfer-payments/${first.request_id}/review`,'POST',{status:'Verified',confirmed_funds_received:true},'Admin',409);
  const submitted=await api(`/api/transfer-payments/${first.request_id}/receipt`,'POST',proof('TEST-'+run),'Adopter');
  assert.equal(submitted.status,'Submitted');
  const [stored]=await db.query('SELECT receipt_path FROM transfer_payment_requests WHERE request_id=?',[first.request_id]);files.push(stored[0].receipt_path);
  assert.equal((await fetch(base+stored[0].receipt_path)).status,403);
  assert.equal((await fetch(submitted.receipt_url,{headers:{Authorization:`Bearer ${token.Adopter}`}})).status,200);
  await api(`/api/transfer-payments/${first.request_id}/review`,'POST',{status:'Verified',confirmed_funds_received:true},'Adopter',403);
  await api(`/api/transfer-payments/${first.request_id}/review`,'POST',{status:'Verified'},'Admin',400);
  const verified=await api(`/api/transfer-payments/${first.request_id}/review`,'POST',{status:'Verified',confirmed_funds_received:true},'Admin');assert.equal(verified.status,'Verified');
  await api(`/api/transfer-payments/${first.request_id}/review`,'POST',{status:'Verified',confirmed_funds_received:true},'Admin',409);
  const [payments]=await db.query('SELECT * FROM payments WHERE meetup_id=?',[m1]);assert.equal(payments.length,1);assert.equal(payments[0].amount,1000);
  const [verification]=await db.query('SELECT payment_status,payment_id FROM meetup_verifications WHERE meetup_id=?',[m1]);assert.equal(verification[0].payment_status,'Paid');assert.equal(verification[0].payment_id,payments[0].payment_id);
  const m2=await meetup();const second=await api('/api/transfer-payments','POST',invoice(m2),'Donor',201);requests.push(second.request_id);
  await api(`/api/transfer-payments/${second.request_id}/receipt`,'POST',proof('TEST-'+run),'Adopter',409);
  await api(`/api/transfer-payments/${second.request_id}/receipt`,'POST',proof('TEST-SECOND-'+run),'Adopter');
  const [stored2]=await db.query('SELECT receipt_path FROM transfer_payment_requests WHERE request_id=?',[second.request_id]);files.push(stored2[0].receipt_path);
  await api(`/api/transfer-payments/${second.request_id}/review`,'POST',{status:'Rejected'},'Admin',400);
  const rejected=await api(`/api/transfer-payments/${second.request_id}/review`,'POST',{status:'Rejected',rejection_reason:'Test: could not confirm settlement'},'Admin');assert.equal(rejected.status,'Rejected');
  const [unpaid]=await db.query('SELECT payment_id FROM payments WHERE meetup_id=?',[m2]);assert.equal(unpaid.length,0);
  await api('/api/meetups/'+m2,'DELETE',null,'Donor',409);
 }finally{
  for(const id of requests)await db.query('DELETE FROM transfer_payment_requests WHERE request_id=?',[id]);
  for(const id of meetups){await db.query('DELETE FROM meetup_verifications WHERE meetup_id=?',[id]);await db.query('DELETE FROM payments WHERE meetup_id=?',[id]);await db.query('DELETE FROM MeetupRequest WHERE meetup_id=?',[id]);}
  if(petId)await db.query('DELETE FROM pets WHERE pet_id=?',[petId]);
  for(const id of users){await db.query('DELETE FROM Message WHERE sender_id=? OR receiver_id=?',[id,id]);await db.query('DELETE FROM adopter_preferences WHERE user_id=?',[id]);await db.query('DELETE FROM donors WHERE donor_id=?',[id]);await db.query('DELETE FROM adopters WHERE adopter_id=?',[id]);await db.query('DELETE FROM users WHERE user_id=?',[id]);}
  for(const file of files){const root=path.resolve(__dirname,'../../uploads')+path.sep;const target=path.resolve(__dirname,'../..',file.replace(/^\//,''));if(target.startsWith(root)&&fs.existsSync(target))fs.unlinkSync(target);}
  await new Promise(r=>server.close(r));await db.end();require('../../config/logger').close();
 }
});
