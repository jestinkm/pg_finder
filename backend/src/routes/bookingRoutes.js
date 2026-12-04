const express = require('express');
const bookingController = require('../controllers/bookingController');
const authenticate = require('../middleware/authMiddleware');
const { requireUser, requireOwner } = require('../middleware/roleMiddleware');
const validateRequest = require('../middleware/validateRequest');
const {
  createBookingValidation,
  listBookingsQueryValidation,
  updateBookingStatusValidation,
} = require('../validators/bookingValidators');

const router = express.Router();

router.post(
  '/',
  authenticate,
  requireUser,
  createBookingValidation,
  validateRequest,
  bookingController.createBooking
);

router.get(
  '/my',
  authenticate,
  requireUser,
  listBookingsQueryValidation,
  validateRequest,
  bookingController.getMyBookings
);

router.get(
  '/owner',
  authenticate,
  requireOwner,
  listBookingsQueryValidation,
  validateRequest,
  bookingController.getOwnerBookings
);

router.patch(
  '/:id/status',
  authenticate,
  updateBookingStatusValidation,
  validateRequest,
  bookingController.updateBookingStatus
);

module.exports = router;
