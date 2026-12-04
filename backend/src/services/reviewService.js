const mongoose = require('mongoose');
const PG = require('../models/PG');
const Review = require('../models/Review');
const ApiError = require('../utils/ApiError');

const USER_PUBLIC_FIELDS = 'name role profilePicture';

/**
 * Recomputes and stores aggregate averageRating and totalReviews for a PG.
 */
const recalculatePgRatingStats = async (pgId) => {
  const objectId = new mongoose.Types.ObjectId(pgId);
  const stats = await Review.aggregate([
    { $match: { pg: objectId } },
    {
      $group: {
        _id: '$pg',
        totalReviews: { $sum: 1 },
        averageRating: { $avg: '$rating' },
      },
    },
  ]);

  const totalReviews = stats.length > 0 ? stats[0].totalReviews : 0;
  const rawAvg = stats.length > 0 ? stats[0].averageRating : 0;
  const averageRating =
    totalReviews > 0 ? Math.round(rawAvg * 10) / 10 : 0;

  await PG.findByIdAndUpdate(pgId, {
    averageRating,
    totalReviews,
  });

  return {
    averageRating,
    totalReviews,
  };
};

/**
 * Fetches reviews and aggregate rating summary for a PG listing.
 */
const getReviewsForPg = async (pgId, { page = 1, limit = 50 } = {}) => {
  const pg = await PG.findById(pgId).select('_id').lean();
  if (!pg) {
    throw new ApiError(404, 'PG listing not found');
  }

  const safePage = Number.isInteger(page) && page >= 1 ? page : 1;
  const safeLimit =
    Number.isInteger(limit) && limit >= 1 && limit <= 100 ? limit : 50;
  const skip = (safePage - 1) * safeLimit;

  const [reviews, summary] = await Promise.all([
    Review.find({ pg: pgId })
      .populate('user', USER_PUBLIC_FIELDS)
      .sort({ createdAt: -1 })
      .skip(skip)
      .limit(safeLimit),
    recalculatePgRatingStats(pgId),
  ]);

  return {
    reviews,
    summary,
    pagination: {
      total: summary.totalReviews,
      page: safePage,
      limit: safeLimit,
      totalPages: Math.max(1, Math.ceil(summary.totalReviews / safeLimit)),
    },
  };
};

/**
 * Adds a single review by an authenticated user for an active PG listing.
 */
const addReview = async ({ pgId, userId, rating, comment }) => {
  const pg = await PG.findById(pgId).select('_id owner isActive').lean();
  if (!pg || pg.isActive === false || !pg.owner) {
    throw new ApiError(404, 'PG listing not found or unavailable');
  }

  if (pg.owner.toString() === userId.toString()) {
    throw new ApiError(403, 'PG owners cannot review their own PG listing');
  }

  const existing = await Review.exists({ pg: pgId, user: userId });
  if (existing) {
    throw new ApiError(
      409,
      'You have already reviewed this PG. You can edit or delete your review.'
    );
  }

  let review;
  try {
    review = await Review.create({
      pg: pgId,
      user: userId,
      rating,
      comment,
    });
  } catch (error) {
    if (error && error.code === 11000) {
      throw new ApiError(
        409,
        'You have already reviewed this PG. You can edit or delete your review.'
      );
    }
    throw error;
  }

  await review.populate('user', USER_PUBLIC_FIELDS);
  const summary = await recalculatePgRatingStats(pgId);

  return {
    review,
    summary,
  };
};

/**
 * Edits an existing review owned by the authenticated user.
 */
const updateReview = async ({ reviewId, userId, rating, comment }) => {
  const review = await Review.findById(reviewId);
  if (!review) {
    throw new ApiError(404, 'Review not found');
  }

  if (review.user.toString() !== userId.toString()) {
    throw new ApiError(403, 'You can only edit your own review');
  }

  if (rating !== undefined) {
    review.rating = rating;
  }
  if (comment !== undefined) {
    review.comment = comment;
  }

  await review.save();
  await review.populate('user', USER_PUBLIC_FIELDS);
  const summary = await recalculatePgRatingStats(review.pg);

  return {
    review,
    summary,
  };
};

/**
 * Deletes an existing review owned by the authenticated user.
 */
const deleteReview = async ({ reviewId, userId }) => {
  const review = await Review.findById(reviewId);
  if (!review) {
    throw new ApiError(404, 'Review not found');
  }

  if (review.user.toString() !== userId.toString()) {
    throw new ApiError(403, 'You can only delete your own review');
  }

  const pgId = review.pg;
  await review.deleteOne();
  const summary = await recalculatePgRatingStats(pgId);

  return {
    deletedId: reviewId,
    pgId: pgId.toString(),
    summary,
  };
};

module.exports = {
  recalculatePgRatingStats,
  getReviewsForPg,
  addReview,
  updateReview,
  deleteReview,
};
