const { v2: cloudinary } = require('cloudinary');
const { env } = require('./env');
const ApiError = require('../utils/ApiError');

let isConfigured = false;

const isCloudinaryConfigured = () =>
  Boolean(
    env.cloudinaryCloudName &&
      env.cloudinaryApiKey &&
      env.cloudinaryApiSecret
  );

/**
 * Configures and returns the initialized Cloudinary v2 SDK instance.
 */
const getCloudinaryClient = () => {
  if (!isCloudinaryConfigured()) {
    throw new ApiError(
      500,
      'Cloudinary image storage is not configured on the server'
    );
  }

  if (!isConfigured) {
    cloudinary.config({
      cloud_name: env.cloudinaryCloudName,
      api_key: env.cloudinaryApiKey,
      api_secret: env.cloudinaryApiSecret,
      secure: true,
    });
    isConfigured = true;
  }

  return cloudinary;
};

module.exports = {
  getCloudinaryClient,
  isCloudinaryConfigured,
};
