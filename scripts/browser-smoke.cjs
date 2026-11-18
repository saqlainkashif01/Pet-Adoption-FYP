// Run against an isolated Chrome started with --remote-debugging-port=9223.
// Uses only the seeded local demo accounts. No real provider operations occur.
const fs = require('node:fs');
const path = require('node:path');
const sharing = process.env.PET_SHARED_TEST === '1' ? JSON.parse(fs.readFileSync(path.join(__dirname,'../.tools/share-session.json'),'utf8')) : null;
const origin = sharing?.publicUrl || 'http://127.0.0.1:8080';
const artifactPrefix = sharing ? 'shared' : 'local-readiness';
const pause = ms => new Promise(resolve => setTimeout(resolve,ms));
(async () => {
  const targets = await fetch('http://127.0.0.1:9223/json/list').then(r => r.json());
  const target = targets.find(t => t.type === 'page');
  if (!target) throw Error('No test Chrome page is available');
  const socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((resolve,reject) => { socket.addEventListener('open',resolve,{once:true}); socket.addEventListener('error',reject,{once:true}); });
  let id = 0;
  const pending = new Map(), errors = [], results = [];
  socket.addEventListener('message',event => {
    const message = JSON.parse(event.data);
    if (message.id && pending.has(message.id)) {
      const item = pending.get(message.id); pending.delete(message.id); clearTimeout(item.timer);
      message.error ? item.reject(Error(message.error.message)) : item.resolve(message.result);
    }
    if (message.method === 'Runtime.exceptionThrown') errors.push(message.params.exceptionDetails.exception?.description || message.params.exceptionDetails.text);
  });
  const send = (method,params={}) => new Promise((resolve,reject) => {
    const requestId = ++id;
    const timer = setTimeout(() => { pending.delete(requestId); reject(Error(`Timed out: ${method}`)); },20000);
    pending.set(requestId,{resolve,reject,timer}); socket.send(JSON.stringify({id:requestId,method,params}));
  });
  const evaluate = async expression => {
    const result = await send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true});
    if (result.exceptionDetails) throw Error(result.exceptionDetails.text);
    return result.result.value;
  };
  const until = async (check,label) => {
    for (let attempt=0;attempt<60;attempt++) { if (await check()) return; await pause(1000); }
    throw Error(`Timed out waiting for ${label}`);
  };
  const click = async (x,y) => {
    await send('Input.dispatchMouseEvent',{type:'mousePressed',x,y,button:'left',clickCount:1});
    await send('Input.dispatchMouseEvent',{type:'mouseReleased',x,y,button:'left',clickCount:1});
  };
  const fill = async (index,text) => {
    const rect = await evaluate(`document.querySelectorAll('input')[${index}].getBoundingClientRect().toJSON()`);
    await click(rect.x+Math.min(80,rect.width/2),rect.y+rect.height/2);
    await pause(500); // Flutter installs its editable input after the focus frame.
    await send('Input.dispatchKeyEvent',{type:'keyDown',key:'a',code:'KeyA',windowsVirtualKeyCode:65,modifiers:2});
    await send('Input.dispatchKeyEvent',{type:'keyUp',key:'a',code:'KeyA',windowsVirtualKeyCode:65,modifiers:2});
    await send('Input.insertText',{text});
    await pause(200);
  };
  try {
    await send('Runtime.enable'); await send('Page.enable');
    await send('Emulation.setDeviceMetricsOverride',{width:1280,height:900,deviceScaleFactor:1,mobile:false});
    for (const [role,expected] of [['adopter','Find Pets'],['donor','Available Pets'],['admin','Admin']]) {
      const errorStart = errors.length;
      await send('Storage.clearDataForOrigin',{origin,storageTypes:'all'});
      if (sharing) {
        await send('Page.navigate',{url:origin+'/share-login'});
        await until(() => evaluate("!!document.querySelector('form input[type=password]')"),'sharing password form');
        await fill(0,sharing.password);
        await evaluate("document.querySelector('form').requestSubmit()");
      } else {
        await send('Page.navigate',{url:origin});
      }
      await until(async () => {
        await evaluate("document.querySelector('flt-semantics-placeholder')?.click()");
        return evaluate("document.querySelectorAll('input').length >= 2");
      },`${role} login form`);
      await fill(0,`demo.${role}@example.com`); await fill(1,'PetAdopt@123');
      await evaluate("[...document.querySelectorAll('[role=button]')].find(x=>x.innerText.trim()==='Log in').click()");
      await until(async () => (await evaluate('document.body.innerText')).includes(expected),`${role} home`);
      await send('Page.reload');
      await pause(1000);
      await until(async () => {
        await evaluate("document.querySelector('flt-semantics-placeholder')?.click()");
        const text=await evaluate('document.body.innerText');
        return text.includes(expected) && !text.includes('Loading...');
      },`${role} saved-session restart`);
      const screenshot = await send('Page.captureScreenshot',{format:'png'});
      fs.writeFileSync(path.join(__dirname,`../artifacts/${artifactPrefix}-chrome-${role}.png`),Buffer.from(screenshot.data,'base64'));
      results.push({role,login:true,home:true,restoredSession:true,exceptions:errors.slice(errorStart)});
      console.log(`${role}: login, home and saved-session restart passed`);
    }
    fs.writeFileSync(path.join(__dirname,`../artifacts/${artifactPrefix}-browser.json`),JSON.stringify({results,errors},null,2));
    if (errors.length) throw Error(`${errors.length} browser runtime exceptions observed`);
  } finally { socket.close(); }
})().catch(error => { console.error(error.message); process.exitCode=1; });
