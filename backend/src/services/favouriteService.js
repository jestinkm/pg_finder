const Favourite = require('../models/Favourite');
const PG = require('../models/PG');
const ApiError = require('../utils/ApiError');

const OWNER_PUBLIC_FIELDS = 'name phone email';

const syncPgFavouritesCount = async (pgId) => {
  const count = await Favourite.countDocuments({ pg: pgId });
  await PG.findByIdAndUpdate(pgId, { favouritesCount: count });
  return count;
};

/**
 * Adds a PG listing to the authenticated user's favourites.
 */
const addFavourite = async (userId, pgId) => {
  const pg = await PG.findById(pgId).select('_id isActive');
  if (!pg || pg.isActive === false) {
    throw new ApiError(404, 'PG listing not found');
  }

  const alreadyFavourited = await Favourite.exists({ user: userId, pg: pgId });
  if (alreadyFavourited) {
    throw new ApiError(409, 'PG listing is already in your favourites');
  }

  let favourite;
  try {
    favourite = await Favourite.create({ user: userId, pg: pgId });
  } catch (error) {
    if (error && error.code === 11000) {
      throw new ApiError(409, 'PG listing is already in your favourites');
    }
    throw error;
  }
  const favouritesCount = await syncPgFavouritesCount(pgId);

  return {
    favourite: {
      _id: favourite._id,
      pg: favourite.pg,
      createdAt: favourite.createdAt,
    },
    pgId,
    favouritesCount,
  };
};

/**
 * Removes a PG listing from the authenticated user's favourites.
 */
const removeFavourite = async (userId, pgId) => {
  const deleted = await Favourite.findOneAndDelete({ user: userId, pg: pgId });
  if (!deleted) {
    throw new ApiError(404, 'Favourite listing not found');
  }

  const favouritesCount = await syncPgFavouritesCount(pgId);
  return {
    pgId,
    favouritesCount,
  };
};

/**
 * Returns all active PG listings favourited by the authenticated user.
 */
const getUserFavourites = async (userId) => {
  const records = await Favourite.find({ user: userId })
    .sort({ createdAt: -1 })
    .populate({
      path: 'pg',
      match: { isActive: { $ne: false } },
      populate: { path: 'owner', select: OWNER_PUBLIC_FIELDS },
    });

  const pgs = records
    .map((record) => record.pg)
    .filter((pg) => pg !== null);

  return {
    pgs,
    total: pgs.length,
  };
};

/**
 * Returns only the aggregate favourite count for a PG (never user details).
 */
const getFavouriteCount = async (pgId) => {
  const exists = await PG.exists({ _id: pgId });
  if (!exists) {
    throw new ApiError(404, 'PG listing not found');
  }

  const count = await Favourite.countDocuments({ pg: pgId });
  return {
    pgId,
    count,
  };
};

module.exports = {
  addFavourite,
  removeFavourite,
  getUserFavourites,
  getFavouriteCount,
};

