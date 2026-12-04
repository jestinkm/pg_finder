const PG = require('../models/PG');
const Favourite = require('../models/Favourite');
const ApiError = require('../utils/ApiError');
const notificationService = require('./notificationService');

const OWNER_PUBLIC_FIELDS = 'name phone email';

const escapeRegex = (value) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

const pickPgPayload = (payload) => {
  const data = {};

  if (payload.pgName !== undefined) data.pgName = payload.pgName;
  if (payload.contact !== undefined) data.contact = payload.contact;
  if (payload.email !== undefined) data.email = payload.email;
  if (payload.address !== undefined) data.address = payload.address;
  if (payload.genderType !== undefined) data.genderType = payload.genderType;
  if (payload.roomType !== undefined) data.roomType = payload.roomType;
  if (payload.food !== undefined) data.food = payload.food;
  if (payload.isActive !== undefined) data.isActive = Boolean(payload.isActive);

  if (Array.isArray(payload.sharing)) {
    data.sharing = payload.sharing.map((n) => Number(n));
  }
  if (Array.isArray(payload.features)) {
    data.features = payload.features.map((f) => String(f).trim()).filter(Boolean);
  }
  if (Array.isArray(payload.photos)) {
    data.photos = payload.photos.map((p) => String(p).trim()).filter(Boolean);
  }

  if (payload.location && typeof payload.location === 'object') {
    const loc = {};
    if (payload.location.latitude !== undefined) {
      loc.latitude = Number(payload.location.latitude);
    }
    if (payload.location.longitude !== undefined) {
      loc.longitude = Number(payload.location.longitude);
    }
    if (Object.keys(loc).length > 0) {
      data.location = loc;
    }
  }

  if (payload.rent && typeof payload.rent === 'object') {
    const rent = {};
    if (payload.rent.minimum !== undefined) {
      rent.minimum = Number(payload.rent.minimum);
    }
    if (payload.rent.maximum !== undefined) {
      rent.maximum = Number(payload.rent.maximum);
    }
    if (Object.keys(rent).length > 0) {
      data.rent = rent;
    }
  }

  return data;
};

/**
 * Creates a new PG listing owned by the authenticated owner.
 */
const createPg = async (ownerId, payload) => {
  const pgData = {
    ...pickPgPayload(payload),
    owner: ownerId,
  };

  const created = await PG.create(pgData);
  await created.populate('owner', OWNER_PUBLIC_FIELDS);

  // Send New PG notification ONLY on creation (never on update/edit)
  if (created.isActive !== false) {
    try {
      await notificationService.notifyUsersOfNewPg(created);
    } catch (error) {
      console.error('[Notifications] Failed to notify users of new PG:', error.message);
    }
  }

  return created;
};

/**
 * Lists PG listings with optional search, filters, sorting, and pagination.
 */
const listPgs = async (queryParams) => {
  const {
    search,
    location,
    minRent,
    maxRent,
    genderType,
    roomType,
    food,
    sharing,
    sort = 'newest',
    page = 1,
    limit = 20,
  } = queryParams;

  const filter = { isActive: { $ne: false } };
  const andConditions = [];

  if (search && String(search).trim()) {
    const regex = new RegExp(escapeRegex(String(search).trim()), 'i');
    andConditions.push({
      $or: [{ pgName: regex }, { address: regex }, { features: regex }],
    });
  }

  if (location && String(location).trim()) {
    const locRegex = new RegExp(escapeRegex(String(location).trim()), 'i');
    andConditions.push({
      $or: [{ address: locRegex }, { pgName: locRegex }],
    });
  }

  if (andConditions.length > 0) {
    filter.$and = andConditions;
  }

  if (minRent !== undefined && minRent !== '') {
    filter['rent.maximum'] = { $gte: Number(minRent) };
  }
  if (maxRent !== undefined && maxRent !== '') {
    filter['rent.minimum'] = { $lte: Number(maxRent) };
  }
  if (genderType) filter.genderType = genderType;
  if (roomType) filter.roomType = roomType;
  if (food) filter.food = food;
  if (sharing !== undefined && sharing !== '') {
    filter.sharing = Number(sharing);
  }

  const sortMap = {
    newest: { createdAt: -1 },
    rent_asc: { 'rent.minimum': 1, createdAt: -1 },
    rent_desc: { 'rent.maximum': -1, createdAt: -1 },
  };

  const pageNumber = Math.max(1, Number.parseInt(page, 10) || 1);
  const pageSize = Math.min(100, Math.max(1, Number.parseInt(limit, 10) || 20));
  const skip = (pageNumber - 1) * pageSize;

  const [pgs, total] = await Promise.all([
    PG.find(filter)
      .populate('owner', OWNER_PUBLIC_FIELDS)
      .sort(sortMap[sort] || sortMap.newest)
      .skip(skip)
      .limit(pageSize),
    PG.countDocuments(filter),
  ]);

  return {
    pgs,
    pagination: {
      total,
      page: pageNumber,
      limit: pageSize,
      totalPages: Math.ceil(total / pageSize),
    },
  };
};

