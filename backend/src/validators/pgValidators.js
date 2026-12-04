const { body, param, query } = require('express-validator');

const GENDER_TYPES = ['boys', 'girls', 'unisex'];
const ROOM_TYPES = ['AC', 'Non-AC'];
const FOOD_OPTIONS = ['with_food', 'without_food'];
const PHONE_REGEX = /^\+?[0-9]{10,15}$/;

const imagesArrayValidation = body('images')
  .optional()
  .isArray()
  .withMessage('Images must be an array of Cloudinary image metadata')
  .custom((values) => {
    const valid = values.every(
      (item) =>
        item &&
        typeof item === 'object' &&
        typeof (item.secure_url || item.url) === 'string' &&
        /^https?:\/\/.+/i.test((item.secure_url || item.url).trim()) &&
        typeof item.public_id === 'string' &&
        item.public_id.trim().length > 0
    );
    if (!valid) {
      throw new Error(
        'Each image entry must contain valid secure_url and public_id'
      );
    }
    return true;
  });

const pgIdValidation = [
  param('id').isMongoId().withMessage('Invalid PG listing ID'),
];

const deleteUploadedImageValidation = [
  body('publicId').optional().isString().trim(),
  body('public_id').optional().isString().trim(),
  body('url').optional().isString().trim(),
  body().custom((value) => {
    const hasIdentifier =
      (typeof value?.publicId === 'string' && value.publicId.trim()) ||
      (typeof value?.public_id === 'string' && value.public_id.trim()) ||
      (typeof value?.url === 'string' && value.url.trim());
    if (!hasIdentifier) {
      throw new Error('Provide publicId, public_id, or url of the image to delete');
    }
    return true;
  }),
];

const deletePgImageValidation = [
  ...pgIdValidation,
  ...deleteUploadedImageValidation,
];

const createPgValidation = [
  body('pgName')
    .trim()
    .notEmpty()
    .withMessage('PG name is required')
    .isLength({ min: 2, max: 120 })
    .withMessage('PG name must be between 2 and 120 characters'),
  body('contact')
    .trim()
    .notEmpty()
    .withMessage('Contact number is required')
    .matches(PHONE_REGEX)
    .withMessage('Please provide a valid contact number (10-15 digits)'),
  body('email')
    .optional({ values: 'falsy' })
    .trim()
    .isEmail()
    .withMessage('Please provide a valid email address')
    .toLowerCase(),
  body('address')
    .trim()
    .notEmpty()
    .withMessage('Address is required')
    .isLength({ min: 5, max: 300 })
    .withMessage('Address must be between 5 and 300 characters'),
  body('location')
    .optional({ values: 'null' })
    .isObject()
    .withMessage('Location must be an object with latitude and longitude'),
  body('location.latitude')
    .optional({ values: 'null' })
    .isFloat({ min: -90, max: 90 })
    .withMessage('Latitude must be between -90 and 90'),
  body('location.longitude')
    .optional({ values: 'null' })
    .isFloat({ min: -180, max: 180 })
    .withMessage('Longitude must be between -180 and 180'),
  body('rent')
    .isObject()
    .withMessage('Rent range is required'),
  body('rent.minimum')
    .notEmpty()
    .withMessage('Minimum rent is required')
    .isFloat({ min: 0 })
    .withMessage('Minimum rent cannot be negative'),
  body('rent.maximum')
    .notEmpty()
    .withMessage('Maximum rent is required')
    .isFloat({ min: 0 })
    .withMessage('Maximum rent cannot be negative')
    .custom((value, { req }) => {
      const min = Number(req.body?.rent?.minimum);
      if (!Number.isNaN(min) && Number(value) < min) {
        throw new Error('Maximum rent must be greater than or equal to minimum rent');
      }
      return true;
    }),
  body('genderType')
    .trim()
    .notEmpty()
    .withMessage('Gender type is required')
    .isIn(GENDER_TYPES)
    .withMessage('Gender type must be one of: boys, girls, unisex'),
  body('sharing')
    .optional()
    .isArray()
    .withMessage('Sharing must be an array of numbers')
    .custom((values) => {
      const valid = values.every(
        (v) => Number.isInteger(Number(v)) && Number(v) >= 1 && Number(v) <= 10
      );
      if (!valid) {
        throw new Error('Sharing options must be whole numbers between 1 and 10');
      }
      return true;
    }),
  body('roomType')
    .trim()
    .notEmpty()
    .withMessage('Room type is required')
    .isIn(ROOM_TYPES)
    .withMessage('Room type must be either AC or Non-AC'),
  body('food')
    .trim()
    .notEmpty()
    .withMessage('Food option is required')
    .isIn(FOOD_OPTIONS)
    .withMessage('Food option must be either with_food or without_food'),
  body('features')
    .optional()
    .isArray()
    .withMessage('Features must be an array of strings'),
  body('photos')
    .optional()
    .isArray()
    .withMessage('Photos must be an array of image URLs')
    .custom((values) => {
      const valid = values.every(
        (v) =>
          typeof v === 'string' &&
          (/^https?:\/\/.+/i.test(v.trim()) || v.trim().startsWith('/uploads/'))
      );
      if (!valid) {
        throw new Error(
          'Photos must be valid HTTP(S) URLs or uploaded /uploads/ paths'
        );
      }
      return true;
    }),
  imagesArrayValidation,
  body('isActive')
    .optional()
    .isBoolean()
    .withMessage('isActive must be a boolean'),
];

