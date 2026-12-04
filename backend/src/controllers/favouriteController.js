const ApiResponse = require('../utils/ApiResponse');
const favouriteService = require('../services/favouriteService');

/**
 * POST /api/favourites/:pgId
 * Adds a PG listing to the authenticated user's favourites.
 */
const addFavourite = async (req, res) => {
  const result = await favouriteService.addFavourite(
    req.user._id,
    req.params.pgId
  );

  return ApiResponse.ok(res, {
    statusCode: 201,
    message: 'PG added to favourites',
    data: result,
  });
};

/**
 * DELETE /api/favourites/:pgId
 * Removes a PG listing from the authenticated user's favourites.
 */
const removeFavourite = async (req, res) => {
  const result = await favouriteService.removeFavourite(
    req.user._id,
    req.params.pgId
  );

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'PG removed from favourites',
    data: result,
  });
};

/**
 * GET /api/favourites
 * Returns the authenticated user's favourite PG listings.
 */
const getMyFavourites = async (req, res) => {
  const result = await favouriteService.getUserFavourites(req.user._id);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Favourite PG listings fetched successfully',
    data: result,
  });
};

/**
 * GET /api/favourites/count/:pgId
 * Returns only the aggregate favourite count for a PG listing.
 */
const getFavouriteCount = async (req, res) => {
  const result = await favouriteService.getFavouriteCount(req.params.pgId);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Favourite count fetched successfully',
    data: result,
  });
};

module.exports = {
  addFavourite,
  removeFavourite,
  getMyFavourites,
  getFavouriteCount,
};

