const { body } = require('express-validator');

const registerDeviceValidation = [
  body('token')
    .trim()
    .notEmpty()
    .withMessage('FCM device token is required')
    .isLength({ min: 10 })
    .withMessage('FCM device token is invalid'),
  body('platform')
    .optional({ values: 'falsy' })
    .isIn(['android', 'ios', 'web'])
    .withMessage('Platform must be one of: android, ios, web'),
];

const removeDeviceValidation = [
  body('token')
    .trim()
    .notEmpty()
    .withMessage('FCM device token is required'),
];

const updatePreferencesValidation = [
  body('dailyQuoteEnabled')
    .isBoolean()
    .withMessage('dailyQuoteEnabled must be a boolean'),
];

const sendTestNotificationValidation = [
  body('title')
    .optional({ values: 'falsy' })
    .trim()
    .isLength({ max: 150 })
    .withMessage('Title cannot exceed 150 characters'),
  body('body')
    .optional({ values: 'falsy' })
    .trim()
    .isLength({ max: 500 })
    .withMessage('Body cannot exceed 500 characters'),
  body('type')
    .optional({ values: 'falsy' })
    .isIn(['pg_added', 'new_pg', 'daily_quote', 'general'])
    .withMessage(
      'Notification type must be pg_added, new_pg, daily_quote, or general'
    ),
  body('data')
    .optional()
    .isObject()
    .withMessage('data must be an object'),
];

module.exports = {
  registerDeviceValidation,
  removeDeviceValidation,
  updatePreferencesValidation,
  sendTestNotificationValidation,
};

