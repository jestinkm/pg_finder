const ApiResponse = require('../utils/ApiResponse');
const bookingService = require('../services/bookingService');

/**
 * POST /api/bookings
 * Submits a booking / enquiry request by the authenticated user.
 */
const createBooking = async (req, res) => {
  const booking = await bookingService.createBooking({
    user: req.user,
    pgId: req.body.pgId,
    moveInDate: req.body.moveInDate,
    duration: req.body.duration,
    message: req.body.message,
  });

  return ApiResponse.ok(res, {
    statusCode: 201,
    message: 'Booking enquiry submitted successfully',
    data: { booking },
  });
};

/**
 * GET /api/bookings/my
 * Lists booking enquiries submitted by the authenticated user.
 */
const getMyBookings = async (req, res) => {
  const result = await bookingService.getUserBookings(req.user._id, {
    status: req.query.status,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Your booking enquiries fetched successfully',
    data: result,
  });
};

/**
 * GET /api/bookings/owner
 * Lists booking enquiries received for the authenticated owner's PG listings.
 */
const getOwnerBookings = async (req, res) => {
  const result = await bookingService.getOwnerBookings(req.user._id, {
    status: req.query.status,
    pgId: req.query.pgId,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Owner booking requests fetched successfully',
    data: result,
  });
};

/**
 * PATCH /api/bookings/:id/status
 * Cancels (user) or Accepts/Rejects (owner) a Pending booking enquiry.
 */
const updateBookingStatus = async (req, res) => {
  const booking = await bookingService.updateBookingStatus({
    bookingId: req.params.id,
    actor: req.user,
    status: req.body.status,
    ownerResponseNote: req.body.ownerResponseNote,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: `Booking enquiry ${booking.status.toLowerCase()} successfully`,
    data: { booking },
  });
};

module.exports = {
  createBooking,
  getMyBookings,
  getOwnerBookings,
  updateBookingStatus,
};
