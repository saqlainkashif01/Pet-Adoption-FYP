const express = require('express');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env') });
const app = express();
app.set('json replacer', (key, value) => {
  if (value != null && (key.endsWith('_id') || key === 'submitted_by')) return String(value);
  if (key.startsWith('is_') && (value === 0 || value === 1)) return Boolean(value);
  return value;
});
const logger = require('./config/logger');
const compatibility = require('./api/compatibility');

// Routers
const routes = {
  users: require('./api/users/user.router'),
  adopters: require('./api/adopter/adopter.router'),
  donors: require('./api/donor/donor.router'),
  pets: require('./api/pet/pet.router'),
  animals: require('./api/animal/animal.router'),
  breeds: require('./api/breed/breed.router'),
  vaccinations: require('./api/vaccination/vaccination.router'),
  diseases: require('./api/disease/disease.router'),
  disabilities: require('./api/disability/disability.router'),
  health: require('./api/health/healthinfo.router'),
  messages: require('./api/message/message.router'),
  favourites: require('./api/favourite/favourite.router'),
  meetups: require('./api/meetup/meetup.router'),
  secureMeetups: require('./api/secureMeetup/secureMeetup.router')
};

// Middlewares (CORS first so every response, including 4xx/5xx & OPTIONS preflight, carries CORS headers)
const cors = require('cors');
const corsOptions = {
  origin: true,
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: [
    'Content-Type',
    'Authorization',
    'WLID',
    'ngrok-skip-browser-warning',
    'bypass-tunnel-reminder',
  ],
  optionsSuccessStatus: 204,
};
app.use(cors(corsOptions));
app.options('/{*path}', cors(corsOptions));

app.use(express.json());

// Log every request/response asynchronously
app.use((req, res, next) => {
  logger.info(`[REQUEST] ${req.method} ${req.path}`);

  const oldSend = res.send;
  res.send = function (data) {
    try {
      logger.info(`[RESPONSE] ${req.method} ${req.path} ${res.statusCode}`);
    } catch (err) {
      logger.warn(`[RESPONSE] ${req.method} ${req.url} (non-JSON)`);
    }
    oldSend.apply(res, arguments);
  };
  next();
});
app.use((req, res, next) => {
  const json = res.json.bind(res);
  res.json = body => json(require('./api/common/response').normalizeMedia(req, body));
  next();
});

// Routes
app.use(['/api/meetup','/api/meetups','/api/secureMeetup','/api/secure-meetups',
  '/api/health','/api/disability','/api/disabilities','/api/breed','/api/animal/breed'], require('./api/auth/token_validation').checkToken);
app.use('/api/animal/type', compatibility(routes.animals, 'animal_id'));
app.use('/api/animal/breed', compatibility(routes.breeds, 'breed_id'));
app.use(['/api/chat', '/api/chats', '/api/messages'], compatibility(routes.messages, 'message_id'));
app.use('/api/vaccines', compatibility(routes.vaccinations, 'vaccine_id'));
app.use('/api/diseases', compatibility(routes.diseases, 'disease_id'));
app.use('/api/disabilities', compatibility(routes.disabilities, 'disability_id', true));
app.use('/api/meetups', compatibility(routes.meetups, 'meetup_id'));
app.use('/api/secure-meetups', compatibility(routes.secureMeetups, 'secure_meetup_id'));
app.use('/api/secureMeetup', routes.secureMeetups);
app.use('/api/meetup', compatibility(routes.meetups, 'meetup_id'));
app.use('/api/favourite', routes.favourites);
app.use('/api/message', routes.messages);
app.use('/api/health', compatibility(routes.health, 'health_id'));
app.use('/api/disability', routes.disabilities);
app.use('/api/disease', routes.diseases);
app.use('/api/vaccination', routes.vaccinations);
app.use('/api/breed', routes.breeds);
app.use('/api/animal', routes.animals);
app.get('/uploads/:filename', require('./api/common/media').serve);
app.use(['/api/pet', '/api/pets', '/api/admin/pets'], routes.pets);
app.use('/api/donor', compatibility(routes.donors, 'donor_id', true));
app.use('/api/adopter', compatibility(routes.adopters, 'adopter_id', true));
app.use('/api/users', compatibility(routes.users, 'user_id', true));
app.use('/api/preference', require('./api/preference/preference.router'));
app.use('/api/recommendations', require('./api/recommendation/recommendation.router'));
app.use('/api/compatibility', require('./api/recommendation/recommendation.router'));
app.use('/api/locations', require('./api/location.router').router);
app.use(['/api/recognition', '/api/pets/recognize-breed', '/api/pet/recognize-breed', '/api/breed/recognize'], require('./api/recognition/recognition.router'));
app.use('/api/pets', routes.pets);
const resourceRouter = require('./api/resources/resource.router');
app.use('/api/applications', resourceRouter({ table: 'applications', id: 'application_id',
  fields: ['user_id','meetup_id','profession','reason','verification_status'], required: ['user_id','profession','reason'] }));
