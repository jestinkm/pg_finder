const jwt = require('jsonwebtoken');
const { env } = require('../config/env');
const User = require('../models/User');
const ApiError = require('../utils/ApiError');

/**
 * Verifies the Bearer JWT, loads the authenticated user (without password),
 * and attaches it to `req.user`.
 */
const authenticate = async (req, _res, next) => {
  try {
    const authHeader = req.headers.authorization;

    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return next(new ApiError(401, 'Authentication token is required'));
    }

    const token = authHeader.slice(7).trim();
    if (!token) {
      return next(new ApiError(401, 'Authentication token is required'));
    }

    const decoded = jwt.verify(token, env.jwtSecret);
    const userId = decoded.sub || decoded.id;

    if (!userId) {
      return next(new ApiError(401, 'Invalid authentication token payload'));
    }

    const user = await User.findById(userId);
    if (!user) {
      return next(new ApiError(401, 'User associated with this token no longer exists'));
    }

    req.user = user;
    req.auth = decoded;
    return next();
  } catch (error) {
    if (error.name === 'TokenExpiredError') {
      return next(new ApiError(401, 'Authentication token has expired'));
    }
    if (error.name === 'JsonWebTokenError' || error.name === 'NotBeforeError') {
      return next(new ApiError(401, 'Invalid authentication token'));
    }
    return next(error);
  }
};

module.exports = authenticate;

