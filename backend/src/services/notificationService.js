const DailyNotificationLog = require('../models/DailyNotificationLog');
const DeviceToken = require('../models/DeviceToken');
const Notification = require('../models/Notification');
const PG = require('../models/PG');
const Quote = require('../models/Quote');
const User = require('../models/User');
const { ROLES } = require('../constants/roles');
const ApiError = require('../utils/ApiError');
const fcmService = require('./fcmService');
const {
  ensureSeedQuotes,
  getKolkataDateKey,
} = require('./dailyQuoteScheduler');

const inFlightNewPgIds = new Set();
const inFlightBookingIds = new Set();
const inFlightChatMessageIds = new Set();

const normalizeId = (value) => {
  if (!value) return '';
  if (typeof value === 'string') return value.trim();
  if (typeof value === 'object' && value._id && value._id !== value) {
    return normalizeId(value._id);
  }
  return String(value).trim();
};

/**
 * Redacts email addresses and phone-number-like digit sequences from preview
 * snippets so sensitive personal contact details never appear in push payloads.
 */
const redactSensitiveContactInfo = (rawText) => {
  if (typeof rawText !== 'string') return '';
  return rawText
    .replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi, '[email]')
    .replace(/(?:\+?\d[\d\s\-().]{6,}\d)/g, '[number]')
    .trim();
};

const formatRentInr = (value) => {
  const num = Number(value);
  if (Number.isNaN(num)) return '';
  return num.toLocaleString('en-IN');
};

const buildNewPgNotificationPayload = (pg) => {
  const pgId = pg._id.toString();
  const pgName = String(pg.pgName || '').trim();
  const location = String(pg.address || '').trim();
  const minRent = pg.rent?.minimum;
  const maxRent = pg.rent?.maximum;

  let rentSummary = '';
  if (minRent !== undefined && minRent !== null && maxRent !== undefined && maxRent !== null) {
    rentSummary = ` - ₹${formatRentInr(minRent)} to ₹${formatRentInr(maxRent)}`;
  } else if (minRent !== undefined && minRent !== null) {
    rentSummary = ` - ₹${formatRentInr(minRent)}/mo`;
  }

  const title = 'New PG Available!';
  const body = `New PG added: ${pgName} in ${location}${rentSummary}. Check it out now!`;

  return {
    title,
    body,
    data: {
      type: 'pg_added',
      pgId,
      title,
      body,
      pgName,
      location,
      minRent: minRent !== undefined && minRent !== null ? String(minRent) : '',
      maxRent: maxRent !== undefined && maxRent !== null ? String(maxRent) : '',
    },
  };
};

/**
 * Registers or refreshes an FCM device token for the authenticated user.
 * Supports multiple devices per user and reassigns token ownership on login.
 */
const registerDevice = async (userId, { token, platform = 'android' }) => {
  const device = await DeviceToken.findOneAndUpdate(
    { token },
    {
      $set: {
        user: userId,
        platform,
        isActive: true,
        lastUsedAt: new Date(),
      },
    },
    {
      upsert: true,
      returnDocument: 'after',
      runValidators: true,
    }
  );

  return device;
};

/**
 * Removes an FCM device token belonging strictly to the authenticated user.
 */
const removeDevice = async (userId, token) => {
  const deleted = await DeviceToken.findOneAndDelete({ user: userId, token });
  if (!deleted) {
    throw new ApiError(404, 'Device token not found for this user');
  }
  return { removed: true };
};

/**
 * Retrieves the selected daily quote for today (Asia/Kolkata) or the latest
 * active quote from MongoDB.
 */
