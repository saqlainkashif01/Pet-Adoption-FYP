function fileUrl(req, value) {
  if (!value || /^https?:\/\//i.test(value)) return value;
  return `${req.protocol}://${req.get('host')}/${String(value).replace(/^\/+/, '')}`;
}
function success(res, data, status = 200) {
  return res.status(status).json({ success: true, responseStatusCode: status, errorCode: 'PA0004', data });
}
function failure(res, status, message) {
  return res.status(status).json({ success: false, responseStatusCode: status, errorCode: 'PA0006', message });
}
function isAdmin(req) { return String(req.user?.role).toLowerCase() === 'admin'; }
function normalizeMedia(req, value) {
  if (Array.isArray(value)) return value.map(item => normalizeMedia(req, item));
  if (!value || typeof value !== 'object' || value instanceof Date || Buffer.isBuffer(value)) return value;
  return Object.fromEntries(Object.entries(value).map(([key, item]) => [key,
    ['image','image_url','profile_image','cnic_pic','cnic_back_pic','proof_of_residence','proof_pic_url','adopter_id_front_url','adopter_id_back_url','verification_doc_url'].includes(key) &&
    typeof item === 'string' && /^\/?uploads\//.test(item) ? (['cnic_pic','cnic_back_pic','proof_of_residence','proof_pic_url','adopter_id_front_url','adopter_id_back_url','verification_doc_url'].includes(key) ? require('./media').privateUrl(req,item) : fileUrl(req, item)) : normalizeMedia(req, item)]));
}
module.exports = { fileUrl, success, failure, isAdmin, normalizeMedia };
