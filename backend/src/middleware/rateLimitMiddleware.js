const ApiError = require('../utils/ApiError');

const buckets = new Map();

const pruneExpired = (entries, cutoff) => {
  while (entries.length > 0 && entries[0] <= cutoff) {
    entries.shift();
  }
};

/**
 * Sliding-window per-key rate limiter shared across REST endpoints and
 * Socket.IO event handlers so users cannot bypass limits across transports.
 */
const checkRateLimit = (bucketKey, { windowMs = 60000, max = 30 } = {}) => {
  const now = Date.now();
  const cutoff = now - windowMs;

  let entries = buckets.get(bucketKey);
  if (!entries) {
    entries = [];
    buckets.set(bucketKey, entries);
  }

  pruneExpired(entries, cutoff);

  if (entries.length >= max) {
    const retryAfterMs = Math.max(1000, entries[0] + windowMs - now);
    return {
      allowed: false,
      remaining: 0,
      retryAfterSeconds: Math.ceil(retryAfterMs / 1000),
    };
  }

  entries.push(now);

  // Prevent unbounded memory growth across long-lived processes.
  if (buckets.size > 5000) {
    for (const [key, list] of buckets.entries()) {
      pruneExpired(list, cutoff);
      if (list.length === 0) {
        buckets.delete(key);
      }
    }
  }

  return {
    allowed: true,
    remaining: Math.max(0, max - entries.length),
    retryAfterSeconds: 0,
  };
};

const createRateLimitMiddleware = ({
  prefix,
  windowMs = 60000,
  max = 30,
  message = 'Too many requests. Please slow down and try again shortly.',
}) => {
  return (req, res, next) => {
    const actor = req.user?._id?.toString() || req.ip || 'anonymous';
    const result = checkRateLimit(`${prefix}:${actor}`, { windowMs, max });

    if (!result.allowed) {
      res.set('Retry-After', String(result.retryAfterSeconds));
      return next(new ApiError(429, message));
    }

    return next();
  };
};

const CHAT_MESSAGE_WINDOW_MS = 60 * 1000;
const CHAT_MESSAGE_MAX_PER_WINDOW = 25;

const checkChatMessageLimit = (userId) =>
  checkRateLimit(`chat_msg:${String(userId || 'anonymous')}`, {
    windowMs: CHAT_MESSAGE_WINDOW_MS,
    max: CHAT_MESSAGE_MAX_PER_WINDOW,
  });

const chatConversationLimiter = createRateLimitMiddleware({
  prefix: 'chat_conv',
  windowMs: 60 * 1000,
  max: 20,
  message: 'Too many chat requests. Please wait a moment before trying again.',
});

const chatMessageLimiter = createRateLimitMiddleware({
  prefix: 'chat_msg',
  windowMs: CHAT_MESSAGE_WINDOW_MS,
  max: CHAT_MESSAGE_MAX_PER_WINDOW,
  message: 'You are sending messages too quickly. Please wait a moment.',
});

module.exports = {
  checkRateLimit,
  checkChatMessageLimit,
  createRateLimitMiddleware,
  chatConversationLimiter,
  chatMessageLimiter,
};
