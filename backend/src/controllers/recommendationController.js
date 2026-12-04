const ApiResponse = require('../utils/ApiResponse');
const recommendationService = require('../services/recommendationService');

/**
 * GET /api/recommendations
 * Returns smart PG recommendations scored against the user's preferences.
 */
const getRecommendations = async (req, res) => {
  const result = await recommendationService.getRecommendationsForUser(
    req.user._id,
    {
      latitude: req.query.latitude,
      longitude: req.query.longitude,
      limit: req.query.limit,
    }
  );

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Recommendations fetched successfully',
    data: result,
  });
};

/**
 * GET /api/recommendations/preferences
 * Returns saved recommendation preferences for the authenticated user.
 */
const getPreferences = async (req, res) => {
  const preferences = await recommendationService.getPreferences(req.user._id);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Recommendation preferences fetched successfully',
    data: { preferences },
  });
};

/**
 * PUT /api/recommendations/preferences
 * Updates recommendation preferences on the authenticated user's profile.
 */
const updatePreferences = async (req, res) => {
  const preferences = await recommendationService.updatePreferences(
    req.user._id,
    req.body
  );

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Recommendation preferences updated successfully',
    data: { preferences },
  });
};

module.exports = {
  getRecommendations,
  getPreferences,
  updatePreferences,
};