const updatePgValidation = [
  ...pgIdValidation,
  body('pgName')
    .optional()
    .trim()
    .isLength({ min: 2, max: 120 })
    .withMessage('PG name must be between 2 and 120 characters'),
  body('contact')
    .optional()
    .trim()
    .matches(PHONE_REGEX)
    .withMessage('Please provide a valid contact number (10-15 digits)'),
  body('email')
    .optional({ values: 'falsy' })
    .trim()
    .isEmail()
    .withMessage('Please provide a valid email address')
    .toLowerCase(),
  body('address')
    .optional()
    .trim()
    .isLength({ min: 5, max: 300 })
    .withMessage('Address must be between 5 and 300 characters'),
  body('location')
    .optional({ values: 'null' })
    .isObject()
    .withMessage('Location must be an object'),
  body('location.latitude')
    .optional({ values: 'null' })
    .isFloat({ min: -90, max: 90 })
    .withMessage('Latitude must be between -90 and 90'),
  body('location.longitude')
    .optional({ values: 'null' })
    .isFloat({ min: -180, max: 180 })
    .withMessage('Longitude must be between -180 and 180'),
  body('rent')
    .optional()
    .isObject()
    .withMessage('Rent must be an object'),
  body('rent.minimum')
    .optional()
    .isFloat({ min: 0 })
    .withMessage('Minimum rent cannot be negative'),
  body('rent.maximum')
    .optional()
    .isFloat({ min: 0 })
    .withMessage('Maximum rent cannot be negative'),
  body('genderType')
    .optional()
    .trim()
    .isIn(GENDER_TYPES)
    .withMessage('Gender type must be one of: boys, girls, unisex'),
  body('sharing')
    .optional()
    .isArray()
    .withMessage('Sharing must be an array of numbers')
    .custom((values) => {
      const valid = values.every(
        (v) => Number.isInteger(Number(v)) && Number(v) >= 1 && Number(v) <= 10
      );
      if (!valid) {
        throw new Error('Sharing options must be whole numbers between 1 and 10');
      }
      return true;
    }),
  body('roomType')
    .optional()
    .trim()
    .isIn(ROOM_TYPES)
    .withMessage('Room type must be either AC or Non-AC'),
  body('food')
    .optional()
    .trim()
    .isIn(FOOD_OPTIONS)
    .withMessage('Food option must be either with_food or without_food'),
  body('features')
    .optional()
    .isArray()
    .withMessage('Features must be an array of strings'),
  body('photos')
    .optional()
    .isArray()
    .withMessage('Photos must be an array of image URLs')
    .custom((values) => {
      const valid = values.every(
        (v) =>
          typeof v === 'string' &&
          (/^https?:\/\/.+/i.test(v.trim()) || v.trim().startsWith('/uploads/'))
      );
      if (!valid) {
        throw new Error(
          'Photos must be valid HTTP(S) URLs or uploaded /uploads/ paths'
        );
      }
      return true;
    }),
  imagesArrayValidation,
  body('isActive')
    .optional()
    .isBoolean()
    .withMessage('isActive must be a boolean'),
];