const getLatestDailyQuote = async () => {
  const todayKey = getKolkataDateKey();
  const todayLog = await DailyNotificationLog.findOne({ dateKey: todayKey })
    .populate('quote', 'text author category lastSentDateKey');

  if (todayLog && todayLog.quote) {
    return {
      text: todayLog.quote.text,
      author: todayLog.quote.author || 'PG Finder',
      category: todayLog.quote.category || 'Motivation',
      date: todayLog.dateKey,
    };
  }

  const latestLog = await DailyNotificationLog.findOne()
    .sort({ dateKey: -1 })
    .populate('quote', 'text author category lastSentDateKey');

  if (latestLog && latestLog.quote) {
    return {
      text: latestLog.quote.text,
      author: latestLog.quote.author || 'PG Finder',
      category: latestLog.quote.category || 'Motivation',
      date: latestLog.dateKey,
    };
  }

  await ensureSeedQuotes();
  const fallbackQuote = await Quote.findOne({ isActive: true })
    .sort({ lastSentDateKey: -1, createdAt: 1 })
    .select('text author category lastSentDateKey');

  if (!fallbackQuote) {
    return null;
  }

  return {
    text: fallbackQuote.text,
    author: fallbackQuote.author || 'PG Finder',
    category: fallbackQuote.category || 'Motivation',
    date: fallbackQuote.lastSentDateKey || todayKey,
  };
};

/**
 * Returns the authenticated user's notification preferences.
 */
const getPreferences = async (userId) => {
  const user = await User.findById(userId).select('dailyQuoteEnabled');
  if (!user) {
    throw new ApiError(404, 'User not found');
  }
  return {
    dailyQuoteEnabled: user.dailyQuoteEnabled !== false,
  };
};

/**
 * Returns the authenticated user's notification history, quote preference,
 * and the latest daily quote.
 */
const getUserNotifications = async (userId) => {
  const [notifications, user, latestQuote] = await Promise.all([
    Notification.find({ user: userId }).sort({ createdAt: -1 }).limit(50),
    User.findById(userId).select('dailyQuoteEnabled'),
    getLatestDailyQuote(),
  ]);

  const dailyQuoteEnabled = user ? user.dailyQuoteEnabled !== false : true;

  return {
    notifications,
    dailyQuoteEnabled,
    latestQuote,
  };
};

/**
 * Updates notification preferences (e.g. dailyQuoteEnabled) for the user.
 */
const updatePreferences = async (userId, { dailyQuoteEnabled }) => {
  const user = await User.findByIdAndUpdate(
    userId,
    { $set: { dailyQuoteEnabled } },
    { returnDocument: 'after' }
  ).select('dailyQuoteEnabled');

  if (!user) {
    throw new ApiError(404, 'User not found');
  }

  return {
    dailyQuoteEnabled: user.dailyQuoteEnabled !== false,
  };
};

/**
 * Persists notification history records and sends FCM push notifications to
 * multiple registered users.
 */
const sendNotificationToUsers = async ({
  userIds,
  title,
  body,
  type = 'general',
  data = {},
}) => {
  const uniqueUserIds = [
    ...new Set(
      (Array.isArray(userIds) ? userIds : []).map(normalizeId).filter(Boolean)
    ),
  ];

  if (uniqueUserIds.length === 0) {
    return {
      notifiedUsers: 0,
      fcm: await fcmService.sendToUsers([], { title, body, data }),
    };
  }

  await Notification.insertMany(
    uniqueUserIds.map((userId) => ({
      user: userId,
      title,
      body,
      type,
      data,
    }))
  );

  let fcm;
  try {
    fcm = await fcmService.sendToUsers(uniqueUserIds, {
      title,
      body,
      data,
    });
  } catch (error) {
    console.error('[Notifications] FCM dispatch failed:', error.message);
    fcm = {
      configured: true,
      sentCount: 0,
      failureCount: uniqueUserIds.length,
      invalidTokens: [],
      errors: [{ code: 'messaging/dispatch-error', message: error.message }],
    };
  }

  return {
    notifiedUsers: uniqueUserIds.length,
    fcm,
  };
};

/**
 * Creates notification history records and sends FCM push notifications to
 * active user devices (`role: 'user'`), excluding the creating PG owner,
 * and prevents duplicate notifications for the same PG creation event.
 */
