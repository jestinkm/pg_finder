const express = require('express');
const reviewController = require('../controllers/reviewController');
const authenticate = require('../middleware/authMiddleware');
const validateRequest = require('../middleware/validateRequest');
const {
  reviewIdParamValidation,
  addReviewValidation,
  updateReviewValidation,
  listReviewsQueryValidation,
} = require('../validators/reviewValidators');

const router = express.Router();

router.get(
  '/pg/:pgId',
  listReviewsQueryValidation,
  validateRequest,
  reviewController.getReviewsForPg
);

router.post(
  '/pg/:pgId',
  authenticate,
  addReviewValidation,
  validateRequest,
  reviewController.addReview
);

router.put(
  '/:reviewId',
  authenticate,
  updateReviewValidation,
  validateRequest,
  reviewController.updateReview
);

router.delete(
  '/:reviewId',
  authenticate,
  reviewIdParamValidation,
  validateRequest,
  reviewController.deleteReview
);

module.exports = router;
