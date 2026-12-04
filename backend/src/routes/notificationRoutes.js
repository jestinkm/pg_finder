const express = require('express');
const notificationController = require('../controllers/notificationController');
const authenticate = require('../middleware/authMiddleware');
const validateRequest = require('../middleware/validateRequest');
const {
  registerDeviceValidation,
  removeDeviceValidation,
  updatePreferencesValidation,
  sendTestNotificationValidation,
} = require('../validators/notificationValidators');

const router = express.Router();

router.use(authenticate);

router.get('/', notificationController.getMyNotifications);

router.get('/daily-quote', notificationController.getDailyQuote);

router.get('/preferences', notificationController.getPreferences);

router.post(
  '/register-device',
  registerDeviceValidation,
  validateRequest,
  notificationController.registerDevice
);

router.post(
  '/remove-device',
  removeDeviceValidation,
  validateRequest,
  notificationController.removeDevice
);

router.patch(
  '/preferences',
  updatePreferencesValidation,
  validateRequest,
  notificationController.updatePreferences
);

router.post(
  '/test',
  sendTestNotificationValidation,
  validateRequest,
  notificationController.sendTestNotification
);

module.exports = router;

