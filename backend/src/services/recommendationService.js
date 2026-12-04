const PG = require('../models/PG');
const User = require('../models/User');
const ApiError = require('../utils/ApiError');
const pgService = require('./pgService');

const OWNER_PUBLIC_FIELDS = 'name phone email';
const DEFAULT_MAX_DISTANCE_KM = 15;
const DEFAULT_LIMIT = 10;

const toRadians = (deg) => (deg * Math.PI) / 180;

/**
 * Calculates great-circle distance in kilometers rounded to 2 decimal places.
 */
const haversineDistanceKm = (lat1, lon1, lat2, lon2) => {
  const earthRadiusKm = 6371;
  const dLat = toRadians(lat2 - lat1);
  const dLon = toRadians(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRadians(lat1)) *
      Math.cos(toRadians(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Math.round(earthRadiusKm * c * 100) / 100;
};

const extractPgCoordinates = (pg) => {
  if (
    pg.location &&
    typeof pg.location.latitude === 'number' &&
    typeof pg.location.longitude === 'number'
  ) {
    return {
      latitude: pg.location.latitude,
      longitude: pg.location.longitude,
    };
  }
  if (
    pg.geoLocation &&
    Array.isArray(pg.geoLocation.coordinates) &&
    pg.geoLocation.coordinates.length === 2 &&
    typeof pg.geoLocation.coordinates[0] === 'number' &&
    typeof pg.geoLocation.coordinates[1] === 'number'
  ) {
    return {
      latitude: pg.geoLocation.coordinates[1],
      longitude: pg.geoLocation.coordinates[0],
    };
  }
  return null;
};

const formatPreferences = (rawPrefs = {}) => ({
  preferredLocation: rawPrefs.preferredLocation || null,
  latitude: typeof rawPrefs.latitude === 'number' ? rawPrefs.latitude : null,
  longitude: typeof rawPrefs.longitude === 'number' ? rawPrefs.longitude : null,
  minRent: typeof rawPrefs.minRent === 'number' ? rawPrefs.minRent : null,
  maxRent: typeof rawPrefs.maxRent === 'number' ? rawPrefs.maxRent : null,
  genderPreference: rawPrefs.genderPreference || null,
  roomType: rawPrefs.roomType || null,
  foodPreference: rawPrefs.foodPreference || null,
  sharingPreference:
    typeof rawPrefs.sharingPreference === 'number'
      ? rawPrefs.sharingPreference
      : null,
  maxDistanceKm:
    typeof rawPrefs.maxDistanceKm === 'number'
      ? rawPrefs.maxDistanceKm
      : DEFAULT_MAX_DISTANCE_KM,
});

const normalizePreferenceInput = (payload = {}) => {
  if (payload.reset === true) {
    return { maxDistanceKm: DEFAULT_MAX_DISTANCE_KM };
  }

  const normalized = {};

  if (
    typeof payload.preferredLocation === 'string' &&
    payload.preferredLocation.trim()
  ) {
    normalized.preferredLocation = payload.preferredLocation.trim();
  }

  const latProvided =
    payload.latitude !== undefined &&
    payload.latitude !== null &&
    payload.latitude !== '';
  const lngProvided =
    payload.longitude !== undefined &&
    payload.longitude !== null &&
    payload.longitude !== '';

  if (latProvided && lngProvided) {
    normalized.latitude = Number(payload.latitude);
    normalized.longitude = Number(payload.longitude);
  }

  if (
    payload.minRent !== undefined &&
    payload.minRent !== null &&
    payload.minRent !== ''
  ) {
    normalized.minRent = Number(payload.minRent);
  }

  if (
    payload.maxRent !== undefined &&
    payload.maxRent !== null &&
    payload.maxRent !== ''
  ) {
    normalized.maxRent = Number(payload.maxRent);
  }

  if (payload.genderPreference) {
    normalized.genderPreference = String(payload.genderPreference).trim();
  }

  if (payload.roomType) {
    normalized.roomType = String(payload.roomType).trim();
  }

  if (payload.foodPreference) {
    normalized.foodPreference = String(payload.foodPreference).trim();
  }

  if (
    payload.sharingPreference !== undefined &&
    payload.sharingPreference !== null &&
    payload.sharingPreference !== ''
  ) {
    normalized.sharingPreference = Number(payload.sharingPreference);
  }

  normalized.maxDistanceKm =
    payload.maxDistanceKm !== undefined &&
    payload.maxDistanceKm !== null &&
    payload.maxDistanceKm !== ''
      ? Number(payload.maxDistanceKm)
      : DEFAULT_MAX_DISTANCE_KM;

  return normalized;
};

const deriveGenderTarget = (genderPreference, userGender) => {
  if (genderPreference) {
    return { target: genderPreference, isExplicit: true };
  }
  if (userGender === 'male') {
    return { target: 'boys', isExplicit: false };
  }
  if (userGender === 'female') {
    return { target: 'girls', isExplicit: false };
  }
  return { target: null, isExplicit: false };
};

const computeBudgetScore = (pgRent, minRent, maxRent) => {
  const pgMin = Number(pgRent?.minimum ?? 0);
  const pgMax = Number(pgRent?.maximum ?? pgMin);
  const effectiveMin = minRent ?? 0;
  const effectiveMax = maxRent ?? Number.MAX_SAFE_INTEGER;

  if (pgMin >= effectiveMin && pgMax <= effectiveMax) {
    return { score: 1, matched: true };
  }

  if (pgMax < effectiveMin || pgMin > effectiveMax) {
    return { score: 0, matched: false };
  }

  if (maxRent != null && minRent != null) {
    const userSpan = Math.max(1, maxRent - minRent);
    const overlapStart = Math.max(pgMin, minRent);
    const overlapEnd = Math.min(pgMax, maxRent);
    const overlapRatio = Math.max(0, overlapEnd - overlapStart) / userSpan;
    return {
      score: Math.min(1, 0.65 + overlapRatio * 0.35),
      matched: true,
    };
  }

  return { score: 0.85, matched: true };
};

const buildLocationSearchRegex = (preferredLocation) => {
  const trimmed = preferredLocation.trim();
  const primaryArea = trimmed.split(',')[0]?.trim();
  const tokens = [trimmed, primaryArea]
    .filter((token) => token && token.length >= 2)
    .map((token) => pgService.escapeRegex(token));
  if (tokens.length === 0) return null;
  return new RegExp(tokens.join('|'), 'i');
};

const matchLabelForScore = (score) => {
  if (score >= 85) return 'Top Match';
  if (score >= 70) return 'Great Match';
  if (score >= 50) return 'Good Match';
  return 'Recommended';
};

const scorePgCandidate = ({
  pg,
  prefs,
  genderTarget,
  refCoords,
  hasSavedCoords,
}) => {
  let totalWeight = 5; // Active listing availability baseline
  let weightedSum = 5;
  const reasons = [];

  // 1. Budget compatibility (weight 25)
  if (prefs.minRent != null || prefs.maxRent != null) {
    totalWeight += 25;
    const budgetEval = computeBudgetScore(pg.rent, prefs.minRent, prefs.maxRent);
    weightedSum += 25 * budgetEval.score;
    if (budgetEval.matched) {
      reasons.push('Matches your budget');
    }
  }

  // 2. Distance / preferred location compatibility (weight 25 for coords, 20 for text)
  let distanceKm = null;
  const pgCoords = extractPgCoordinates(pg);
  if (refCoords && pgCoords) {
    distanceKm = haversineDistanceKm(
      refCoords.latitude,
      refCoords.longitude,
      pgCoords.latitude,
      pgCoords.longitude
    );
    const radiusCap = prefs.maxDistanceKm || DEFAULT_MAX_DISTANCE_KM;
    totalWeight += 25;

    if (distanceKm <= radiusCap) {
      const distanceScore = Math.max(0.35, 1 - 0.65 * (distanceKm / radiusCap));
      weightedSum += 25 * distanceScore;
      if (hasSavedCoords) {
        reasons.push('Near your preferred location');
      } else if (distanceKm <= Math.min(radiusCap, 6)) {
        reasons.push('Near your selected area');
      }
    } else if (!hasSavedCoords) {
      // Soft decay when user only supplied a fallback browsing area
      const softScore = Math.max(0.1, 0.35 - (distanceKm - radiusCap) * 0.01);
      weightedSum += 25 * softScore;
    }
  } else if (prefs.preferredLocation) {
    totalWeight += 20;
    const locRegex = buildLocationSearchRegex(prefs.preferredLocation);
    const matchesText =
      locRegex &&
      (locRegex.test(pg.address || '') || locRegex.test(pg.pgName || ''));
    if (matchesText) {
      weightedSum += 20;
      reasons.push('Near your preferred location');
    }
  }

  // 3. Gender compatibility (weight 15)
  if (genderTarget.target) {
    totalWeight += 15;
    if (pg.genderType === genderTarget.target) {
      weightedSum += 15;
      const label =
        pg.genderType === 'boys'
          ? 'Boys'
          : pg.genderType === 'girls'
          ? 'Girls'
          : 'Unisex';
      reasons.push(
        genderTarget.isExplicit
          ? `Matches your ${label} preference`
          : `Suitable for ${label} accommodation`
      );
    } else if (
      pg.genderType === 'unisex' &&
      (genderTarget.target === 'boys' || genderTarget.target === 'girls')
    ) {
      weightedSum += 12;
      reasons.push('Unisex accommodation option');
    }
  }

  // 4. Room type / AC preference (weight 10)
  if (prefs.roomType) {
    totalWeight += 10;
    if (pg.roomType === prefs.roomType) {
      weightedSum += 10;
      reasons.push(`Matches your ${pg.roomType} room preference`);
    }
  }

  // 5. Food availability preference (weight 10)
  if (prefs.foodPreference) {
    totalWeight += 10;
    if (pg.food === prefs.foodPreference) {
      weightedSum += 10;
      reasons.push('Matches your food preference');
    }
  }

  // 6. Sharing preference (weight 10)
  if (prefs.sharingPreference != null) {
    totalWeight += 10;
    if (
      Array.isArray(pg.sharing) &&
      pg.sharing.includes(prefs.sharingPreference)
    ) {
      weightedSum += 10;
      reasons.push('Matches your sharing preference');
    }
  }

  if (reasons.length === 0) {
    reasons.push('Active PG listing available');
  }

  const relevanceScore = Math.max(
    0,
    Math.min(100, Math.round((weightedSum / totalWeight) * 100))
  );

  return {
    pg: {
      ...pg,
      ...(distanceKm !== null ? { distanceKm } : {}),
    },
    relevanceScore,
    matchLabel: matchLabelForScore(relevanceScore),
    reasons,
    distanceKm,
  };
};

/**
 * Retrieves saved recommendation preferences for the authenticated user.
 */
const getPreferences = async (userId) => {
  const user = await User.findById(userId)
    .select('gender recommendationPreferences')
    .lean();

  if (!user) {
    throw new ApiError(404, 'User not found');
  }

  return formatPreferences(user.recommendationPreferences);
};

/**
 * Updates and persists recommendation preferences on the authenticated user's profile.
 */
const updatePreferences = async (userId, payload) => {
  const normalized = normalizePreferenceInput(payload);

  const user = await User.findByIdAndUpdate(
    userId,
    { $set: { recommendationPreferences: normalized } },
    { new: true, runValidators: true }
  )
    .select('recommendationPreferences')
    .lean();

  if (!user) {
    throw new ApiError(404, 'User not found');
  }

  return formatPreferences(user.recommendationPreferences);
};

/**
 * Generates scored, deduplicated smart PG recommendations for the authenticated user.
 */
const getRecommendationsForUser = async (
  userId,
  { latitude, longitude, limit = DEFAULT_LIMIT } = {}
) => {
  const user = await User.findById(userId)
    .select('gender recommendationPreferences')
    .lean();

  if (!user) {
    throw new ApiError(404, 'User not found');
  }

  const prefs = formatPreferences(user.recommendationPreferences);
  const genderTarget = deriveGenderTarget(prefs.genderPreference, user.gender);

  await pgService.ensureGeoIndexAndSyncLegacy();

  const mongoFilter = { isActive: { $ne: false } };

  if (genderTarget.target === 'boys') {
    mongoFilter.genderType = { $in: ['boys', 'unisex'] };
  } else if (genderTarget.target === 'girls') {
    mongoFilter.genderType = { $in: ['girls', 'unisex'] };
  } else if (genderTarget.target === 'unisex') {
    mongoFilter.genderType = 'unisex';
  }

  if (prefs.roomType) {
    mongoFilter.roomType = prefs.roomType;
  }
  if (prefs.foodPreference) {
    mongoFilter.food = prefs.foodPreference;
  }
  if (prefs.sharingPreference != null) {
    mongoFilter.sharing = prefs.sharingPreference;
  }
  if (prefs.minRent != null) {
    mongoFilter['rent.maximum'] = { $gte: prefs.minRent };
  }
  if (prefs.maxRent != null) {
    mongoFilter['rent.minimum'] = { $lte: prefs.maxRent };
  }

  const hasSavedCoords = prefs.latitude !== null && prefs.longitude !== null;
  if (!hasSavedCoords && prefs.preferredLocation) {
    const locRegex = buildLocationSearchRegex(prefs.preferredLocation);
    if (locRegex) {
      mongoFilter.$or = [{ address: locRegex }, { pgName: locRegex }];
    }
  }

  const fallbackLat =
    latitude !== undefined && latitude !== '' ? Number(latitude) : null;
  const fallbackLng =
    longitude !== undefined && longitude !== '' ? Number(longitude) : null;

  const refCoords = hasSavedCoords
    ? { latitude: prefs.latitude, longitude: prefs.longitude }
    : fallbackLat !== null &&
      fallbackLng !== null &&
      !Number.isNaN(fallbackLat) &&
      !Number.isNaN(fallbackLng)
    ? { latitude: fallbackLat, longitude: fallbackLng }
    : null;

  const candidateDocs = await PG.find(mongoFilter)
    .populate('owner', OWNER_PUBLIC_FIELDS)
    .sort({ createdAt: -1 })
    .lean();

  const seenPgIds = new Set();
  const scored = [];

  for (const pg of candidateDocs) {
    const pgId = pg._id.toString();
    if (seenPgIds.has(pgId)) continue;
    seenPgIds.add(pgId);

    const entry = scorePgCandidate({
      pg,
      prefs,
      genderTarget,
      refCoords,
      hasSavedCoords,
    });

    // When the user explicitly configured coordinates + max distance, exclude
    // listings that have coordinates beyond their maxDistanceKm threshold.
    if (
      hasSavedCoords &&
      entry.distanceKm !== null &&
      entry.distanceKm > prefs.maxDistanceKm
    ) {
      continue;
    }

    scored.push(entry);
  }

  scored.sort((a, b) => {
    if (b.relevanceScore !== a.relevanceScore) {
      return b.relevanceScore - a.relevanceScore;
    }
    if (a.distanceKm !== null && b.distanceKm !== null) {
      if (a.distanceKm !== b.distanceKm) {
        return a.distanceKm - b.distanceKm;
      }
    } else if (a.distanceKm !== null) {
      return -1;
    } else if (b.distanceKm !== null) {
      return 1;
    }
    const rentA = Number(a.pg.rent?.minimum ?? 0);
    const rentB = Number(b.pg.rent?.minimum ?? 0);
    if (rentA !== rentB) {
      return rentA - rentB;
    }
    return new Date(b.pg.createdAt || 0) - new Date(a.pg.createdAt || 0);
  });

  const parsedLimit = Math.min(50, Math.max(1, Number(limit) || DEFAULT_LIMIT));
  const recommendations = scored.slice(0, parsedLimit).map(({ distanceKm: _d, ...item }) => item);

  return {
    recommendations,
    preferences: prefs,
    total: scored.length,
  };
};

module.exports = {
  getPreferences,
  updatePreferences,
  getRecommendationsForUser,
};
