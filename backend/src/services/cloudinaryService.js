const { Readable } = require('stream');
const { getCloudinaryClient, isCloudinaryConfigured } = require('../config/cloudinary');
const ApiError = require('../utils/ApiError');

const DEFAULT_PG_FOLDER = 'pgfinder/pgs';

/**
 * Extracts a Cloudinary `public_id` from a standard Cloudinary delivery URL
 * if present, or returns null for non-Cloudinary URLs.
 */
const extractPublicIdFromUrl = (rawUrl) => {
  if (!rawUrl || typeof rawUrl !== 'string') {
    return null;
  }

  try {
    const parsed = new URL(rawUrl.trim());
    if (!parsed.hostname.includes('res.cloudinary.com')) {
      return null;
    }

    const uploadMarker = '/upload/';
    const idx = parsed.pathname.indexOf(uploadMarker);
    if (idx === -1) {
      return null;
    }

    let rest = parsed.pathname.slice(idx + uploadMarker.length);
    const segments = rest.split('/').filter(Boolean);

    // Drop transformation segments if any before version `v<digits>`
    const versionIdx = segments.findIndex((seg) => /^v\d+$/.test(seg));
    const assetSegments =
      versionIdx !== -1 ? segments.slice(versionIdx + 1) : segments;

    if (assetSegments.length === 0) {
      return null;
    }

    const joined = assetSegments.join('/');
    // Remove final file extension (e.g. .jpg, .webp, .png)
    const dotIdx = joined.lastIndexOf('.');
    return dotIdx > 0 ? joined.slice(0, dotIdx) : joined;
  } catch {
    return null;
  }
};

/**
 * Streams an in-memory image buffer directly to Cloudinary.
 */
const uploadImageBuffer = (fileBuffer, options = {}) => {
  if (!Buffer.isBuffer(fileBuffer) || fileBuffer.length === 0) {
    return Promise.reject(new ApiError(400, 'Empty or invalid image buffer'));
  }

  const cloudinary = getCloudinaryClient();
  const folder = options.folder || DEFAULT_PG_FOLDER;

  return new Promise((resolve, reject) => {
    const uploadStream = cloudinary.uploader.upload_stream(
      {
        folder,
        resource_type: 'image',
        use_filename: false,
        unique_filename: true,
      },
      (error, result) => {
        if (error) {
          return reject(
            new ApiError(
              502,
              `Cloudinary upload failed: ${error.message || 'Unknown error'}`
            )
          );
        }

        if (!result || !result.secure_url || !result.public_id) {
          return reject(
            new ApiError(502, 'Cloudinary upload returned an incomplete response')
          );
        }

        return resolve({
          url: result.secure_url,
          secure_url: result.secure_url,
          public_id: result.public_id,
        });
      }
    );

    uploadStream.on('error', (streamError) => {
      reject(
        new ApiError(
          502,
          `Cloudinary upload stream error: ${streamError.message}`
        )
      );
    });

    Readable.from(fileBuffer).pipe(uploadStream);
  });
};

/**
 * Deletes a single image from Cloudinary by `public_id`.
 */
const deleteImage = async (publicId) => {
  if (!publicId || typeof publicId !== 'string' || !publicId.trim()) {
    return { skipped: true };
  }

  if (!isCloudinaryConfigured()) {
    return { skipped: true };
  }

  const cloudinary = getCloudinaryClient();
  const result = await cloudinary.uploader.destroy(publicId.trim(), {
    resource_type: 'image',
    invalidate: true,
  });

  return result;
};

/**
 * Deletes multiple Cloudinary assets by `public_id`, logging non-fatal errors
 * rather than leaving database state inconsistent.
 */
const deleteImages = async (publicIds = []) => {
  const uniqueIds = Array.from(
    new Set(
      publicIds
        .filter((id) => typeof id === 'string' && id.trim().length > 0)
        .map((id) => id.trim())
    )
  );

  if (uniqueIds.length === 0 || !isCloudinaryConfigured()) {
    return;
  }

  const outcomes = await Promise.allSettled(
    uniqueIds.map((publicId) => deleteImage(publicId))
  );

  for (let i = 0; i < outcomes.length; i++) {
    if (outcomes[i].status === 'rejected') {
      console.error(
        `[Cloudinary] Failed to delete asset "${uniqueIds[i]}":`,
        outcomes[i].reason?.message || outcomes[i].reason
      );
    }
  }
};

/**
 * Uploads multiple Multer memory-stored files to Cloudinary and automatically
 * rolls back already uploaded files if any file in the batch fails.
 */
const uploadMultipleBuffers = async (files = [], options = {}) => {
  if (!Array.isArray(files) || files.length === 0) {
    throw new ApiError(400, 'Please select at least one image to upload');
  }

  getCloudinaryClient();

  const uploaded = [];
  try {
    for (const file of files) {
      const asset = await uploadImageBuffer(file.buffer, options);
      uploaded.push(asset);
    }
    return uploaded;
  } catch (error) {
    if (uploaded.length > 0) {
      await deleteImages(uploaded.map((item) => item.public_id));
    }
    throw error;
  }
};

module.exports = {
  uploadImageBuffer,
  uploadMultipleBuffers,
  deleteImage,
  deleteImages,
  extractPublicIdFromUrl,
};
