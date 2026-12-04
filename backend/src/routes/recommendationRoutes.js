const express = require('express');
const recommendationController = require('../controllers/recommendationController');
const authenticate = require('../middleware/authMiddleware');
const { requireUser } = require('../middleware/roleMiddleware');
const validateRequest = require('../middleware/validateRequest');
const {
  getRecommendationsValidation,
  updatePreferencesValidation,
} = require('../validators/recommendationValidators');

const router = express.Router();

// Restrict recommendations and saved preferences to authenticated student/employee users
router.use(authenticate, requireUser);

router.get(
  '/',
  getRecommendationsValidation,
  validateRequest,
  recommendationController.getRecommendations
);

router.get('/preferences', recommendationController.getPreferences);

router.put(
  '/preferences',
  updatePreferencesValidation,
  validateRequest,
  recommendationController.updatePreferences
);

module.exports = router;
