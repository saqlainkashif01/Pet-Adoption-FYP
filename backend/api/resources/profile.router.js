const express = require('express');
const db = require('../../config/database').promise();
const { checkToken } = require('../auth/token_validation');
const { success, failure, isAdmin } = require('../common/response');

module.exports = function profileRouter(role) {
  const table = role === 'Adopter' ? 'adopters' : 'donors';
  const id = role === 'Adopter' ? 'adopter_id' : 'donor_id';
  const router = express.Router();
  router.use(checkToken);
  const owns = (req, userId) => isAdmin(req) || ((req.user.role === role || String(req.user.role).toLowerCase() === 'ngo') && String(req.user.id) === String(userId));
  router.get('/', async (req,res) => {
    if (!isAdmin(req)) return failure(res,403,'Only administrators can list profiles');
    const [rows] = await db.query(`SELECT * FROM ${table}`);
    return success(res,rows);
  });
  router.get('/:id', async (req,res) => {
    if (!owns(req,req.params.id)) return failure(res,403,'This profile is private');
    const [rows] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`,[req.params.id]);
    if (!rows.length) return failure(res,404,'Profile not found');
    return success(res,rows[0]);
  });
  async function save(req,res) {
    const userId = req.body[id] ?? req.body.user_id ?? req.user.id;
    if (!owns(req,userId)) return failure(res,403,'You can only change your own profile');
    const [users] = await db.query('SELECT name,role FROM users WHERE user_id=?',[userId]);
    if (!users.length || (users[0].role !== role && String(users[0].role).toLowerCase() !== 'ngo')) return failure(res,400,'Account role does not match this profile');
    const [existing] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`,[userId]);
    const name = req.body.name ?? existing[0]?.name ?? users[0].name;
    const location = req.body.location ?? existing[0]?.location ?? '';
    const active = isAdmin(req) ? (req.body.is_active ?? existing[0]?.is_active ?? true) : (existing[0]?.is_active ?? true);
    if (typeof name !== 'string' || !name.trim() || name.length > 100 || typeof location !== 'string' || location.length > 255) return failure(res,400,'Enter a valid name and location');
    if (![true,false,0,1].includes(active)) return failure(res,400,'Invalid active status');
    await db.query(`INSERT INTO ${table} (${id},name,location,is_active) VALUES (?,?,?,?) ON DUPLICATE KEY UPDATE name=VALUES(name),location=VALUES(location),is_active=VALUES(is_active)`,[userId,name.trim(),location,active]);
    const [rows] = await db.query(`SELECT * FROM ${table} WHERE ${id}=?`,[userId]);
    return success(res,rows[0]);
  }
  router.post('/',save);
  router.patch('/',save);
  router.delete('/',async (req,res) => {
    if (!isAdmin(req)) return failure(res,403,'Only administrators can remove role profiles');
    const userId = req.body[id] ?? req.body.user_id;
    const [result] = await db.query(`DELETE FROM ${table} WHERE ${id}=?`,[userId]);
    if (!result.affectedRows) return failure(res,404,'Profile not found');
    return success(res,{ [id]: userId });
  });
  return router;
};
