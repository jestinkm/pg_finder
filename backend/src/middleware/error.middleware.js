const { env } = require('../config/env');
const ApiError = require('../utils/ApiError');

/**
 * Handles requests to undefined routes.
 */
const notFoundHandler = (req, _res, next) => {
  next(new ApiError(404, `Route not found: ${req.method} ${req.originalUrl}`));
};

const normalizeError = (err) => {
  if (err instanceof ApiError) {
    return err;
  }

  // MongoDB duplicate key error (e.g., unique email)
  if (err && err.code === 11000) {
    const duplicateFields = Object.keys(err.keyPattern || err.keyValue || {});
    const fieldLabel = duplicateFields.length > 0 ? duplicateFields.join(', ') : 'field';
    return new ApiError(409, `Duplicate value for ${fieldLabel}`);
  }

  // Mongoose schema validation error
  if (err && err.name === 'ValidationError') {
    const details = Object.values(err.errors || {}).map((item) => ({
      field: item.path,
      message: item.message,
    }));
    return new ApiError(400, 'Validation failed', details);
  }

  // Mongoose invalid ObjectId / cast error
  if (err && err.name === 'CastError') {
    return new ApiError(400, `Invalid value for ${err.path}`);
  }

  // JWT errors
  if (err && err.name === 'TokenExpiredError') {
    return new ApiError(401, 'Authentication token has expired');
  }

  if (err && err.name === 'JsonWebTokenError') {
    return new ApiError(401, 'Invalid authentication token');
  }

  return err;
};

/**
 * Centralized Express error-handling middleware.
 */
const errorHandler = (err, _req, res, _next) => {
  const normalized = normalizeError(err);
  const statusCode = normalized.statusCode || 500;
  const message = normalized.message || 'Internal server error';

  const payload = {
    success: false,
    statusCode,
    message,
    errors: Array.isArray(normalized.errors) ? normalized.errors : [],
    timestamp: new Date().toISOString(),
  };

  if (!env.isProduction && err.stack) {
    payload.stack = err.stack;
  }

  if (statusCode >= 500) {
    console.error('[Error]', err);
  }

  res.status(statusCode).json(payload);
};

module.exports = {
  notFoundHandler,
  errorHandler,
};
