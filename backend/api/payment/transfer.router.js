const router=require('express').Router();
const db=require('../../config/database').promise();
const {success,failure,isAdmin}=require('../common/response');
const upload=require('../middleware/upload');
const media=require('../common/media');
const { checkAndAutoCompleteAdoption } = require('../meetup/adoption.service');
router.use(require('../auth/token_validation').checkToken);
router.use((req,res,next)=>{res.set('Cache-Control','no-store');next();});
const select=`SELECT r.*,p.name AS pet_name,p.is_free AS pet_is_free,p.adoption_fee_pkr AS pet_adoption_fee_pkr,d.name AS donor_name,a.name AS adopter_name
 FROM transfer_payment_requests r LEFT JOIN MeetupRequest m ON m.meetup_id=r.meetup_id
 LEFT JOIN pets p ON p.pet_id=m.pet_id JOIN users d ON d.user_id=r.donor_id JOIN users a ON a.user_id=r.adopter_id`;
const member=(req,row)=>isAdmin(req)||[row.donor_id,row.adopter_id].map(String).includes(String(req.user.id));
function present(req,row){const {receipt_path,...rest}=row;return {...rest,receipt_url:receipt_path?media.privateUrl(req,receipt_path):null};}
async function rowFor(req,res){
 const [rows]=await db.query(select+' WHERE r.request_id=?',[req.params.id]);
 if(!rows.length){failure(res,404,'Payment request not found');return null;}
 if(!member(req,rows[0])){failure(res,403,'This payment request is private');return null;}
 return rows[0];
}
router.get('/recipients',async(req,res)=>{
 if(!['donor', 'ngo'].includes(String(req.user.role).toLowerCase()))return failure(res,403,'Only donors and shelters select payment recipients');
 const [rows]=await db.query(`SELECT u.user_id,u.name FROM users u LEFT JOIN adopters a ON a.adopter_id=u.user_id
  WHERE (LOWER(u.role) IN ('adopter', 'ngo')) AND COALESCE(a.is_active, 1)=1 AND EXISTS
  (SELECT 1 FROM Message m WHERE m.sender_id=u.user_id AND m.receiver_id=?) ORDER BY u.name,u.user_id`,[req.user.id]);
 return success(res,rows);
});
router.get('/',async(req,res)=>{
 const where=['r.amount > 0','(m.meetup_id IS NULL OR (COALESCE(p.is_free, 0) = 0 AND COALESCE(p.adoption_fee_pkr, r.amount) > 0))'],values=[];
 if(!isAdmin(req)){where.push('(r.donor_id=? OR r.adopter_id=?)');values.push(req.user.id,req.user.id);}
 if(req.query.meetup_id){
  where.push('(r.meetup_id=? OR (r.meetup_id IS NULL AND EXISTS (SELECT 1 FROM MeetupRequest mr WHERE mr.meetup_id=? AND mr.donor_id=r.donor_id AND mr.adopter_id=r.adopter_id)))');
  values.push(req.query.meetup_id,req.query.meetup_id);
 }
 const [rows]=await db.query(select+' WHERE '+where.join(' AND ')+' ORDER BY r.request_id DESC',values);
 return success(res,rows.map(row=>present(req,row)));
});
router.post('/',async(req,res)=>{
 if(!['donor', 'ngo'].includes(String(req.user.role).toLowerCase()))return failure(res,403,'Only a donor or shelter can request payment for their own meetup');
 const b=req.body;
 const connection=await db.getConnection();
 try{
  await connection.beginTransaction();
  await connection.query('SELECT user_id FROM users WHERE user_id=? FOR UPDATE',[req.user.id]);
  let m=null;
  if(b.meetup_id!=null){const [meetups]=await connection.query('SELECT * FROM MeetupRequest WHERE meetup_id=? FOR UPDATE',[b.meetup_id]);m=meetups[0];
   if(!m||String(m.donor_id)!==String(req.user.id)){await connection.rollback();return failure(res,403,'Choose your own meetup');}
   if(!m.is_accepted_by_donor){await connection.rollback();return failure(res,409,'Accept the meetup before requesting payment');}}
  const adopter=b.adopter_id??m?.adopter_id;
  if(m&&String(adopter)!==String(m.adopter_id)){await connection.rollback();return failure(res,400,'Selected adopter does not match this meetup');}
  if(!m&&adopter){
   const [activeMeetup]=await connection.query('SELECT * FROM MeetupRequest WHERE donor_id=? AND adopter_id=? ORDER BY meetup_id DESC LIMIT 1',[req.user.id,adopter]);
   if(activeMeetup.length)m=activeMeetup[0];
  }
  const petId=m?.pet_id??b.pet_id;
  if(petId==null||String(petId).trim()===''){await connection.rollback();return failure(res,400,'A valid meetup_id or pet_id is required to create a payment request');}
  const [petRows]=await connection.query('SELECT pet_id,is_free,adoption_fee_pkr FROM pets WHERE pet_id=? LIMIT 1',[petId]);
  if(!petRows.length){await connection.rollback();return failure(res,404,'Pet not found');}
  const pet=petRows[0];
  const feePkr=Math.max(0,Math.trunc(Number(pet.adoption_fee_pkr||0)));
  const isFree=Number(pet.is_free)===1||pet.is_free===true||feePkr===0;
  if(isFree){
   if(m?.meetup_id!=null){
    await connection.query(`INSERT INTO meetup_verifications (meetup_id,payment_status,payment_amount) VALUES (?,'waived',0)
     ON DUPLICATE KEY UPDATE payment_status='waived',payment_amount=0`,[m.meetup_id]);
    await connection.query("UPDATE MeetupRequest SET payment_status='waived', payment_amount=0 WHERE meetup_id=?",[m.meetup_id]);
   }
   await connection.commit();
   if(m?.meetup_id!=null){try{await checkAndAutoCompleteAdoption(m.meetup_id);}catch(_){}}
   return failure(res,400,'No payment is required for Free Adoption listings.');
  }
  const amount=feePkr;
  if(!Number.isSafeInteger(amount)||amount<1||amount>1000000){await connection.rollback();return failure(res,400,'Enter a whole PKR amount between 1 and 1,000,000');}
  if(!['bank','jazzcash','easypaisa'].includes(b.method)){await connection.rollback();return failure(res,400,'Select a supported transfer method');}
  for(const [key,max] of [['account_title',100],['account_number',80],['bank_name',100]]){
   if(typeof b[key]!=='string'||!b[key].trim()||b[key].length>max){await connection.rollback();return failure(res,400,'Enter valid recipient account details');}
  }
  if(b.instructions!=null&&(typeof b.instructions!=='string'||b.instructions.length>500)){await connection.rollback();return failure(res,400,'Payment instructions must be at most 500 characters');}
  const [recipients]=await connection.query(`SELECT u.user_id FROM users u LEFT JOIN adopters a ON a.adopter_id=u.user_id
   WHERE u.user_id=? AND (LOWER(u.role) IN ('adopter', 'ngo')) AND COALESCE(a.is_active, 1)=1 AND EXISTS
   (SELECT 1 FROM Message WHERE sender_id=u.user_id AND receiver_id=?)`,[adopter||null,req.user.id]);
  if(!recipients.length){await connection.rollback();return failure(res,403,'Select an adopter who has messaged you');}
  if(!m){const [open]=await connection.query("SELECT request_id FROM transfer_payment_requests WHERE donor_id=? AND adopter_id=? AND meetup_id IS NULL AND status IN ('Requested','Submitted') LIMIT 1",[req.user.id,adopter]);
   if(open.length){await connection.rollback();return failure(res,409,'An unpaid request for this adopter already exists. Open it from your payment inbox.');}}
  const [paid]=await connection.query('SELECT payment_id FROM payments WHERE meetup_id=?',[m?.meetup_id??null]);
  const [existing]=await connection.query('SELECT request_id FROM transfer_payment_requests WHERE meetup_id=?',[m?.meetup_id??null]);
  if(paid.length||existing.length){await connection.rollback();return failure(res,409,'This meetup already has a payment or payment request. Refresh the page.');}
  const [result]=await connection.query(`INSERT INTO transfer_payment_requests
   (meetup_id,donor_id,adopter_id,amount,method,account_title,account_number,bank_name,instructions) VALUES (?,?,?,?,?,?,?,?,?)`,
   [m?.meetup_id??null,req.user.id,adopter,amount,b.method,b.account_title.trim(),b.account_number.trim(),b.bank_name.trim(),b.instructions?.trim()||'']);
  await connection.commit();

  // Notify Adopter of payment request
  try {
    const { sendNotification } = require('../notification/notification.service');
    sendNotification({
      userId: adopter,
      targetRole: 'adopter',
      title: 'New Payment Request',
      message: `A payment request of PKR ${amount.toLocaleString()} was created for your adoption via ${b.method.toUpperCase()}.`,
      type: 'payment',
      referenceId: result.insertId
    }).catch(() => {});
  } catch (_) {}
  const [rows]=await db.query(select+' WHERE r.request_id=?',[result.insertId]);return success(res,present(req,rows[0]),201);
 }catch(error){await connection.rollback();if(error.code==='ER_DUP_ENTRY')return failure(res,409,'A request already exists for this meetup');throw error;}
 finally{connection.release();}
});
router.post('/:id/receipt',async(req,res,next)=>{
 const row=await rowFor(req,res);if(!row)return;
 const isFreePet = Number(row.pet_is_free) === 1 || row.pet_is_free === true || Number(row.pet_adoption_fee_pkr || 0) <= 0 || Number(row.amount || 0) <= 0;
 if(isFreePet)return failure(res,400,'No payment is required for Free Adoption listings.');
 if((!['adopter', 'ngo'].includes(String(req.user.role).toLowerCase()))||String(row.adopter_id)!==String(req.user.id))return failure(res,403,'Only this meetup adopter can submit payment evidence');
 if(!['Requested','Rejected'].includes(row.status))return failure(res,409,'This payment is already submitted or verified');
 next();
},upload.single('image'),async(req,res)=>{
 const reference=String(req.body.transaction_reference||'').trim().toUpperCase();
 const discard=()=>{if(req.file)require('fs').unlink(req.file.path,()=>{});};
 if(!req.file||reference.length<5||reference.length>100){discard();return failure(res,400,'Upload a receipt photo and enter its transaction reference (5–100 characters)');}
 try{
  const [result]=await db.query(`UPDATE transfer_payment_requests SET transaction_reference=?,receipt_path=?,status='Submitted',
   submitted_at=NOW(),reviewed_at=NULL,reviewed_by=NULL,rejection_reason=NULL WHERE request_id=? AND adopter_id=? AND status IN ('Requested','Rejected')`,
   [reference,`/uploads/${req.file.filename}`,req.params.id,req.user.id]);
  if(!result.affectedRows){discard();return failure(res,409,'Payment changed while uploading; refresh the page');}

  // Cross-role notification: notify Donor/NGO and Admins that payment receipt was submitted
  try {
   const { sendNotification, notifyAdmins } = require('../notification/notification.service');
   sendNotification({
    userId: row.donor_id,
    targetRole: 'donor',
    title: 'Payment Receipt Submitted',
    message: `Adopter submitted receipt for payment request #${req.params.id} (Ref: ${reference}).`,
    type: 'payment',
    referenceId: req.params.id
   }).catch(() => {});
   notifyAdmins({
    title: 'Payment Receipt Submitted',
    message: `Payment receipt submitted for request #${req.params.id} (Ref: ${reference}, PKR ${row.amount.toLocaleString()}).`,
    type: 'payment',
    referenceId: req.params.id
   }).catch(() => {});
  } catch (_) {}

  const [rows]=await db.query(select+' WHERE r.request_id=?',[req.params.id]);return success(res,present(req,rows[0]));
 }catch(error){discard();if(error.code==='ER_DUP_ENTRY')return failure(res,409,'That transaction reference is already used by another payment request');throw error;}
});
router.post('/:id/review',async(req,res)=>{
 const status=req.body.status;
 if(!['Verified','Rejected'].includes(status))return failure(res,400,'Choose Verified or Rejected');
 if(status==='Verified'&&req.body.confirmed_funds_received!==true)return failure(res,400,'Confirm receipt of funds against the recipient account statement before verifying');
 const reason=String(req.body.rejection_reason||'').trim();
 if(reason.length>500||(status==='Rejected'&&!reason))return failure(res,400,'Enter a rejection reason up to 500 characters');
 const connection=await db.getConnection();
 try{
  await connection.beginTransaction();
  const [requests]=await connection.query('SELECT * FROM transfer_payment_requests WHERE request_id=? FOR UPDATE',[req.params.id]);
  const row=requests[0];
  if(!row||row.status!=='Submitted'){await connection.rollback();return failure(res,409,'Only a submitted payment can be reviewed');}
  if(!isAdmin(req) && String(row.donor_id) !== String(req.user.id)){
   await connection.rollback();
   return failure(res,403,'Only administrators or the recipient donor/shelter can review payments');
  }
  let targetMeetupId = row.meetup_id;
  if(status==='Verified'){
   // Automatically find corresponding active meetup if meetup_id is null
   if(!targetMeetupId) {
    const [meetups]=await connection.query(
     'SELECT meetup_id, pet_id FROM MeetupRequest WHERE donor_id=? AND adopter_id=? ORDER BY meetup_id DESC LIMIT 1 FOR UPDATE',
     [row.donor_id, row.adopter_id]
    );
    if(meetups.length) {
     targetMeetupId = meetups[0].meetup_id;
     row.meetup_id = targetMeetupId;
     await connection.query('UPDATE transfer_payment_requests SET meetup_id=? WHERE request_id=?', [targetMeetupId, row.request_id]);
    }
   } else {
    await connection.query('SELECT meetup_id FROM MeetupRequest WHERE meetup_id=? FOR UPDATE',[targetMeetupId]);
   }

   let paymentId;
   const [existing]=targetMeetupId ? await connection.query('SELECT payment_id FROM payments WHERE meetup_id=?',[targetMeetupId]) : [[]];
   if(existing.length){
    paymentId = existing[0].payment_id;
    await connection.query('UPDATE payments SET amount=?, user_id=? WHERE payment_id=?', [row.amount, row.adopter_id, paymentId]);
   } else {
    const [payment]=await connection.query('INSERT INTO payments (user_id,meetup_id,amount) VALUES (?,?,?)',[row.adopter_id,targetMeetupId,row.amount]);
    paymentId = payment.insertId;
   }
   await connection.query('UPDATE transfer_payment_requests SET payment_id=? WHERE request_id=?',[paymentId,row.request_id]);
   if(targetMeetupId!=null){
    await connection.query(`INSERT INTO meetup_verifications (meetup_id,payment_status,payment_id,payment_amount) VALUES (?,'Paid',?,?)
     ON DUPLICATE KEY UPDATE payment_status='Paid',payment_id=VALUES(payment_id),payment_amount=VALUES(payment_amount)`,[targetMeetupId,paymentId,row.amount]);
    await connection.query('UPDATE MeetupRequest SET payment_status=\'Approved\', payment_amount=? WHERE meetup_id=?', [row.amount, targetMeetupId]);
   }
  }
  await connection.query('UPDATE transfer_payment_requests SET status=?,reviewed_by=?,reviewed_at=NOW(),rejection_reason=? WHERE request_id=?',
   [status,req.user.id,status==='Rejected'?reason:null,row.request_id]);
  await connection.commit();

  // Dual-authority cross-role notifications
  try {
   const isReviewerAdmin = isAdmin(req);
   const { sendNotification, notifyAdmins } = require('../notification/notification.service');
   if (status === 'Verified') {
    // Notify Adopter
    sendNotification({
     userId: row.adopter_id,
     targetRole: 'adopter',
     title: 'Payment Verified',
     message: `Your payment of PKR ${row.amount.toLocaleString()} has been verified!`,
     type: 'payment',
     referenceId: row.request_id
    }).catch(() => {});

    // Notify the other reviewer
    if (isReviewerAdmin) {
     sendNotification({
      userId: row.donor_id,
      targetRole: 'donor',
      title: 'Payment Verified by Admin',
      message: `Payment #${row.request_id} (PKR ${row.amount.toLocaleString()}) was verified by administrator.`,
      type: 'payment',
      referenceId: row.request_id
     }).catch(() => {});
    } else {
     notifyAdmins({
      title: 'Payment Verified by Donor',
      message: `Payment #${row.request_id} (PKR ${row.amount.toLocaleString()}) was verified by recipient donor/shelter.`,
      type: 'payment',
      referenceId: row.request_id
     }).catch(() => {});
    }
   } else if (status === 'Rejected') {
    sendNotification({
     userId: row.adopter_id,
     targetRole: 'adopter',
     title: 'Payment Rejected',
     message: `Your payment submission for request #${row.request_id} was rejected: ${reason}`,
     type: 'payment',
     referenceId: row.request_id
    }).catch(() => {});

    if (isReviewerAdmin) {
     sendNotification({
      userId: row.donor_id,
      targetRole: 'donor',
      title: 'Payment Rejected by Admin',
      message: `Payment #${row.request_id} was rejected by administrator: ${reason}`,
      type: 'payment',
      referenceId: row.request_id
     }).catch(() => {});
    } else {
     notifyAdmins({
      title: 'Payment Rejected by Donor',
      message: `Payment #${row.request_id} was rejected by recipient donor/shelter: ${reason}`,
      type: 'payment',
      referenceId: row.request_id
     }).catch(() => {});
    }
   }
  } catch (_) {}
  if (targetMeetupId != null) {
    await checkAndAutoCompleteAdoption(targetMeetupId);
  }
  const [rows]=await db.query(select+' WHERE r.request_id=?',[row.request_id]);return success(res,present(req,rows[0]));
 }catch(error){await connection.rollback();throw error;}finally{connection.release();}
});
module.exports=router;
