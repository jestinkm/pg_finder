const express = require('express');
const favouriteController = require('../controllers/favouriteController');
const authenticate = require('../middleware/authMiddleware');
const { requireUser } = require('../middleware/roleMiddleware');
const validateRequest = require('../middleware/validateRequest');
const { pgIdParamValidation } = require('../validators/favouriteValidators');

const router = express.Router();

router.get(
  '/count/:pgId',
  authenticate,
  pgIdParamValidation,
  validateRequest,
  favouriteController.getFavouriteCount
);

router.get(
  '/',
  authenticate,
  requireUser,
  favouriteController.getMyFavourites
);

router.post(
  '/:pgId',
  authenticate,
  requireUser,
  pgIdParamValidation,
  validateRequest,
  favouriteController.addFavourite
);

router.delete(
  '/:pgId',
  authenticate,
  requireUser,
  pgIdParamValidation,
  validateRequest,
  favouriteController.removeFavourite
);

module.exports = router;

