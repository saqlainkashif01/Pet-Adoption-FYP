const { createLogger, transports, format } = require('winston');
require('winston-mongodb');
require("dotenv").config();

const loggerTransports = [
  new transports.File({
    filename: 'info.log',
    level: 'info',
    format: format.combine(format.timestamp(), format.json())
  }),
  // This part prints the logs to your VS Code / CMD terminal
  new transports.Console({
    format: format.combine(
      format.colorize(),
      format.timestamp({ format: 'HH:mm:ss' }),
      format.printf(({ timestamp, level, message }) => {
        return `${timestamp} [${level}]: ${message}`;
      })
    )
  })
];

if (process.env.MONGODB_URL) {
  try {
    loggerTransports.push(
      new transports.MongoDB({
        level: 'error',
        db: process.env.MONGODB_URL,
        collection: 'MongoDB Errors',
        format: format.combine(format.timestamp(), format.json()),
        options: { useUnifiedTopology: true }
      })
    );
  } catch (err) {
    console.error('❌ Failed to configure MongoDB transport:', err.message);
  }
}

const logger = createLogger({
  transports: loggerTransports
});

module.exports = logger;