let geoIndexReadyPromise = null;

const ensureGeoIndexAndSyncLegacy = async () => {
  if (!geoIndexReadyPromise) {
    geoIndexReadyPromise = (async () => {
      await PG.createIndexes();

      // Backfill GeoJSON Point on any existing PG docs that only have location.latitude/longitude
      const legacyDocs = await PG.find({
        geoLocation: { $exists: false },
        'location.latitude': { $type: 'number' },
        'location.longitude': { $type: 'number' },
      }).select('_id location');

      if (legacyDocs.length > 0) {
        const bulkOps = legacyDocs.map((doc) => ({
          updateOne: {
            filter: { _id: doc._id },
            update: {
              $set: {
                geoLocation: {
                  type: 'Point',
                  coordinates: [doc.location.longitude, doc.location.latitude],
                },
              },
            },
          },
        }));
        await PG.bulkWrite(bulkOps);
      }
    })().catch((err) => {
      geoIndexReadyPromise = null;
      throw err;
    });
  }

  return geoIndexReadyPromise;
};

/**
 * Finds active PG listings near the specified coordinates using MongoDB
 * `$geoNear` on the `2dsphere` index, with optional filtering and sorting.
 */
const findNearbyPgs = async ({
  latitude,
  longitude,
  radiusKm = 10,
  search,
  minRent,
  maxRent,
  genderType,
  roomType,
  food,
  sharing,
  sort = 'distance',
}) => {
  const lat = Number(latitude);
  const lng = Number(longitude);
  const radius = Number(radiusKm);

  if (
    latitude === undefined ||
    longitude === undefined ||
    latitude === '' ||
    longitude === '' ||
    Number.isNaN(lat) ||
    Number.isNaN(lng) ||
    lat < -90 ||
    lat > 90 ||
    lng < -180 ||
    lng > 180
  ) {
    throw new ApiError(
      400,
      'Valid latitude (-90 to 90) and longitude (-180 to 180) are required'
    );
  }

  if (Number.isNaN(radius) || radius <= 0 || radius > 100) {
    throw new ApiError(400, 'Radius must be greater than 0 and at most 100 km');
  }

  await ensureGeoIndexAndSyncLegacy();

  const geoQuery = { isActive: { $ne: false } };
  if (search && String(search).trim()) {
    const regex = new RegExp(escapeRegex(String(search).trim()), 'i');
    geoQuery.$or = [{ pgName: regex }, { address: regex }, { features: regex }];
  }
  if (minRent !== undefined && minRent !== '') {
    geoQuery['rent.maximum'] = { $gte: Number(minRent) };
  }
  if (maxRent !== undefined && maxRent !== '') {
    geoQuery['rent.minimum'] = { $lte: Number(maxRent) };
  }
  if (genderType) geoQuery.genderType = genderType;
  if (roomType) geoQuery.roomType = roomType;
  if (food) geoQuery.food = food;
  if (sharing !== undefined && sharing !== '') {
    geoQuery.sharing = Number(sharing);
  }

  const pipeline = [
    {
      $geoNear: {
        near: {
          type: 'Point',
          coordinates: [lng, lat],
        },
        distanceField: 'distanceMeters',
        maxDistance: radius * 1000,
        spherical: true,
        query: geoQuery,
      },
    },
  ];

  if (sort === 'rent_asc') {
    pipeline.push({ $sort: { 'rent.minimum': 1, distanceMeters: 1 } });
  } else if (sort === 'rent_desc') {
    pipeline.push({ $sort: { 'rent.maximum': -1, distanceMeters: 1 } });
  }

  pipeline.push(
    {
      $lookup: {
        from: 'users',
        localField: 'owner',
        foreignField: '_id',
        pipeline: [{ $project: { name: 1, phone: 1, email: 1 } }],
        as: 'ownerInfo',
      },
    },
    {
      $addFields: {
        owner: { $ifNull: [{ $arrayElemAt: ['$ownerInfo', 0] }, '$owner'] },
        distanceKm: {
          $round: [{ $divide: ['$distanceMeters', 1000] }, 2],
        },
      },
    },
    {
      $project: {
        ownerInfo: 0,
        distanceMeters: 0,
        __v: 0,
      },
    }
  );

  const results = await PG.aggregate(pipeline);

  return {
    pgs: results,
    center: {
      latitude: lat,
      longitude: lng,
      radiusKm: radius,
    },
  };
};

