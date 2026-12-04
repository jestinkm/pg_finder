const { body, query } = require('express-validator');

const GENDER_PREFERENCES = ['boys', 'girls', 'unisex'];
const ROOM_TYPES = ['AC', 'Non-AC'];
const FOOD_PREFERENCES = ['with_food', 'without_food'];

const getRecommendationsValidation = [
  query('latitude')
    .optional({ values: 'falsy' })
    .isFloat({ min: -90, max: 90 })
    .withMessage('Latitude must be between -90 and 90'),
  query('longitude')
    .optional({ values: 'falsy' })
    .isFloat({ min: -180, max: 180 })
    .withMessage('Longitude must be between -180 and 180'),
  query('limit')
    .optional({ values: 'falsy' })
    .isInt({ min: 1, max: 50 })
    .withMessage('Limit must be between 1 and 50'),
];

const updatePreferencesValidation = [
  body('reset').optional().isBoolean().withMessage('Reset flag must be boolean'),
  body('preferredLocation')
    .optional({ values: 'null' })
    .isString()
    .withMessage('Preferred location must be a string')
    .trim()
    .isLength({ max: 200 })
    .withMessage('Preferred location cannot exceed 200 characters'),
  body('latitude')
    .optional({ values: 'null' })
    .isFloat({ min: -90, max: 90 })
    .withMessage('Latitude must be between -90 and 90')
    .custom((value, { req }) => {
      const hasLng =
        req.body?.longitude !== undefined &&
        req.body?.longitude !== null &&
        req.body?.longitude !== '';
      if (value !== undefined && value !== null && value !== '' && !hasLng) {
        throw new Error('Longitude is required when latitude is provided');
      }
      return true;
    }),
  body('longitude')
    .optional({ values: 'null' })
    .isFloat({ min: -180, max: 180 })
    .withMessage('Longitude must be between -180 and 180')
    .custom((value, { req }) => {
      const hasLat =
        req.body?.latitude !== undefined &&
        req.body?.latitude !== null &&
        req.body?.latitude !== '';
      if (value !== undefined && value !== null && value !== '' && !hasLat) {
        throw new Error('Latitude is required when longitude is provided');
      }
      return true;
    }),
  body('minRent')
    .optional({ values: 'null' })
    .isFloat({ min: 0 })
    .withMessage('Minimum rent cannot be negative'),
  body('maxRent')
    .optional({ values: 'null' })
    .isFloat({ min: 0 })
    .withMessage('Maximum rent cannot be negative')
    .custom((value, { req }) => {
      const minRent = req.body?.minRent;
      if (
        minRent !== undefined &&
        minRent !== null &&
        minRent !== '' &&
        value !== undefined &&
        value !== null &&
        value !== '' &&
        Number(value) < Number(minRent)
      ) {
        throw new Error(
          'Maximum rent must be greater than or equal to minimum rent'
        );
      }
      return true;
    }),
  body('genderPreference')
    .optional({ values: 'null' })
    .isIn(GENDER_PREFERENCES)
    .withMessage('Gender preference must be one of: boys, girls, unisex'),
  body('roomType')
    .optional({ values: 'null' })
    .isIn(ROOM_TYPES)
    .withMessage('Room type must be either AC or Non-AC'),
  body('foodPreference')
    .optional({ values: 'null' })
    .isIn(FOOD_PREFERENCES)
    .withMessage('Food preference must be either with_food or without_food'),
  body('sharingPreference')
    .optional({ values: 'null' })
    .isInt({ min: 1, max: 10 })
    .withMessage('Sharing preference must be between 1 and 10'),
  body('maxDistanceKm')
    .optional({ values: 'null' })
    .isFloat({ min: 1, max: 100 })
    .withMessage('Maximum distance must be between 1 and 100 km'),
];

module.exports = {
  getRecommendationsValidation,
  updatePreferencesValidation,
};
