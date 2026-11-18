// Private, temporary browser-testing gateway. The API/database stay on loopback.
const express = require('../backend/node_modules/express');
const http = require('node:http');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const statePath = path.join(root, '.tools/share-session.json');
const state = {
  password: crypto.randomBytes(12).toString('base64url'),
  cookie: crypto.randomBytes(32).toString('hex'),
  expiresAt: Date.now() + 8 * 60 * 60 * 1000,
  gatewayPid: process.pid,
};
fs.writeFileSync(statePath, JSON.stringify(state, null, 2));
const app = express();
app.disable('x-powered-by');
app.use((req,res,next) => { res.set('Cache-Control','no-store'); res.set('X-Content-Type-Options','nosniff'); next(); });
const equal = (a,b) => typeof a === 'string' && Buffer.byteLength(a) === Buffer.byteLength(b) && crypto.timingSafeEqual(Buffer.from(a),Buffer.from(b));
const loginPage = '<!doctype html><html><meta name="viewport" content="width=device-width,initial-scale=1"><title>Pet Adoption — private test</title><body style="font:18px system-ui;max-width:420px;margin:15vh auto;padding:24px"><h1>Pet Adoption</h1><p>Enter the sharing password provided by your friend.</p><form method="post" action="/share-login"><input name="password" type="password" required autocomplete="current-password" placeholder="Sharing password" style="padding:12px;width:90%"><p><button style="padding:12px 24px">Open application</button></p></form></body></html>';
app.get('/share-login',(req,res) => res.type('html').send(loginPage));
const attempts = new Map();
app.post('/share-login',express.urlencoded({extended:false,limit:'2kb'}),(req,res) => {
  const ip = req.get('cf-connecting-ip') || req.socket.remoteAddress;
  const previous = attempts.get(ip);
  const attempt = previous && previous.until > Date.now() ? previous : {count:0,until:Date.now()+600000};
  if (++attempt.count > 10) return res.status(429).send('Too many attempts. Try again in ten minutes.');
  attempts.set(ip,attempt);
  if (Date.now()>state.expiresAt) return res.status(410).send('This testing session has expired.');
  if (!equal(req.body.password,state.password)) return res.status(401).type('html').send(loginPage+'<p>Incorrect sharing password.</p>');
  attempts.delete(ip);
  const secure = req.get('x-forwarded-proto') === 'https';
  res.setHeader('Set-Cookie',`pet_share=${state.cookie}; HttpOnly; SameSite=Lax; Path=/; Max-Age=28800${secure ? '; Secure' : ''}`);
  return res.redirect('/');
});
app.use((req,res,next) => {
  const cookie = /(?:^|;\s*)pet_share=([^;]*)/.exec(req.get('cookie') || '')?.[1];
  if (Date.now()>state.expiresAt) return res.status(410).send('This testing session has expired.');
  if (equal(cookie,state.cookie)) return next();
  if (req.path.startsWith('/api/') || req.path.startsWith('/uploads/')) return res.status(401).json({success:false,message:'Open the shared link and enter its sharing password first.'});
  return res.redirect('/share-login');
});
app.use((req,res,next) => {
  if (!req.path.startsWith('/api/') && !req.path.startsWith('/uploads/')) return next();
  const publicHost = req.get('host');
  const publicProtocol = req.get('x-forwarded-proto') === 'https' ? 'https' : 'http';
  const headers = {...req.headers,host:publicHost};
  delete headers.cookie;
  delete headers['accept-encoding'];
  const upstream = http.request({hostname:'127.0.0.1',port:3000,path:req.originalUrl,method:req.method,headers}, response => {
    const responseHeaders = {...response.headers,'cache-control':'no-store'};
    delete responseHeaders['access-control-allow-origin'];
    if ((response.headers['content-type'] || '').includes('application/json')) {
      const chunks=[];
      response.on('data',chunk=>chunks.push(chunk));
      response.on('end',()=>{
        const body=Buffer.concat(chunks).toString('utf8').split(`http://${publicHost}/`).join(`${publicProtocol}://${publicHost}/`);
        delete responseHeaders['content-length'];
        res.writeHead(response.statusCode,responseHeaders); res.end(body);
      });
    } else { res.writeHead(response.statusCode,responseHeaders); response.pipe(res); }
  });
  upstream.setTimeout(60000,()=>upstream.destroy());
  upstream.on('error',()=>{ if (!res.headersSent) res.status(502).json({success:false,message:'Local API is unavailable.'}); else res.destroy(); });
  req.pipe(upstream);
});
app.use(express.static(path.join(root,'frontend/build/share-web'),{dotfiles:'deny',etag:false,lastModified:false}));
app.use((req,res)=>res.status(404).send('Not found'));
app.listen(8090,'127.0.0.1',()=>console.log('Private sharing gateway ready on 127.0.0.1:8090'));
