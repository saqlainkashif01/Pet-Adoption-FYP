// Serialize submissions for one meetup and save the application/link together.
module.exports = async function createApplication(db, req, data) {
  if (!/^\d+$/.test(String(data.meetup_id || ''))) return { status:400, message:'Choose a meetup before submitting an application' };
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();
    const [meetups] = await connection.query('SELECT * FROM MeetupRequest WHERE meetup_id=? FOR UPDATE',[data.meetup_id]);
    if (!meetups.length) { await connection.rollback(); return {status:404,message:'Meetup not found'}; }
    if (String(meetups[0].adopter_id) !== String(data.user_id)) { await connection.rollback(); return {status:403,message:'Only this meetup’s adopter can apply'}; }
    const [existing] = await connection.query('SELECT * FROM applications WHERE user_id=? AND meetup_id=? ORDER BY application_id DESC LIMIT 1',[data.user_id,data.meetup_id]);
    let application = existing[0];
    if (!application) {
      const [result] = await connection.query('INSERT INTO applications (user_id,meetup_id,profession,reason,verification_status) VALUES (?,?,?,?,?)',[data.user_id,data.meetup_id,data.profession,data.reason,'Pending']);
      const [rows] = await connection.query('SELECT * FROM applications WHERE application_id=?',[result.insertId]);
      application = rows[0];
    }
    await connection.query('INSERT INTO meetup_verifications (meetup_id,application_id) VALUES (?,?) ON DUPLICATE KEY UPDATE application_id=VALUES(application_id)',[data.meetup_id,application.application_id]);
    await connection.commit();

    // Notify the pet's Donor / NGO
    try {
      const { sendNotification } = require('../notification/notification.service');
      sendNotification({
        userId: meetups[0].donor_id,
        targetRole: 'donor',
        title: 'New Adoption Request',
        message: 'An adopter submitted an adoption application for your pet.',
        type: 'adoption',
        referenceId: application.application_id
      }).catch(() => {});
    } catch (_) {}
    return { application };
  } catch (error) { await connection.rollback(); throw error; }
  finally { connection.release(); }
};