const notifyUsersOfNewPg = async (pg) => {
  if (!pg || !pg._id) {
    return {
      skipped: true,
      reason: 'Missing PG identifier',
      notifiedUsers: 0,
      fcm: await fcmService.sendToUsers([], { title: '', body: '' }),
    };
  }

  const pgId = pg._id.toString();
  if (inFlightNewPgIds.has(pgId)) {
    return {
      skipped: true,
      reason: 'Notification dispatch already in progress for this PG',
      notifiedUsers: 0,
      fcm: await fcmService.sendToUsers([], { title: '', body: '' }),
    };
  }

  inFlightNewPgIds.add(pgId);
  try {
    const alreadyNotified = await Notification.exists({
      type: { $in: ['pg_added', 'new_pg'] },
      'data.pgId': pgId,
    });
    if (alreadyNotified) {
      return {
        skipped: true,
        reason: 'New PG notification already sent for this listing',
        notifiedUsers: 0,
        fcm: await fcmService.sendToUsers([], { title: '', body: '' }),
      };
    }

    const ownerId = pg.owner?._id || pg.owner;
    const users = await User.find({
      role: ROLES.USER,
      ...(ownerId ? { _id: { $ne: ownerId } } : {}),
    }).select('_id');
    const userIds = users.map((u) => u._id);

    const { title, body, data } = buildNewPgNotificationPayload(pg);

    return await sendNotificationToUsers({
      userIds,
      title,
      body,
      type: 'pg_added',
      data,
    });
  } finally {
    inFlightNewPgIds.delete(pgId);
  }
};

/**
 * Sends a test notification via Firebase Admin SDK to the authenticated user's
 * registered device tokens and persists an in-app notification record.
 */
const sendTestNotification = async (
  userId,
  { title, body, type = 'general', data = {} } = {}
) => {
  const resolvedTitle = title || 'PG Finder Test Notification';
  const resolvedBody =
    body || 'Push notifications are working on this device!';
  const resolvedData = {
    ...(data && typeof data === 'object' ? data : {}),
    type,
    source: 'test',
  };

  const result = await sendNotificationToUsers({
    userIds: [userId],
    title: resolvedTitle,
    body: resolvedBody,
    type,
    data: resolvedData,
  });

  return {
    notifiedUsers: result.notifiedUsers,
    fcm: {
      configured: result.fcm.configured,
      projectId: result.fcm.projectId,
      tokenCount: result.fcm.tokenCount ?? 0,
      sentCount: result.fcm.sentCount,
      failureCount: result.fcm.failureCount,
      invalidTokensRemoved: Array.isArray(result.fcm.invalidTokens)
        ? result.fcm.invalidTokens.length
        : 0,
      errors: result.fcm.errors || [],
      ...(result.fcm.reason ? { reason: result.fcm.reason } : {}),
    },
  };
};

/**
 * Sends a notification + FCM push to the PG owner when a user submits a
 * booking enquiry.
 */
const notifyOwnerOfBookingRequest = async ({ booking, pg, user }) => {
  const ownerId = normalizeId(booking?.owner || pg?.owner);
  const requestId = normalizeId(booking?._id || booking);
  if (!ownerId || !requestId) return null;

  const applicantId = normalizeId(booking?.user || user?._id || user);
  if (applicantId && applicantId === ownerId) {
    return null;
  }

  const dedupeKey = `${ownerId}:${requestId}`;
  if (inFlightBookingIds.has(dedupeKey)) {
    return null;
  }
  inFlightBookingIds.add(dedupeKey);

  try {
    const alreadyNotified = await Notification.exists({
      user: ownerId,
      type: 'booking_request',
      $or: [{ 'data.requestId': requestId }, { 'data.bookingId': requestId }],
    });
    if (alreadyNotified) {
      return null;
    }

    const pgId = normalizeId(pg?._id || pg || booking?.pg);
    const pgName =
      redactSensitiveContactInfo(
        String(pg?.pgName || booking?.pg?.pgName || '').trim()
      ) || 'your PG';
    const seekerName =
      redactSensitiveContactInfo(
        String(user?.name || booking?.user?.name || '').trim()
      ) || 'A PG seeker';
    const moveInLabel = booking?.moveInDate
      ? new Date(booking.moveInDate).toISOString().split('T')[0]
      : '';
    const duration = String(booking?.duration || '').trim();
    const safeMessagePreview = redactSensitiveContactInfo(
      String(booking?.message || '').trim()
    ).slice(0, 140);

    const title = 'New PG Enquiry!';
    const body = 'You received a new enquiry for your PG.';

    return await sendNotificationToUsers({
      userIds: [ownerId],
      title,
      body,
      type: 'booking_request',
      data: {
        type: 'booking_request',
        requestId,
        bookingId: requestId,
        pgId,
        pgName,
        seekerName,
        moveInDate: moveInLabel,
        duration,
        ...(safeMessagePreview ? { messagePreview: safeMessagePreview } : {}),
        status: booking?.status || 'Pending',
        title,
        body,
      },
    });
  } finally {
    inFlightBookingIds.delete(dedupeKey);
  }
};

