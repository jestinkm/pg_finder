const fs = require('fs');
const path = require('path');
const { initializeApp, cert, getApps, getApp } = require('firebase-admin/app');
const { getMessaging: getAdminMessaging } = require('firebase-admin/messaging');
const { env } = require('./env');

const EXPECTED_PROJECT_ID = 'newpro-aaf67';

let initialized = false;
let initAttempted = false;
let configuredProjectId = null;
let lastError = null;

const sanitizeErrorMessage = (error) => {
  if (!error || !error.message) {
    return 'Unknown Firebase configuration error';
  }
  return String(error.message).replace(/-----BEGIN [^-]+-----[\s\S]*?-----END [^-]+-----/g, '[REDACTED]');
};

const resolveCredentialConfig = () => {
  if (env.firebaseServiceAccountPath) {
    const resolvedPath = path.isAbsolute(env.firebaseServiceAccountPath)
      ? env.firebaseServiceAccountPath
      : path.resolve(__dirname, '../../', env.firebaseServiceAccountPath);

    if (!fs.existsSync(resolvedPath)) {
      lastError = `Firebase service account file not found at ${resolvedPath}`;
      console.warn(`[Firebase] ${lastError}`);
      return null;
    }

    try {
      const raw = fs.readFileSync(resolvedPath, 'utf8');
      const serviceAccount = JSON.parse(raw);

      if (
        !serviceAccount ||
        typeof serviceAccount !== 'object' ||
        serviceAccount.type !== 'service_account' ||
        !serviceAccount.project_id ||
        !serviceAccount.client_email ||
        !serviceAccount.private_key
      ) {
        lastError =
          'Service account JSON is invalid or missing required fields (type, project_id, client_email, private_key)';
        console.error(`[Firebase] ${lastError}`);
        return null;
      }

      if (serviceAccount.project_id !== EXPECTED_PROJECT_ID) {
        console.warn(
          `[Firebase] Service account project_id (${serviceAccount.project_id}) does not match expected project (${EXPECTED_PROJECT_ID})`
        );
      }

      return {
        credential: cert(serviceAccount),
        projectId: serviceAccount.project_id,
      };
    } catch (error) {
      lastError = `Failed to load service account JSON: ${sanitizeErrorMessage(error)}`;
      console.error(`[Firebase] ${lastError}`);
      return null;
    }
  }

  if (env.firebaseProjectId && env.firebaseClientEmail && env.firebasePrivateKey) {
    return {
      credential: cert({
        projectId: env.firebaseProjectId,
        clientEmail: env.firebaseClientEmail,
        privateKey: env.firebasePrivateKey,
      }),
      projectId: env.firebaseProjectId,
    };
  }

  lastError =
    'Firebase Admin credentials not configured. Set FIREBASE_SERVICE_ACCOUNT_PATH in .env.';
  console.warn(`[Firebase] ${lastError}`);
  return null;
};

/**
 * Initializes Firebase Admin SDK once when valid credentials are present.
 * Never hardcodes credentials, fabricates credentials, or logs private keys.
 */
const initFirebaseAdmin = () => {
  if (getApps().length > 0) {
    initialized = true;
    initAttempted = true;
    configuredProjectId =
      configuredProjectId || getApp().options.projectId || null;
    lastError = null;
    return true;
  }

  if (initAttempted) {
    return initialized;
  }
  initAttempted = true;

  const config = resolveCredentialConfig();
  if (!config) {
    initialized = false;
    return false;
  }

  try {
    initializeApp({
      credential: config.credential,
      projectId: config.projectId,
    });
    initialized = true;
    configuredProjectId = config.projectId;
    lastError = null;
    console.info(
      `[Firebase] Firebase Admin SDK initialized for project "${configuredProjectId}"`
    );
    return true;
  } catch (error) {
    lastError = `Initialization failed: ${sanitizeErrorMessage(error)}`;
    console.error(`[Firebase] ${lastError}`);
    initialized = false;
    return false;
  }
};

const isFirebaseConfigured = () => initFirebaseAdmin();

const getFirebaseProjectId = () => {
  if (configuredProjectId) {
    return configuredProjectId;
  }
  if (getApps().length > 0) {
    return getApp().options.projectId || null;
  }
  return null;
};

const getFirebaseStatus = () => ({
  initialized: getApps().length > 0 && initialized,
  projectId: getFirebaseProjectId(),
  expectedProjectId: EXPECTED_PROJECT_ID,
  error: lastError,
});

const getMessaging = () => {
  if (!initFirebaseAdmin()) {
    return null;
  }
  return getAdminMessaging();
};

module.exports = {
  EXPECTED_PROJECT_ID,
  initFirebaseAdmin,
  isFirebaseConfigured,
  getFirebaseProjectId,
  getFirebaseStatus,
  getMessaging,
};
