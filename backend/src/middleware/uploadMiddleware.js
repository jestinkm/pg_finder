const path = require('path');
const multer = require('multer');
const ApiError = require('../utils/ApiError');

const ALLOWED_MIME_TYPES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
]);

const ALLOWED_EXTENSIONS = new Set(['.jpg', '.jpeg', '.png', '.webp']);

// Store incoming files in memory so images stream directly to Cloudinary without local disk writes.
const storage = multer.memoryStorage();

const fileFilter = (_req, file, cb) => {
  const mime = (file.mimetype || '').toLowerCase();
  const ext = path.extname(file.originalname || '').toLowerCase();

  if (ALLOWED_MIME_TYPES.has(mime) || ALLOWED_EXTENSIONS.has(ext)) {
    return cb(null, true);
  }
  return cb(
    new ApiError(400, 'Only JPEG, PNG, and WEBP image files are allowed')
  );
};

const uploader = multer({
  storage,
  fileFilter,
  limits: {
    fileSize: 5 * 1024 * 1024, // 5 MB per photo
    files: 10,
  },
});

/**
 * Middleware to handle up to 10 PG photos in memory on field `photos`.
 */
const uploadPgPhotos = (req, res, next) => {
  uploader.array('photos', 10)(req, res, (err) => {
    if (!err) {
      return next();
    }
    if (err instanceof multer.MulterError) {
      if (err.code === 'LIMIT_FILE_SIZE') {
        return next(new ApiError(400, 'Each image must be 5 MB or smaller'));
      }
      if (err.code === 'LIMIT_FILE_COUNT' || err.code === 'LIMIT_UNEXPECTED_FILE') {
        return next(new ApiError(400, 'You can upload up to 10 photos at a time'));
      }
      return next(new ApiError(400, err.message));
    }
    return next(err);
  });
};

module.exports = {
  uploadPgPhotos,
};
