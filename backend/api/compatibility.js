const express = require('express');

// The Flutter client sends PUT /:id; the original controllers use PATCH /.
module.exports = function compatibility(router, idField, deleteAtRoot = false) {
  const adapter = express.Router();
  adapter.use((req, res, next) => {
    const match = req.path.match(/^\/([^/]+)\/?$/);
    if (match && (req.method === 'PUT' || (deleteAtRoot && req.method === 'DELETE'))) {
      req.body = { ...(req.body || {}), [idField]: match[1] };
      if (req.method === 'PUT') req.method = 'PATCH';
      req.url = '/';
    }
    next();
  });
  adapter.use(router);
  return adapter;
};
