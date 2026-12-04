const { body, param, query } = require('express-validator');

const pgIdParamValidation = [
  param('pgId').isMongoId().withMessage('Invalid PG listing ID'),
];

const reviewIdParamValidation = [
  param('reviewId').isMongoId().withMessage('Invalid review ID'),
];

const ratingRule = body('rating')
  .notEmpty()
  .withMessage('Rating is required')
  .isInt({ min: 1, max: 5 })
  .withMessage('Rating must be a whole number between 1 and 5')
  .toInt();

const commentRule = body('comment')
  .isString()
  .withMessage('Comment must be text')
  .trim()
  .notEmpty()
  .withMessage('Comment is required')
  .isLength({ min: 3, max: 1000 })
  .withMessage('Comment must be between 3 and 1000 characters');

const addReviewValidation = [
  ...pgIdParamValidation,
  ratingRule,
  commentRule,
];

const updateReviewValidation = [
  ...reviewIdParamValidation,
  body('rating')
    .optional()
    .isInt({ min: 1, max: 5 })
    .withMessage('Rating must be a whole number between 1 and 5')
    .toInt(),
  body('comment')
    .optional()
    .isString()
    .withMessage('Comment must be text')
    .trim()
    .isLength({ min: 3, max: 1000 })
    .withMessage('Comment must be between 3 and 1000 characters'),
  body().custom((value) => {
    if (value?.rating === undefined && value?.comment === undefined) {
      throw new Error('Provide a rating or comment to update');
    }
    return true;
  }),
];

const listReviewsQueryValidation = [
  ...pgIdParamValidation,
  query('page')
    .optional()
    .isInt({ min: 1 })
    .withMessage('Page must be a positive integer')
    .toInt(),
  query('limit')
    .optional()
    .isInt({ min: 1, max: 100 })
    .withMessage('Limit must be between 1 and 100')
    .toInt(),
];

module.exports = {
  pgIdParamValidation,
  reviewIdParamValidation,
  addReviewValidation,
  updateReviewValidation,
  listReviewsQueryValidation,
};
