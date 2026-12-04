const ApiResponse = require('../utils/ApiResponse');
const ApiError = require('../utils/ApiError');
const pgService = require('../services/pgService');

/**
 * POST /api/pgs
 * Creates a new PG listing (PG Owner only).
 */
const createPg = async (req, res) => {
  const pg = await pgService.createPg(req.user._id, req.body);

  return ApiResponse.ok(res, {
    statusCode: 201,
    message: 'PG listing created successfully',
    data: { pg },
  });
};

/**
 * GET /api/pgs
 * Returns PG listings matching optional search & filter criteria.
 */
const listPgs = async (req, res) => {
  const result = await pgService.listPgs(req.query);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'PG listings fetched successfully',
    data: result,
  });
};

/**
 * GET /api/pgs/nearby
 * Returns PG listings near the requested latitude/longitude coordinates.
 */
const getNearbyPgs = async (req, res) => {
  const latitude = req.query.latitude ?? req.query.lat;
  const longitude = req.query.longitude ?? req.query.lng;
  const radiusKm = req.query.radius ?? req.query.radiusKm ?? 10;

  const result = await pgService.findNearbyPgs({
    latitude,
    longitude,
    radiusKm,
    search: req.query.search,
    minRent: req.query.minRent,
    maxRent: req.query.maxRent,
    genderType: req.query.genderType,
    roomType: req.query.roomType,
    food: req.query.food,
    sharing: req.query.sharing,
    sort: req.query.sort,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Nearby PG listings fetched successfully',
    data: result,
  });
};

/**
 * GET /api/pgs/my-listings
 * Returns all PG listings belonging to the authenticated PG Owner and stats.
 */
const getMyListings = async (req, res) => {
  const result = await pgService.getMyListings(req.user._id);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Owner PG listings fetched successfully',
    data: result,
  });
};

/**
 * POST /api/pgs/upload-images
 * Uploads PG property images directly to Cloudinary and returns secure URLs
 * plus public_id metadata while preserving existing `paths`/`urls` keys.
 */
const uploadPgImages = async (req, res) => {
  const files = Array.isArray(req.files) ? req.files : [];
  if (files.length === 0) {
    throw new ApiError(400, 'Please select at least one image to upload');
  }

  const result = await pgService.uploadPgImages(req.user._id, files);

  return ApiResponse.ok(res, {
    statusCode: 201,
    message: 'Images uploaded successfully',
    data: result,
  });
};

/**
 * DELETE /api/pgs/images
 * Deletes an uploaded PG image owned by the authenticated PG Owner from Cloudinary.
 */
const deleteUploadedImage = async (req, res) => {
  const result = await pgService.deleteUploadedImage(req.user._id, {
    publicId: req.body.publicId || req.body.public_id,
    url: req.body.url,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Image deleted successfully',
    data: result,
  });
};

/**
 * DELETE /api/pgs/:id/images
 * Removes a single image from a PG listing and deletes it from Cloudinary.
 */
const deletePgImage = async (req, res) => {
  const pg = await pgService.deletePgImage(req.params.id, req.user._id, {
    publicId: req.body.publicId || req.body.public_id,
    url: req.body.url,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'PG image removed successfully',
    data: { pg },
  });
};

/**
 * GET /api/pgs/:id
 * Returns full details for a single PG listing.
 */
const getPgById = async (req, res) => {
  const pg = await pgService.getPgById(req.params.id);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'PG listing details fetched successfully',
    data: { pg },
  });
};

/**
 * PUT /api/pgs/:id
 * Updates an existing PG listing owned by the authenticated PG Owner.
 */
const updatePg = async (req, res) => {
  const pg = await pgService.updatePg(req.params.id, req.user._id, req.body);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'PG listing updated successfully',
    data: { pg },
  });
};

/**
 * DELETE /api/pgs/:id
 * Deletes an existing PG listing owned by the authenticated PG Owner.
 */
const deletePg = async (req, res) => {
  const result = await pgService.deletePg(req.params.id, req.user._id);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'PG listing deleted successfully',
    data: result,
  });
};

module.exports = {
  createPg,
  listPgs,
  getNearbyPgs,
  getMyListings,
  uploadPgImages,
  deleteUploadedImage,
  deletePgImage,
  getPgById,
  updatePg,
  deletePg,
};