/**
 * Fetches all PG listings created by the authenticated owner along with
 * dashboard summary counts.
 */
const getMyListings = async (ownerId) => {
  const pgs = await PG.find({ owner: ownerId })
    .populate('owner', OWNER_PUBLIC_FIELDS)
    .sort({ createdAt: -1 });

  const pgIds = pgs.map((pg) => pg._id);
  const counts = pgIds.length > 0
    ? await Favourite.aggregate([
        { $match: { pg: { $in: pgIds } } },
        { $group: { _id: '$pg', count: { $sum: 1 } } },
      ])
    : [];

  const countMap = new Map(counts.map((c) => [c._id.toString(), c.count]));
  const enrichedPgs = pgs.map((pg) => {
    const obj = pg.toObject();
    obj.favouritesCount = countMap.get(pg._id.toString()) ?? 0;
    return obj;
  });

  const totalListings = enrichedPgs.length;
  const activeListings = enrichedPgs.filter((pg) => pg.isActive !== false).length;
  const inactiveListings = totalListings - activeListings;
  const totalFavourites = enrichedPgs.reduce(
    (sum, pg) => sum + (pg.favouritesCount || 0),
    0
  );

  return {
    pgs: enrichedPgs,
    stats: {
      totalListings,
      activeListings,
      inactiveListings,
      totalFavourites,
    },
  };
};

/**
 * Fetches a single PG listing by ID.
 */
const getPgById = async (pgId) => {
  const pg = await PG.findById(pgId).populate('owner', OWNER_PUBLIC_FIELDS);
  if (!pg) {
    throw new ApiError(404, 'PG listing not found');
  }
  return pg;
};

/**
 * Updates an existing PG listing after verifying ownership.
 */
const updatePg = async (pgId, ownerId, payload) => {
  const pg = await PG.findById(pgId);
  if (!pg) {
    throw new ApiError(404, 'PG listing not found');
  }

  if (pg.owner.toString() !== ownerId.toString()) {
    throw new ApiError(403, 'You do not have permission to update this PG listing');
  }

  const updates = pickPgPayload(payload);

  if (updates.rent) {
    const nextMin =
      updates.rent.minimum !== undefined ? updates.rent.minimum : pg.rent.minimum;
    const nextMax =
      updates.rent.maximum !== undefined ? updates.rent.maximum : pg.rent.maximum;
    if (nextMax < nextMin) {
      throw new ApiError(
        400,
        'Maximum rent must be greater than or equal to minimum rent'
      );
    }
    pg.rent = { minimum: nextMin, maximum: nextMax };
    delete updates.rent;
  }

  if (updates.location) {
    pg.location = {
      latitude:
        updates.location.latitude !== undefined
          ? updates.location.latitude
          : pg.location?.latitude,
      longitude:
        updates.location.longitude !== undefined
          ? updates.location.longitude
          : pg.location?.longitude,
    };
    delete updates.location;
  }

  Object.assign(pg, updates);
  await pg.save();
  await pg.populate('owner', OWNER_PUBLIC_FIELDS);

  return pg;
};

/**
 * Deletes an existing PG listing after verifying ownership.
 */
const deletePg = async (pgId, ownerId) => {
  const pg = await PG.findById(pgId);
  if (!pg) {
    throw new ApiError(404, 'PG listing not found');
  }

  if (pg.owner.toString() !== ownerId.toString()) {
    throw new ApiError(403, 'You do not have permission to delete this PG listing');
  }

  await pg.deleteOne();
  await Favourite.deleteMany({ pg: pgId });
  return { id: pgId };
};

module.exports = {
  createPg,
  listPgs,
  findNearbyPgs,
  getMyListings,
  getPgById,
  updatePg,
  deletePg,
  ensureGeoIndexAndSyncLegacy,
  escapeRegex,
};

