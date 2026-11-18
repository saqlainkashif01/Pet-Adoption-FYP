const { failure, isAdmin } = require('../common/response');

function adminWrites(req, res, next) {
  if (!['GET', 'HEAD', 'OPTIONS'].includes(req.method) && !isAdmin(req)) {
    return failure(res, 403, 'Only administrators can change reference information');
  }
  next();
}
module.exports = { adminWrites };
