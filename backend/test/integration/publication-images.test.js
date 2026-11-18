const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const jwt = require('jsonwebtoken');
const app = require('../../app');
const db = require('../../config/database').promise();

test('approval publishes for adopters; explicit unpublish hides; photo is accessible with CORS', async () => {
  const server = app.listen(0,'127.0.0.1');
  await new Promise(resolve=>server.once('listening',resolve));
  const base = `http://127.0.0.1:${server.address().port}`;
  const users=[]; let petId, uploaded;
  async function request(route,method,body,token,status=200) {
    const multipart = body instanceof FormData;
    const response = await fetch(base+route,{method,headers:{Authorization:`Bearer ${token}`,
      ...(!multipart&&body?{'Content-Type':'application/json'}:{})},
      body:body?(multipart?body:JSON.stringify(body)):undefined});
    const json=await response.json();
    assert.equal(response.status,status,JSON.stringify(json)); return json.data;
  }
  try {
    const tokens={};
    for(const role of ['Admin','Adopter','Donor']) {
      const [user]=await db.query('INSERT INTO users (name,email,password,role) VALUES (?,?,?,?)',
        ['Publication test',`publication.${role.toLowerCase()}.${Date.now()}@gmail.com`,'unused',role]);
      users.push(user.insertId);
      if(role!=='Admin')await db.query(`INSERT INTO ${role==='Donor'?'donors':'adopters'} (${role==='Donor'?'donor_id':'adopter_id'},name) VALUES (?,'Publication test')`,[user.insertId]);
      tokens[role]=jwt.sign({id:user.insertId},process.env.ACCESS_TOKEN_SECRET,{algorithm:'HS256',expiresIn:'5m'});
    }
    const [breeds]=await db.query('SELECT breed_id,type_id FROM breeds LIMIT 1');
    const pet=await request('/api/pet','POST',{donor_id:users[2],name:'Publication regression',animal_id:breeds[0].type_id,
      breed_id:breeds[0].breed_id,age:1,gender:'Male',is_live:false,description:'Temporary integration fixture',image_url:'/uploads/publication-regression.jpg'},tokens.Donor,201);
    petId=pet.pet_id;
    assert.equal((await request('/api/pet','GET',null,tokens.Adopter)).some(p=>String(p.pet_id)===String(petId)),false);
    const published=await request('/api/pet/'+petId,'PUT',{is_approved:'Approved'},tokens.Admin);
    assert.equal(Number(published.is_live),1);
    assert.ok((await request('/api/pet','GET',null,tokens.Adopter)).some(p=>String(p.pet_id)===String(petId)));
    assert.equal(published.owner_name,'Publication test');
    await request('/api/pet/'+petId,'PUT',{name:'Unauthorized edit'},tokens.Adopter,403);
    await request('/api/pet/'+petId,'DELETE',null,tokens.Adopter,403);
    await request('/api/pet/upload-image/'+petId,'POST',null,tokens.Adopter,403);
    await request('/api/favourite','POST',{pet_id:petId},tokens.Adopter,201);
    await request('/api/favourite','POST',{pet_id:petId},tokens.Adopter);
    await request('/api/favourite','POST',{pet_id:petId},tokens.Admin,201);
    assert.equal((await request('/api/favourite/user/'+users[1],'GET',null,tokens.Adopter)).length,1);
    await request('/api/favourite/pet/'+petId,'DELETE',null,tokens.Adopter);
    assert.equal((await request('/api/favourite/user/'+users[1],'GET',null,tokens.Adopter)).length,0);
    assert.equal((await request('/api/favourite/user/'+users[0],'GET',null,tokens.Admin)).length,1);
    await request('/api/favourite/pet/'+petId,'DELETE',null,tokens.Adopter);
    const form=new FormData();
    form.append('image',new Blob([fs.readFileSync(path.resolve(__dirname,'../../../frontend/assets/svg/dog.png'))],{type:'image/png'}),'dog.png');
    const image=await request('/api/pet/upload-image/'+petId,'POST',form,tokens.Donor);
    const [stored]=await db.query('SELECT image_url FROM pets WHERE pet_id=?',[petId]);
    uploaded=stored[0].image_url;
    await request('/api/pet/'+petId,'PUT',{is_approved:'Approved'},tokens.Admin);
    const listing=await request('/api/pet/'+petId,'GET',null,tokens.Adopter);
    const response=await fetch(listing.image,{headers:{Origin:'http://localhost:8080'}});
    assert.equal(response.status,200);
    assert.equal(response.headers.get('access-control-allow-origin'),'*');
    assert.match(response.headers.get('content-type'),/^image\//);
    const decoded=await require('sharp')(Buffer.from(await response.arrayBuffer())).metadata();
    assert.ok(decoded.width>0&&decoded.height>0);
    await request('/api/pet/'+petId,'PUT',{is_live:false},tokens.Admin);
    assert.equal((await request('/api/pet','GET',null,tokens.Adopter)).some(p=>String(p.pet_id)===String(petId)),false);
    assert.ok((await request('/api/pet','GET',null,tokens.Donor)).some(p=>String(p.pet_id)===String(petId)));
  } finally {
    if(petId){await db.query('DELETE FROM favorites WHERE pet_id=?',[petId]);await db.query('DELETE FROM pets WHERE pet_id=?',[petId]);}
    for(const id of users){await db.query('DELETE FROM adopters WHERE adopter_id=?',[id]);await db.query('DELETE FROM donors WHERE donor_id=?',[id]);await db.query('DELETE FROM users WHERE user_id=?',[id]);}
    if(uploaded){const file=path.resolve(__dirname,'../..',uploaded.replace(/^\//,''));const root=path.resolve(__dirname,'../../uploads')+path.sep;if(file.startsWith(root)&&fs.existsSync(file))fs.unlinkSync(file);}
    await new Promise(resolve=>server.close(resolve));await db.end();require('../../config/logger').close();
  }
});
