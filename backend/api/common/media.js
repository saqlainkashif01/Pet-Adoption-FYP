const crypto = require('crypto');
const path = require('path');
const db = require('../../config/database').promise();

function signature(filename,expires) {
  return crypto.createHmac('sha256',process.env.ACCESS_TOKEN_SECRET).update(`media:${filename}:${expires}`).digest('hex');
}
function privateUrl(req,value) {
  if (!value || !/^\/?uploads\/[^/]+$/.test(value)) return value;
  const filename = path.basename(value);
  const expires = String(Math.floor(Date.now()/1000)+900);
  return `${req.protocol}://${req.get('host')}/uploads/${encodeURIComponent(filename)}?expires=${expires}&signature=${signature(filename,expires)}`;
}
async function serve(req,res) {
  const { filename } = req.params;
  if (!/^[a-zA-Z0-9_.-]+$/.test(filename)) return res.sendStatus(404);
  const relative = `/uploads/${filename}`;
  const [privateRows] = await db.query(`SELECT user_id FROM user_verifications WHERE cnic_pic=? OR cnic_back_pic=? OR proof_of_residence=?
    UNION ALL SELECT user_id FROM users WHERE verification_doc_url=?
    UNION ALL SELECT m.adopter_id AS user_id FROM SecureMeetup s JOIN MeetupRequest m ON m.meetup_id=s.meetup_id WHERE s.proof_pic_url=? OR s.adopter_id_front_url=? OR s.adopter_id_back_url=?
    UNION ALL SELECT adopter_id AS user_id FROM transfer_payment_requests WHERE receipt_path=?
    UNION ALL SELECT donor_id AS user_id FROM transfer_payment_requests WHERE receipt_path=?`,Array(9).fill(relative));
  if (privateRows.length) {
    let actor;
    try {
      const bearer=/^Bearer ([^\s]+)$/i.exec(req.get('authorization')||'');
      if(!bearer)return res.sendStatus(403);
      const payload=require('jsonwebtoken').verify(bearer[1],process.env.ACCESS_TOKEN_SECRET,{algorithms:['HS256']});
      const [users]=await db.query('SELECT user_id,role FROM users WHERE user_id=?',[payload.id]);actor=users[0];
      if(!actor||actor.role!=='Admin'&&!privateRows.some(row=>String(row.user_id)===String(actor.user_id)))return res.sendStatus(403);
    }catch{return res.sendStatus(403);}
    const expires = String(req.query.expires || '');
    const supplied = String(req.query.signature || '');
    if (!/^\d+$/.test(expires) || Number(expires) < Date.now()/1000 || !/^[a-f0-9]{64}$/.test(supplied) ||
        !crypto.timingSafeEqual(Buffer.from(supplied,'hex'),Buffer.from(signature(filename,expires),'hex'))) return res.sendStatus(403);
    res.set('Cache-Control','private, no-store');
  } else {
    const [publicRows] = await db.query(`SELECT user_id FROM users WHERE profile_image=?
      UNION ALL SELECT user_id FROM pets WHERE image_url=?
      UNION ALL SELECT id AS user_id FROM stray_reports WHERE photo_url=? OR rescue_proof_url=? LIMIT 1`,[relative,relative,relative,relative]);
    if (!publicRows.length) return res.sendStatus(404);
  }
  res.set('X-Content-Type-Options','nosniff');
  return res.sendFile(filename,{ root:path.join(__dirname,'../../uploads'),dotfiles:'deny' });
}
module.exports = { privateUrl,serve };