const listPgQueryValidation = [
  query('minRent')
    .optional({ values: 'falsy' })
    .isFloat({ min: 0 })
    .withMessage('minRent must be a non-negative number'),
  query('maxRent')
    .optional({ values: 'falsy' })
    .isFloat({ min: 0 })
    .withMessage('maxRent must be a non-negative number')
    .custom((value, { req }) => {
      const min = Number(req.query?.minRent);
      if (req.query?.minRent !== undefined && req.query.minRent !== '' && Number(value) < min) {
        throw new Error('maxRent must be greater than or equal to minRent');
      }
      return true;
    }),
  query('genderType')
    .optional({ values: 'falsy' })
    .isIn(GENDER_TYPES)
    .withMessage('genderType must be one of: boys, girls, unisex'),
  query('roomType')
    .optional({ values: 'falsy' })
    .isIn(ROOM_TYPES)
    .withMessage('roomType must be AC or Non-AC'),
  query('food')
    .optional({ values: 'falsy' })
    .isIn(FOOD_OPTIONS)
    .withMessage('food must be with_food or without_food'),
  query('sharing')
    .optional({ values: 'falsy' })
    .isInt({ min: 1, max: 10 })
    .withMessage('sharing must be an integer between 1 and 10'),
  query('sort')
    .optional({ values: 'falsy' })
    .isIn(['newest', 'rent_asc', 'rent_desc'])
    .withMessage('sort must be one of: newest, rent_asc, rent_desc'),
  query('page')
    .optional({ values: 'falsy' })
    .isInt({ min: 1 })
    .withMessage('page must be at least 1'),
  query('limit')
    .optional({ values: 'falsy' })
    .isInt({ min: 1, max: 100 })
    .withMessage('limit must be between 1 and 100'),
];

const nearbyPgQueryValidation = [
  query('latitude')
    .optional({ values: 'falsy' })
    .isFloat({ min: -90, max: 90 })
    .withMessage('latitude must be between -90 and 90'),
  query('lat')
    .optional({ values: 'falsy' })
    .isFloat({ min: -90, max: 90 })
    .withMessage('lat must be between -90 and 90'),
  query('longitude')
    .optional({ values: 'falsy' })
    .isFloat({ min: -180, max: 180 })
    .withMessage('longitude must be between -180 and 180'),
  query('lng')
    .optional({ values: 'falsy' })
    .isFloat({ min: -180, max: 180 })
    .withMessage('lng must be between -180 and 180'),
  query('radius')
    .optional({ values: 'falsy' })
    .isFloat({ gt: 0, max: 100 })
    .withMessage('radius must be greater than 0 and at most 100 km'),
  query('radiusKm')
    .optional({ values: 'falsy' })
    .isFloat({ gt: 0, max: 100 })
    .withMessage('radiusKm must be greater than 0 and at most 100 km'),
  query('minRent')
    .optional({ values: 'falsy' })
    .isFloat({ min: 0 })
    .withMessage('minRent must be a non-negative number'),
  query('maxRent')
    .optional({ values: 'falsy' })
    .isFloat({ min: 0 })
    .withMessage('maxRent must be a non-negative number'),
  query('genderType')
    .optional({ values: 'falsy' })
    .isIn(GENDER_TYPES)
    .withMessage('genderType must be one of: boys, girls, unisex'),
  query('roomType')
    .optional({ values: 'falsy' })
    .isIn(ROOM_TYPES)
    .withMessage('roomType must be AC or Non-AC'),
  query('food')
    .optional({ values: 'falsy' })
    .isIn(FOOD_OPTIONS)
    .withMessage('food must be with_food or without_food'),
  query('sharing')
    .optional({ values: 'falsy' })
    .isInt({ min: 1, max: 10 })
    .withMessage('sharing must be an integer between 1 and 10'),
  query('sort')
    .optional({ values: 'falsy' })
    .isIn(['distance', 'rent_asc', 'rent_desc'])
    .withMessage('sort must be one of: distance, rent_asc, rent_desc'),
];

module.exports = {
  pgIdValidation,
  createPgValidation,
  updatePgValidation,
  deleteUploadedImageValidation,
  deletePgImageValidation,
  listPgQueryValidation,
  nearbyPgQueryValidation,
};

