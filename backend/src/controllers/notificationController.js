const ApiResponse = require('../utils/ApiResponse');
const notificationService = require('../services/notificationService');

/**
 * POST /api/notifications/register-device
 */
const registerDevice = async (req, res) => {
  const device = await notificationService.registerDevice(req.user._id, req.body);

  return ApiResponse.ok(res, {
    statusCode: 201,
    message: 'Device token registered successfully',
    data: { device },
  });
};

/**
 * POST /api/notifications/remove-device
 */
const removeDevice = async (req, res) => {
  const result = await notificationService.removeDevice(
    req.user._id,
    req.body.token
  );

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Device token removed successfully',
    data: result,
  });
};

/**
 * GET /api/notifications
 */
const getMyNotifications = async (req, res) => {
  const result = await notificationService.getUserNotifications(req.user._id);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Notifications fetched successfully',
    data: result,
  });
};

/**
 * GET /api/notifications/daily-quote
 */
const getDailyQuote = async (_req, res) => {
  const quote = await notificationService.getLatestDailyQuote();

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Daily quote fetched successfully',
    data: { quote },
  });
};

/**
 * GET /api/notifications/preferences
 */
const getPreferences = async (req, res) => {
  const result = await notificationService.getPreferences(req.user._id);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Notification preferences fetched successfully',
    data: result,
  });
};

/**
 * PATCH /api/notifications/preferences
 */
const updatePreferences = async (req, res) => {
  const result = await notificationService.updatePreferences(
    req.user._id,
    req.body
  );

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Notification preferences updated',
    data: result,
  });
};

/**
 * POST /api/notifications/test
 */
const sendTestNotification = async (req, res) => {
  const result = await notificationService.sendTestNotification(
    req.user._id,
    req.body
  );

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Test notification processed',
    data: result,
  });
};

module.exports = {
  registerDevice,
  removeDevice,
  getMyNotifications,
  getDailyQuote,
  getPreferences,
  updatePreferences,
  sendTestNotification,
};

