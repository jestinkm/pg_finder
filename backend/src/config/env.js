const path = require('path');
const dotenv = require('dotenv');

dotenv.config({
  path: path.resolve(__dirname, '../../.env'),
  quiet: true,
});

const parsePort = (value, fallback) => {
  const parsed = Number.parseInt(value, 10);
  if (Number.isNaN(parsed) || parsed <= 0 || parsed > 65535) {
    return fallback;
  }
  return parsed;
};

const parseCorsOrigins = (value) => {
  if (!value || value.trim() === '*') {
    return '*';
  }
  return value
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);
};

const env = Object.freeze({
  nodeEnv: process.env.NODE_ENV || 'development',
  isProduction: process.env.NODE_ENV === 'production',
  port: parsePort(process.env.PORT, 5000),
  apiPrefix: process.env.API_PREFIX || '/api',
  mongoUri: process.env.MONGO_URI || '',
  corsOrigin: parseCorsOrigins(process.env.CORS_ORIGIN),
  jwtSecret: process.env.JWT_SECRET || '',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',
  firebaseServiceAccountPath: process.env.FIREBASE_SERVICE_ACCOUNT_PATH || '',
  firebaseProjectId: process.env.FIREBASE_PROJECT_ID || '',
  firebaseClientEmail: process.env.FIREBASE_CLIENT_EMAIL || '',
  firebasePrivateKey: (process.env.FIREBASE_PRIVATE_KEY || '').replace(/\\n/g, '\n'),
  cloudinaryCloudName: (process.env.CLOUDINARY_CLOUD_NAME || '').trim(),
  cloudinaryApiKey: (process.env.CLOUDINARY_API_KEY || '').trim(),
  cloudinaryApiSecret: (process.env.CLOUDINARY_API_SECRET || '').trim(),
  googleClientId: (process.env.GOOGLE_CLIENT_ID || '').trim(),
  googleClientIds: parseCorsOrigins(process.env.GOOGLE_CLIENT_ID) === '*'
    ? []
    : parseCorsOrigins(process.env.GOOGLE_CLIENT_ID),
  enableSchedulers: process.env.ENABLE_SCHEDULERS !== 'false',
  dailyQuoteCron: process.env.DAILY_QUOTE_CRON || '0 8 * * *',
  dailyQuoteTimezone: process.env.DAILY_QUOTE_TIMEZONE || 'Asia/Kolkata',
});

/**
 * Validates that mandatory environment variables are configured before boot.
 */
const validateEnv = () => {
  const required = [
    { key: 'MONGO_URI', value: env.mongoUri },
    { key: 'JWT_SECRET', value: env.jwtSecret },
  ];

  const missing = required.filter((item) => !item.value).map((item) => item.key);
  if (missing.length > 0) {
    throw new Error(`Missing required environment variables: ${missing.join(', ')}`);
  }
};

module.exports = {
  env,
  validateEnv,
};

