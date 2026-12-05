const router=require('express').Router();
const db=require('../../config/database').promise();
const {success,failure,isAdmin,normalizeMedia}=require('../common/response');
router.use(require('../auth/token_validation').checkToken);
router.use((req,res,next)=>{res.set('Cache-Control','private, no-store');next();});
const select=`SELECT v.*,u.name AS user_name,u.role AS user_role,u.is_rescuer,u.organization_name FROM user_verifications v JOIN users u ON u.user_id=v.user_id`;
const owns=(req,row)=>isAdmin(req)||String(row.user_id)===String(req.user.id);
router.get('/',async(req,res)=>{const [rows]=await db.query(select+(isAdmin(req)?'':' WHERE v.user_id=?'),isAdmin(req)?[]:[req.user.id]);return success(res,normalizeMedia(req,rows));});
router.get('/user/:id',async(req,res)=>{
 if(!isAdmin(req)&&String(req.user.id)!==req.params.id) {
  const [shared]=await db.query(
   'SELECT meetup_id FROM MeetupRequest WHERE (donor_id=? AND adopter_id=?) OR (donor_id=? AND adopter_id=?) LIMIT 1',
   [req.user.id,req.params.id,req.params.id,req.user.id]
  );
  if(!shared.length)return failure(res,403,'Identity documents are visible only to their owner and administrators');
 }
 const [rows]=await db.query(select+' WHERE v.user_id=?',[req.params.id]);
 if(!rows.length)return failure(res,404,'No identity submission yet');
 const data = normalizeMedia(req,rows[0]);
 if(!isAdmin(req)&&String(req.user.id)!==req.params.id){
  delete data.cnic_pic;
  delete data.cnic_back_pic;
  delete data.proof_of_residence;
 }
 return success(res,data);
});
router.get('/:id',async(req,res)=>{const [rows]=await db.query(select+' WHERE v.verification_id=?',[req.params.id]);if(!rows.length)return failure(res,404,'Verification not found');if(!owns(req,rows[0]))return failure(res,403,'Identity documents are private');return success(res,normalizeMedia(req,rows[0]));});
router.post('/',async(req,res)=>{
 const address=typeof req.body.address==='string'?req.body.address.trim():'';
 if(address.length<5||address.length>500)return failure(res,400,'Enter your address (5–500 characters)');
 const cnicNumber=typeof req.body.cnic_number==='string'?req.body.cnic_number.trim():(typeof req.body.cnicNumber==='string'?req.body.cnicNumber.trim():null);
 if (req.body.is_rescuer != null || req.body.organization_name != null) {
   const isRescuer = Boolean(req.body.is_rescuer);
   const orgName = req.body.organization_name ? String(req.body.organization_name).trim() : null;
   await db.query('UPDATE users SET is_rescuer=?, organization_name=? WHERE user_id=?', [isRescuer, orgName, req.user.id]);
 }
 await db.query(`INSERT INTO user_verifications (user_id,address,cnic_number,verification_status) VALUES (?,?,?,'Pending')
 ON DUPLICATE KEY UPDATE address=VALUES(address),cnic_number=COALESCE(VALUES(cnic_number),cnic_number),verification_status='Pending',rejection_reason=NULL`,[req.user.id,address,cnicNumber]);
 const [rows]=await db.query(select+' WHERE v.user_id=?',[req.user.id]);
 await db.query("UPDATE meetup_verifications SET adopter_verification_status='Pending' WHERE verification_id=?",[rows[0].verification_id]);
 try {
  const { notifyAdmins } = require('../notification/notification.service');
  notifyAdmins({
   title: 'New CNIC Verification Request',
   message: `User #${req.user.id} (${req.user.name || req.user.email || 'User'}) submitted CNIC verification documents.`,
   type: 'kyc',
   referenceId: rows[0].verification_id
  }).catch(() => {});
 } catch (_) {}
 return success(res,normalizeMedia(req,rows[0]),201);
});
router.put('/:id',async(req,res)=>{
 const [rows]=await db.query(select+' WHERE v.verification_id=?',[req.params.id]);
 if(!rows.length)return failure(res,404,'Verification not found');if(!owns(req,rows[0]))return failure(res,403,'Identity documents are private');
 if(!isAdmin(req))return failure(res,403,'Use your own verification form to resubmit; only administrators can review identity');
 const status=req.body.verification_status;
 if(!['Approved','Rejected'].includes(status))return failure(res,400,'Choose Approved or Rejected');
 if(!rows[0].cnic_pic||!rows[0].cnic_back_pic||!rows[0].address)return failure(res,400,'Both CNIC sides and the address must be submitted first');
 const reason=String(req.body.rejection_reason||'').trim();if(reason.length>500||(status==='Rejected'&&!reason))return failure(res,400,'Enter a rejection reason (up to 500 characters)');
 await db.query('UPDATE user_verifications SET verification_status=?,rejection_reason=? WHERE verification_id=?',[status,status==='Rejected'?reason:null,req.params.id]);
 await db.query('UPDATE meetup_verifications SET adopter_verification_status=? WHERE verification_id=?',[status,req.params.id]);
 if (status === 'Approved') {
   await db.query('UPDATE users SET verification_status="Verified" WHERE user_id=?', [rows[0].user_id]);
 }

 // Transition pending adoption applications and send cross-role notifications
 try {
  const { sendNotification } = require('../notification/notification.service');
  const isApproved = status === 'Approved';

  if (isApproved) {
    // 1. Transition any pending verification applications by that adopter to 'pending'
    const [pendingApps] = await db.query(
      `SELECT a.application_id, a.pet_id, a.donor_id, p.name AS pet_name
       FROM adoption_applications a
       JOIN pets p ON p.pet_id = a.pet_id
       WHERE a.adopter_id = ? AND (
         LOWER(a.status) = 'pending_verification'
         OR LOWER(a.status) = 'pending_identity_verification'
         OR LOWER(a.status) = 'pending identity verification'
       )`,
      [rows[0].user_id]
    );

    if (pendingApps.length) {
      await db.query(
        `UPDATE adoption_applications SET status = 'pending'
         WHERE adopter_id = ? AND (
           LOWER(status) = 'pending_verification'
           OR LOWER(status) = 'pending_identity_verification'
           OR LOWER(status) = 'pending identity verification'
         )`,
        [rows[0].user_id]
      );

      // Also sync applications table
      try {
        await db.query(
          `UPDATE applications SET verification_status = 'pending'
           WHERE user_id = ? AND (
             LOWER(verification_status) = 'pending_verification'
             OR LOWER(verification_status) = 'pending_identity_verification'
             OR LOWER(verification_status) = 'pending identity verification'
           )`,
          [rows[0].user_id]
        );
      } catch (_) {}

      // Notify relevant pet Donors/NGOs
      for (const app of pendingApps) {
        sendNotification({
          userId: app.donor_id,
          targetRole: 'donor',
          title: 'Verified Adoption Application',
          message: `KYC Verified: Adopter ${rows[0].user_name || 'an adopter'} has applied to adopt ${app.pet_name}. Please review their application.`,
          type: 'adoption',
          referenceId: app.application_id,
        }).catch(() => {});
      }
    }

    // Notify Adopter
    sendNotification({
      userId: rows[0].user_id,
      targetRole: 'adopter',
      title: 'CNIC Identity Verified! 🎉',
      message: 'Your CNIC identity verification has been approved! Your pending adoption application has advanced to owner review.',
      type: 'kyc',
      referenceId: req.params.id,
    }).catch(() => {});
  } else {
    // Rejected: notify Adopter with reason
    sendNotification({
      userId: rows[0].user_id,
      targetRole: 'adopter',
      title: 'CNIC Verification Update',
      message: `Your CNIC identity verification was rejected: ${reason || 'Please review your uploaded documents.'}. You can re-upload from your profile.`,
      type: 'kyc',
      referenceId: req.params.id,
    }).catch(() => {});
  }
 } catch (_) {}
 if (status === 'Approved') {
   try {
     const [meetups] = await db.query(
       'SELECT meetup_id FROM MeetupRequest WHERE adopter_id=? AND status != "completed"',
       [rows[0].user_id]
     );
     for (const m of meetups) {
       await require('../meetup/adoption.service').checkAndAutoCompleteAdoption(m.meetup_id);
     }
   } catch (_) {}
 }
 const [updated]=await db.query(select+' WHERE v.verification_id=?',[req.params.id]);return success(res,normalizeMedia(req,updated[0]));
});
module.exports=router;
