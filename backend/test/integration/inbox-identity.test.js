const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const app=require('../../app'),db=require('../../config/database').promise();
const jwt=require('jsonwebtoken');
test('named conversation recipients, global payment inbox, donor verification and owner/admin-only CNIC access',async()=>{
 const server=app.listen(0,'127.0.0.1');await new Promise(r=>server.once('listening',r));const base=`http://127.0.0.1:${server.address().port}`;
 const users=[],tokens={},documents=[];let requestId,petId,meetupId,paymentId;
 async function api(route,method,body,actor,status=200){
  const multipart=body instanceof FormData;const response=await fetch(base+route,{method,headers:{...(actor?{Authorization:`Bearer ${tokens[actor]}`} :{}),...(!multipart&&body?{'Content-Type':'application/json'}:{})},body:body?(multipart?body:JSON.stringify(body)):undefined});
  const json=await response.json();assert.equal(response.status,status,`${method} ${route}: ${JSON.stringify(json)}`);return json.data;
 }
 function image(reference){const form=new FormData();if(reference)form.append('transaction_reference',reference);form.append('image',new Blob([fs.readFileSync(path.resolve(__dirname,'../../../frontend/assets/svg/dog.png'))],{type:'image/png'}),'fixture.png');return form;}
 const invoice={amount:1500,method:'jazzcash',account_title:'TEST FIXTURE',account_number:'TEST ACCOUNT',bank_name:'TEST ONLY',instructions:'No real transfer; automated test'};
 try{
  for(const actor of ['Donor','Adopter','Admin','Outsider']){const role=actor==='Outsider'?'Adopter':actor;
   const [u]=await db.query('INSERT INTO users (name,email,password,role) VALUES (?,?,?,?)',[`Inbox ${actor}`,`inbox.${actor.toLowerCase()}.${Date.now()}@gmail.com`,'unused',role]);users.push(u.insertId);tokens[actor]=jwt.sign({id:u.insertId},process.env.ACCESS_TOKEN_SECRET,{expiresIn:'5m'});
   if(role!=='Admin')await db.query(`INSERT INTO ${role==='Donor'?'donors':'adopters'} (${role==='Donor'?'donor_id':'adopter_id'},name) VALUES (?,?)`,[u.insertId,`Inbox ${actor}`]);
  }
  assert.equal((await api('/api/transfer-payments/recipients','GET',null,'Donor')).length,0);
  await api('/api/transfer-payments','POST',{...invoice,adopter_id:users[1]},'Donor',403);
  await api('/api/messages','POST',{receiver_id:users[0],content:'Interested in adopting your pet'},'Adopter');
  const recipients=await api('/api/transfer-payments/recipients','GET',null,'Donor');assert.equal(recipients.length,1);assert.equal(String(recipients[0].user_id),String(users[1]));assert.equal(recipients[0].name,'Inbox Adopter');
  await api('/api/transfer-payments','POST',{...invoice,adopter_id:users[3]},'Donor',403);
  const request=await api('/api/transfer-payments','POST',{...invoice,adopter_id:users[1]},'Donor',201);requestId=request.request_id;assert.equal(request.meetup_id,null);
  await api('/api/transfer-payments','POST',{...invoice,adopter_id:users[1]},'Donor',409);
  const inbox=await api('/api/transfer-payments','GET',null,'Adopter');const received=inbox.find(r=>String(r.request_id)===String(requestId));assert.ok(received);assert.equal(received.donor_name,'Inbox Donor');assert.equal(received.adopter_name,'Inbox Adopter');
  assert.equal((await api('/api/transfer-payments','GET',null,'Outsider')).length,0);
  const proof=await api(`/api/transfer-payments/${requestId}/receipt`,'POST',image('DIRECT-'+Date.now()),'Adopter');documents.push(new URL(proof.receipt_url).pathname);
  assert.equal((await fetch(proof.receipt_url)).status,403);
  for(const actor of ['Donor','Adopter','Admin'])assert.equal((await fetch(proof.receipt_url,{headers:{Authorization:`Bearer ${tokens[actor]}`}})).status,200);
  assert.equal((await fetch(proof.receipt_url,{headers:{Authorization:`Bearer ${tokens.Outsider}`}})).status,403);
  const verified=await api(`/api/transfer-payments/${requestId}/review`,'POST',{status:'Verified',confirmed_funds_received:true},'Admin');paymentId=verified.payment_id;assert.ok(paymentId);assert.equal(verified.status,'Verified');
  const [ledger]=await db.query('SELECT * FROM payments WHERE payment_id=?',[paymentId]);assert.equal(ledger[0].meetup_id,null);assert.equal(ledger[0].user_id,users[1]);
  let adopterIdentity;
  for(const actor of ['Donor','Adopter']){
   const index=actor==='Donor'?0:1;
   await api('/api/user-verifications','POST',{address:`Own ${actor} address in Lahore`,user_id:users[1]},actor,201);
   const front=await api(`/api/users/upload-cnic/${users[index]}`,'POST',image(),actor);documents.push(new URL(front.cnic_pic).pathname);
   const back=await api(`/api/users/upload-cnic-back/${users[index]}`,'POST',image(),actor);documents.push(new URL(back.cnic_back_pic).pathname);
   assert.equal(String(back.user_id),String(users[index]));assert.equal(back.verification_status,'Pending');
   if(actor==='Adopter')adopterIdentity=back;
   const approved=await api(`/api/user-verifications/${back.verification_id}`,'PUT',{verification_status:'Approved'},'Admin');assert.equal(approved.verification_status,'Approved');
  }
  await api(`/api/user-verifications/user/${users[1]}`,'GET',null,'Donor',403);
  await api(`/api/user-verifications/${adopterIdentity.verification_id}`,'GET',null,'Donor',403);
  for(const actor of ['Adopter','Admin'])assert.equal((await fetch(adopterIdentity.cnic_pic,{headers:{Authorization:`Bearer ${tokens[actor]}`}})).status,200);
  for(const actor of ['Donor','Outsider'])assert.equal((await fetch(adopterIdentity.cnic_pic,{headers:{Authorization:`Bearer ${tokens[actor]}`}})).status,403);
  assert.equal((await fetch(adopterIdentity.cnic_pic)).status,403);
  const [breeds]=await db.query('SELECT breed_id,type_id FROM breeds LIMIT 1');
  const [pet]=await db.query("INSERT INTO pets (donor_id,user_id,name,type_id,breed_id,breed,age,gender,description,category,is_approved,is_live) VALUES (?,?,'Identity fixture',?,?,'Test',1,'Male','','cat','Approved',1)",[users[0],users[0],breeds[0].type_id,breeds[0].breed_id]);petId=pet.insertId;
  const [meetup]=await db.query("INSERT INTO MeetupRequest (pet_id,donor_id,adopter_id,location,time) VALUES (?,?,?,'Public test place',NOW())",[petId,users[0],users[1]]);meetupId=meetup.insertId;
  await db.query('INSERT INTO SecureMeetup (meetup_id,submitted_by,adopter_id_front_url,adopter_id_back_url) VALUES (?,?,?,?)',[meetupId,users[1],new URL(adopterIdentity.cnic_pic).pathname,new URL(adopterIdentity.cnic_back_pic).pathname]);
  const summary=await api('/api/secure-meetups/meetup/'+meetupId,'GET',null,'Donor');assert.equal(summary.adopter_id_front_url,undefined);assert.equal(summary.adopter_id_back_url,undefined);
  const adminView=await api('/api/secure-meetups/meetup/'+meetupId,'GET',null,'Admin');assert.ok(adminView.adopter_id_front_url);
 }finally{
  if(meetupId){await db.query('DELETE FROM SecureMeetup WHERE meetup_id=?',[meetupId]);await db.query('DELETE FROM MeetupRequest WHERE meetup_id=?',[meetupId]);}
  if(petId)await db.query('DELETE FROM pets WHERE pet_id=?',[petId]);
  if(requestId)await db.query('DELETE FROM transfer_payment_requests WHERE request_id=?',[requestId]);if(paymentId)await db.query('DELETE FROM payments WHERE payment_id=?',[paymentId]);
  for(const id of users){await db.query('DELETE FROM Message WHERE sender_id=? OR receiver_id=?',[id,id]);await db.query('DELETE FROM user_verifications WHERE user_id=?',[id]);await db.query('DELETE FROM donors WHERE donor_id=?',[id]);await db.query('DELETE FROM adopters WHERE adopter_id=?',[id]);await db.query('DELETE FROM users WHERE user_id=?',[id]);}
  for(const file of documents){const root=path.resolve(__dirname,'../../uploads')+path.sep,target=path.resolve(__dirname,'../..',file.replace(/^\//,''));if(target.startsWith(root)&&fs.existsSync(target))fs.unlinkSync(target);}
  await new Promise(r=>server.close(r));await db.end();require('../../config/logger').close();
 }
});