app.use('/api/user-verifications', require('./api/users/identity.router'));
app.use('/api/meetup-verifications', resourceRouter({ table: 'meetup_verifications', id: 'meetup_id',
  fields: ['meetup_id','adopter_verification_status','payment_status','application_id','payment_id','verification_id','payment_amount'], required: ['meetup_id'], meetup: true }));
const payments = require('./api/payment/payment.router');
app.post('/api/payment/create-intent', require('./api/auth/token_validation').checkToken, payments.createIntent);
app.use('/api/payments', payments.router);
app.use('/api/transfer-payments', require('./api/payment/transfer.router'));
app.use(['/api/strays', '/api/stray', '/api/stray-reports', '/api/rescue'], require('./routes/strayRoutes'));
app.use('/api/notifications', require('./api/notification/notification.router'));
app.use('/api/auth', require('./api/auth/auth.router'));
app.use('/api/admin', require('./api/admin/admin.router'));
app.use('/api/welfare', require('./routes/welfareRoutes'));
app.use(['/api/adoptions', '/api/adoption'], require('./routes/adoptionRoutes'));
app.use(['/api/pet-returns', '/api/pet-return'], require('./api/pet-return/pet-return.router'));

// Initialize stray reporting and welfare tables on startup
require('./api/stray/stray.setup').setupStrayReportsTable();
require('./routes/welfareRoutes').setupWelfareTables();
require('./api/pet/pet.setup').setupPetGeolocationColumns();
require('./api/pet/pet.setup').setupPetAdoptionFeeColumns();
require('./api/pet/pet.setup').setupPetAgeColumns();
require('./api/pet/pet.setup').setupPetBreedConfidenceColumn();
require('./api/pet/pet.setup').setupPetSpecialNeedsColumns();
require('./api/notification/notification.setup').setupNotificationsTable();
require('./api/auth/password_reset').setupPasswordResetsTable();
require('./routes/adoption.setup').setupAdoptionTables();
require('./api/pet-return/pet-return.setup').setupPetReturnTables();
require('./api/users/user.setup').setupUserTrustColumns();

app.get('/api/healthz', async (req, res) => {
  try {
    await require('./config/database').promise().query('SELECT 1');
    res.json({ success: true, service: 'pet-adoption', database: 'connected' });
  } catch (error) {
    res.status(503).json({ success: false, service: 'pet-adoption', database: 'unavailable', code: error.code });
  }
});

// Base API Check
app.get('/api', async (req, res) => {
  res.json({
   success: true,
   responseStatusCode: 200,
    message: 'REST APIs are working.'
  });
});

// Error Handler for Uncaught Routes
app.use((req, res) => {
  res.status(404).json({
    success: false,
    responseStatusCode: 404,
    message: 'Route not found'
  });
});

// Global Error Handler
app.use((err, req, res, next) => {
  logger.error('Unhandled error:', err);
  const status = err.status || (String(err.code || '').startsWith('LIMIT_') ? 400 : 500);
  res.status(status).json({
    success: false,
    responseStatusCode: status,
    message: status === 400 ? (err.code === 'LIMIT_FILE_SIZE' ? 'Images must be smaller than 10 MB' : err.message) : 'Internal server error'
  });
});

// Register the preference route

const PORT = process.env.APP_PORT || 3000;
const HOST = process.env.APP_HOST ? process.env.APP_HOST.trim() : undefined;

if (require.main === module) {
  const onListening = () => {
    console.log(`🚀 Server is locally alive on http://localhost:${PORT}`);
    logger.info(`Server running on port ${PORT}${HOST ? ` (host: ${HOST})` : ''}`);
  };

  const server = HOST ? app.listen(PORT, HOST, onListening) : app.listen(PORT, onListening);

  server.on('error', (err) => {
    if (err.code === 'EADDRINUSE') {
      console.error(`❌ Fatal: Port ${PORT} is already in use by another process.`);
      logger.error(`Port ${PORT} is already in use by another process.`);
    } else {
      console.error('❌ Server startup error:', err);
      logger.error('Server startup error:', err);
    }
    process.exit(1);
  });

  // Graceful shutdown
  const shutdown = (signal) => {
    logger.info(`Received ${signal}. Shutting down server gracefully.`);
    server.close(() => {
      logger.info('HTTP server closed.');
      process.exit(0);
    });
  };

  process.on('uncaughtException', (err) => {
    console.error('❌ Uncaught Exception:', err);
    logger.error('Uncaught Exception:', err);
  });

  process.on('unhandledRejection', (reason, promise) => {
    console.error('❌ Unhandled Rejection at:', promise, 'reason:', reason);
    logger.error('Unhandled Rejection:', reason);
  });

  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGTERM', () => shutdown('SIGTERM'));
}
module.exports = app;
