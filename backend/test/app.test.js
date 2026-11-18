const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../app');
let server;
let base;
async function start() {
  if (!server) {
    server = app.listen(0, '127.0.0.1');
    await new Promise(resolve => server.once('listening', resolve));
    base = `http://127.0.0.1:${server.address().port}`;
  }
}
before(async () => {
  await start();
});
after(async () => {
  await new Promise(resolve => server.close(resolve));
  await require('../config/database').promise().end();
  require('../config/logger').close();
});
test('discovery endpoints require authentication', async () => {
  await start();
  for (const [route,method] of [['/api/recommendations','GET'],['/api/recognition','POST'],['/api/locations/search?q=Lahore','GET'],['/api/transfer-payments','GET']]) {
    const response = await fetch(base + route,{method});
    assert.equal(response.status,401);
  }
});
test('API reports availability', async () => {
  const response = await fetch(`${base}/api`);
  assert.equal(response.status, 200);
  assert.equal((await response.json()).success, true);
});
test('preference endpoint reaches authentication before the fallback', async () => {
  const response = await fetch(`${base}/api/preference`);
  assert.equal(response.status, 401);
});
test('pet listings require authentication', async () => {
  const response = await fetch(`${base}/api/pet`);
  assert.equal(response.status, 401);
});
test('unknown endpoint returns JSON 404', async () => {
  const response = await fetch(`${base}/api/unknown`);
  assert.equal(response.status, 404);
  assert.equal((await response.json()).success, false);
});
test('Flutter user update URL reaches authentication', async () => {
  const response = await fetch(`${base}/api/users/1`, {
    method: 'PUT', headers: { 'Content-Type': 'application/json' }, body: '{}',
  });
  assert.equal(response.status, 401);
});
test('signup accepts the special characters offered by the app and rejects oversized passwords', () => {
  const { user } = require('../validation/users/user.schema');
  const account = { name:'Test user',email:'test@gmail.com',phone_number:'03123456789',role:'Adopter' };
  assert.equal(user.validate({...account,password:'TestPet?123'}).error,undefined);
  assert.ok(user.validate({...account,password:'TestPet?123'+'a'.repeat(72)}).error);
});
test('signup and login reject non-Gmail addresses before account creation or authentication', async () => {
  for (const email of ['adopter@gmil.com', 'name@yahoo.com', '@gmail.com', 'name@gmail.com.evil.com']) {
    for (const route of ['/api/users', '/api/users/login']) {
      const response = await fetch(base + route, { method:'POST', headers:{'Content-Type':'application/json'},
        body:JSON.stringify({name:'Invalid email', email, password:'TestPet@123', phone_number:'03123456789',role:'Adopter'}) });
      assert.equal(response.status,400,route+' '+email);
    }
  }
});
