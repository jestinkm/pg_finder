const ApiResponse = require('../utils/ApiResponse');
const reviewService = require('../services/reviewService');

/**
 * GET /api/reviews/pg/:pgId
 * Returns reviews, average rating, and total review count for a PG listing.
 */
const getReviewsForPg = async (req, res) => {
  const result = await reviewService.getReviewsForPg(req.params.pgId, {
    page: req.query.page,
    limit: req.query.limit,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Reviews fetched successfully',
    data: result,
  });
};

/**
 * POST /api/reviews/pg/:pgId
 * Adds a review by the authenticated user for a PG listing.
 */
const addReview = async (req, res) => {
  const result = await reviewService.addReview({
    pgId: req.params.pgId,
    userId: req.user._id,
    rating: req.body.rating,
    comment: req.body.comment,
  });

  return ApiResponse.ok(res, {
    statusCode: 201,
    message: 'Review added successfully',
    data: result,
  });
};

/**
 * PUT /api/reviews/:reviewId
 * Updates a review authored by the authenticated user.
 */
const updateReview = async (req, res) => {
  const result = await reviewService.updateReview({
    reviewId: req.params.reviewId,
    userId: req.user._id,
    rating: req.body.rating,
    comment: req.body.comment,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Review updated successfully',
    data: result,
  });
};

/**
 * DELETE /api/reviews/:reviewId
 * Deletes a review authored by the authenticated user.
 */
const deleteReview = async (req, res) => {
  const result = await reviewService.deleteReview({
    reviewId: req.params.reviewId,
    userId: req.user._id,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Review deleted successfully',
    data: result,
  });
};

module.exports = {
  getReviewsForPg,
  addReview,
  updateReview,
  deleteReview,
};
