const express = require('express');
const pgController = require('../controllers/pgController');
const authenticate = require('../middleware/authMiddleware');
const { requireOwner } = require('../middleware/roleMiddleware');
const { uploadPgPhotos } = require('../middleware/uploadMiddleware');
const validateRequest = require('../middleware/validateRequest');
const {
  pgIdValidation,
  createPgValidation,
  updatePgValidation,
  deleteUploadedImageValidation,
  deletePgImageValidation,
  listPgQueryValidation,
  nearbyPgQueryValidation,
} = require('../validators/pgValidators');

const router = express.Router();

router.get(
  '/nearby',
  nearbyPgQueryValidation,
  validateRequest,
  pgController.getNearbyPgs
);

router.get(
  '/my-listings',
  authenticate,
  requireOwner,
  pgController.getMyListings
);

router.post(
  '/upload-images',
  authenticate,
  requireOwner,
  uploadPgPhotos,
  pgController.uploadPgImages
);

router.delete(
  '/images',
  authenticate,
  requireOwner,
  deleteUploadedImageValidation,
  validateRequest,
  pgController.deleteUploadedImage
);

router.get(
  '/',
  listPgQueryValidation,
  validateRequest,
  pgController.listPgs
);

router.get(
  '/:id',
  pgIdValidation,
  validateRequest,
  pgController.getPgById
);

router.post(
  '/',
  authenticate,
  requireOwner,
  createPgValidation,
  validateRequest,
  pgController.createPg
);

router.put(
  '/:id',
  authenticate,
  requireOwner,
  updatePgValidation,
  validateRequest,
  pgController.updatePg
);

router.delete(
  '/:id/images',
  authenticate,
  requireOwner,
  deletePgImageValidation,
  validateRequest,
  pgController.deletePgImage
);

router.delete(
  '/:id',
  authenticate,
  requireOwner,
  pgIdValidation,
  validateRequest,
  pgController.deletePg
);

module.exports = router;
