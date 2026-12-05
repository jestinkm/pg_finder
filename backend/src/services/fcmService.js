const DeviceToken = require('../models/DeviceToken');
const firebaseConfig = require('../config/firebase');

const INVALID_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

const stringifyData = (data = {}) => {
  const result = {};
  for (const [key, value] of Object.entries(data)) {
    if (value !== undefined && value !== null) {
      result[key] = String(value);
    }
  }
  return result;
};

const sanitizeFcmError = (error) => {
  if (!error) {
    return { code: 'messaging/unknown-error', message: 'Unknown FCM error' };
  }
  const rawMessage = String(error.message || 'Unknown FCM error').replace(
    /-----BEGIN [^-]+-----[\s\S]*?-----END [^-]+-----/g,
    '[REDACTED]'
  );
  return {
    code: error.code || 'messaging/unknown-error',
    message: rawMessage,
  };
};

/**
 * Sends a push notification to multiple FCM device tokens in batches of 500
 * and deactivates any invalid or expired tokens reported by FCM.
 */
const sendMulticastToTokens = async (tokens, { title, body, data = {} }) => {
  const uniqueTokens = [
    ...new Set(
      (Array.isArray(tokens) ? tokens : [])
        .map((token) => (typeof token === 'string' ? token.trim() : ''))
        .filter(Boolean)
    ),
  ];

  const projectId = firebaseConfig.getFirebaseProjectId();

  if (uniqueTokens.length === 0) {
    return {
      configured: firebaseConfig.isFirebaseConfigured(),
      projectId,
      sentCount: 0,
      failureCount: 0,
      invalidTokens: [],
      errors: [],
    };
  }

  const messaging = firebaseConfig.getMessaging();
  if (!messaging) {
    const status = firebaseConfig.getFirebaseStatus();
    return {
      configured: false,
      projectId: status.projectId,
      sentCount: 0,
      failureCount: uniqueTokens.length,
      invalidTokens: [],
      errors: [],
      reason: status.error || 'Firebase Admin SDK credentials are not configured',
    };
  }

  let sentCount = 0;
  let failureCount = 0;
  const invalidTokens = [];
  const errors = [];
  const stringData = stringifyData(data);

  for (let i = 0; i < uniqueTokens.length; i += 500) {
    const batch = uniqueTokens.slice(i, i + 500);
    try {
      const response = await messaging.sendEachForMulticast({
        tokens: batch,
        notification: { title, body },
        data: stringData,
        android: {
          priority: 'high',
          notification: {
            channelId: 'pg_finder_high_importance',
            clickAction: 'FLUTTER_NOTIFICATION_CLICK',
          },
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
            },
          },
        },
      });

      sentCount += response.successCount;
      failureCount += response.failureCount;

      response.responses.forEach((item, idx) => {
        if (!item.success && item.error) {
          const cleanError = sanitizeFcmError(item.error);
          errors.push(cleanError);
          if (INVALID_TOKEN_CODES.has(cleanError.code)) {
            invalidTokens.push(batch[idx]);
          }
        }
      });
    } catch (error) {
      const cleanError = sanitizeFcmError(error);
      failureCount += batch.length;
      errors.push(cleanError);
      console.error(
        `[FCM] Batch dispatch failed (${cleanError.code}): ${cleanError.message}`
      );
    }
  }

  if (invalidTokens.length > 0) {
    await DeviceToken.deleteMany({ token: { $in: invalidTokens } });
  }

  return {
    configured: true,
    projectId: firebaseConfig.getFirebaseProjectId(),
    sentCount,
    failureCount,
    invalidTokens,
    errors,
  };
};

/**
 * Sends a push notification to a single registered FCM device token.
 */
const sendToToken = async (token, payload) => {
  return sendMulticastToTokens([token], payload);
};

/**
 * Sends a push notification to all active device tokens registered to the
 * provided user IDs.
 */
const sendToUsers = async (userIds, payload) => {
  const uniqueUserIds = [
    ...new Set(
      (Array.isArray(userIds) ? userIds : [])
        .map((id) => (id && id._id ? id._id : id))
        .filter(Boolean)
        .map((id) => String(id).trim())
        .filter(Boolean)
    ),
  ];

  if (uniqueUserIds.length === 0) {
    return {
      userCount: 0,
      tokenCount: 0,
      configured: firebaseConfig.isFirebaseConfigured(),
      projectId: firebaseConfig.getFirebaseProjectId(),
      sentCount: 0,
      failureCount: 0,
      invalidTokens: [],
      errors: [],
    };
  }

  const deviceTokens = await DeviceToken.find({
    user: { $in: uniqueUserIds },
    isActive: true,
  }).select('token');

  const tokens = deviceTokens.map((entry) => entry.token);
  const result = await sendMulticastToTokens(tokens, payload);

  return {
    userCount: uniqueUserIds.length,
    tokenCount: tokens.length,
    ...result,
  };
};

module.exports = {
  INVALID_TOKEN_CODES,
  sendToToken,
  sendToTokens: sendMulticastToTokens,
  sendMulticastToTokens,
  sendToUsers,
};