/**
 * Sends a notification + FCM push to the requesting user when an owner
 * accepts or rejects their booking enquiry.
 */
const notifyUserOfBookingDecision = async ({ booking, pg }) => {
  const userId = normalizeId(booking?.user);
  if (!userId) return null;

  const pgId = normalizeId(pg?._id || pg || booking?.pg);
  const pgName =
    redactSensitiveContactInfo(
      String(pg?.pgName || booking?.pg?.pgName || '').trim()
    ) || 'PG stay';
  const statusLower = String(booking.status || '').toLowerCase();

  const title = `Booking ${booking.status}`;
  const body = `Your booking enquiry for ${pgName} was ${statusLower} by the PG owner.`;

  return sendNotificationToUsers({
    userIds: [userId],
    title,
    body,
    type: 'booking_status',
    data: {
      type: 'booking_status',
      bookingId: normalizeId(booking?._id),
      pgId,
      pgName,
      status: booking.status,
      title,
      body,
    },
  });
};

/**
 * Sends a notification + FCM push to the recipient when a new chat message is sent.
 */
const notifyUserOfChatMessage = async ({
  conversation,
  message,
  sender,
  recipientId,
  pg,
}) => {
  const conversationId = normalizeId(conversation?._id || conversation);
  const targetUserId = normalizeId(recipientId);
  if (!targetUserId || !conversationId) return null;

  const senderId = normalizeId(sender || message?.sender);
  if (senderId && targetUserId === senderId) {
    return null;
  }

  const messageId = normalizeId(message?._id);
  const dedupeKey = messageId ? `${targetUserId}:${messageId}` : '';
  if (dedupeKey && inFlightChatMessageIds.has(dedupeKey)) {
    return null;
  }
  if (dedupeKey) {
    inFlightChatMessageIds.add(dedupeKey);
  }

  try {
    if (messageId) {
      const alreadyNotified = await Notification.exists({
        user: targetUserId,
        type: 'chat_message',
        'data.messageId': messageId,
      });
      if (alreadyNotified) {
        return null;
      }
    }

    const pgId = normalizeId(pg || conversation?.pg);
    let resolvedSenderName = redactSensitiveContactInfo(
      String(sender?.name || message?.sender?.name || '').trim()
    );
    if (!resolvedSenderName && senderId) {
      const senderDoc = await User.findById(senderId).select('name').lean();
      resolvedSenderName = redactSensitiveContactInfo(
        String(senderDoc?.name || '').trim()
      );
    }
    const senderName = resolvedSenderName || 'Someone';

    let resolvedPgName = redactSensitiveContactInfo(
      String(pg?.pgName || conversation?.pg?.pgName || '').trim()
    );
    if (!resolvedPgName && pgId) {
      const pgDoc = await PG.findById(pgId).select('pgName').lean();
      resolvedPgName = redactSensitiveContactInfo(
        String(pgDoc?.pgName || '').trim()
      );
    }
    const pgName = resolvedPgName || 'PG Listing';

    const safePreview = redactSensitiveContactInfo(
      String(message?.text || '').trim()
    ).slice(0, 120);

    const title = `${senderName} • ${pgName}`;
    const body = safePreview || 'Sent you a message';

    return await sendNotificationToUsers({
      userIds: [targetUserId],
      title,
      body,
      type: 'chat_message',
      data: {
        type: 'chat_message',
        ...(messageId ? { messageId } : {}),
        conversationId,
        pgId,
        pgName,
        senderId,
        senderName,
        title,
        body,
      },
    });
  } finally {
    if (dedupeKey) {
      inFlightChatMessageIds.delete(dedupeKey);
    }
  }
};

module.exports = {
  registerDevice,
  removeDevice,
  getUserNotifications,
  getLatestDailyQuote,
  getPreferences,
  updatePreferences,
  sendNotificationToUsers,
  notifyUsersOfNewPg,
  notifyOwnerOfBookingRequest,
  notifyUserOfBookingDecision,
  notifyUserOfChatMessage,
  sendTestNotification,
};

