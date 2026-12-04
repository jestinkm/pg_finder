const Booking = require('../models/Booking');
const PG = require('../models/PG');
const { ROLES } = require('../constants/roles');
const ApiError = require('../utils/ApiError');
const notificationService = require('./notificationService');

const PG_SUMMARY_FIELDS = 'pgName address rent genderType roomType photos contact isActive';
const USER_SUMMARY_FIELDS = 'name email phone gender occupation profilePicture';
const OWNER_SUMMARY_FIELDS = 'name email phone';

const BOOKING_POPULATE_PATHS = [
  { path: 'pg', select: PG_SUMMARY_FIELDS },
  { path: 'user', select: USER_SUMMARY_FIELDS },
  { path: 'owner', select: OWNER_SUMMARY_FIELDS },
];

// Accepts either a Mongoose Query (before execution) or a Document; using a
// single array `.populate([...])` avoids Document `.populate().populate()` errors.
const populateBooking = (target) => {
  if (!target) return null;
  return target.populate(BOOKING_POPULATE_PATHS);
};

/**
 * Submits a new booking / enquiry request from a PG seeker to the PG owner.
 */
const createBooking = async ({
  user,
  pgId,
  moveInDate,
  duration,
  message = '',
}) => {
  const pg = await PG.findById(pgId).select('_id owner pgName isActive').lean();
  if (!pg || pg.isActive === false || !pg.owner) {
    throw new ApiError(404, 'PG listing not found or unavailable');
  }

  if (pg.owner.toString() === user._id.toString()) {
    throw new ApiError(403, 'PG owners cannot book or enquire on their own PG');
  }

  const existingPending = await Booking.exists({
    pg: pgId,
    user: user._id,
    status: 'Pending',
  });
  if (existingPending) {
    throw new ApiError(
      409,
      'You already have a pending booking enquiry for this PG'
    );
  }

  let booking;
  try {
    booking = await Booking.create({
      pg: pgId,
      user: user._id,
      owner: pg.owner,
      moveInDate: new Date(moveInDate),
      duration,
      message,
      status: 'Pending',
    });
  } catch (error) {
    if (error && error.code === 11000) {
      throw new ApiError(
        409,
        'You already have a pending booking enquiry for this PG'
      );
    }
    throw error;
  }

  await populateBooking(booking);

  try {
    await notificationService.notifyOwnerOfBookingRequest({
      booking,
      pg,
      user,
    });
  } catch (error) {
    console.error(
      '[Notifications] Failed to notify owner of booking enquiry:',
      error.message
    );
  }

  return booking;
};

/**
 * Lists booking enquiries submitted by the authenticated user.
 */
const getUserBookings = async (userId, { status } = {}) => {
  const filter = { user: userId };
  if (status) {
    filter.status = status;
  }

  const bookings = await populateBooking(
    Booking.find(filter).sort({ createdAt: -1 })
  );

  return { bookings };
};

/**
 * Lists booking enquiries received for PGs owned by the authenticated owner,
 * along with status summary counts.
 */
const getOwnerBookings = async (ownerId, { status, pgId } = {}) => {
  const baseFilter = { owner: ownerId };
  if (pgId) {
    baseFilter.pg = pgId;
  }

  const listFilter = { ...baseFilter };
  if (status) {
    listFilter.status = status;
  }

  const [bookings, statusStats] = await Promise.all([
    populateBooking(Booking.find(listFilter).sort({ createdAt: -1 })),
    Booking.aggregate([
      { $match: baseFilter },
      { $group: { _id: '$status', count: { $sum: 1 } } },
    ]),
  ]);

  const counts = {
    total: 0,
    pending: 0,
    accepted: 0,
    rejected: 0,
    cancelled: 0,
  };

  for (const row of statusStats) {
    const key = String(row._id || '').toLowerCase();
    const count = row.count || 0;
    counts.total += count;
    if (Object.prototype.hasOwnProperty.call(counts, key)) {
      counts[key] = count;
    }
  }

  return {
    bookings,
    counts,
  };
};

/**
 * Updates booking status with strict role & ownership checks:
 * - User: can cancel only their own Pending booking.
 * - Owner: can accept or reject only Pending bookings for their own PGs.
 */
const updateBookingStatus = async ({
  bookingId,
  actor,
  status,
  ownerResponseNote,
}) => {
  const booking = await Booking.findById(bookingId);
  if (!booking) {
    throw new ApiError(404, 'Booking enquiry not found');
  }

  if (booking.status !== 'Pending') {
    throw new ApiError(
      400,
      `Cannot update a booking that is already ${booking.status}`
    );
  }

  const actorId = actor._id.toString();

  if (status === 'Cancelled') {
    if (actor.role !== ROLES.USER || booking.user?.toString() !== actorId) {
      throw new ApiError(
        403,
        'Only the user who submitted this booking can cancel it'
      );
    }

    const updatedBooking = await Booking.findOneAndUpdate(
      {
        _id: bookingId,
        user: actor._id,
        status: 'Pending',
      },
      {
        $set: {
          status: 'Cancelled',
          respondedAt: new Date(),
        },
      },
      {
        returnDocument: 'after',
        runValidators: true,
      }
    );

    if (!updatedBooking) {
      const latest = await Booking.findById(bookingId).select('status').lean();
      if (!latest) {
        throw new ApiError(404, 'Booking enquiry not found');
      }
      throw new ApiError(
        400,
        `Cannot update a booking that is already ${latest.status}`
      );
    }

    await populateBooking(updatedBooking);
    return updatedBooking;
  }

  if (status === 'Accepted' || status === 'Rejected') {
    if (actor.role !== ROLES.OWNER || booking.owner?.toString() !== actorId) {
      throw new ApiError(
        403,
        'Only the PG owner can accept or reject this booking enquiry'
      );
    }

    const updateSet = {
      status,
      respondedAt: new Date(),
    };
    if (ownerResponseNote !== undefined && ownerResponseNote !== null) {
      updateSet.ownerResponseNote = ownerResponseNote;
    }

    const updatedBooking = await Booking.findOneAndUpdate(
      {
        _id: bookingId,
        owner: actor._id,
        status: 'Pending',
      },
      {
        $set: updateSet,
      },
      {
        returnDocument: 'after',
        runValidators: true,
      }
    );

    if (!updatedBooking) {
      const latest = await Booking.findById(bookingId).select('status').lean();
      if (!latest) {
        throw new ApiError(404, 'Booking enquiry not found');
      }
      throw new ApiError(
        400,
        `Cannot update a booking that is already ${latest.status}`
      );
    }

    await populateBooking(updatedBooking);

    try {
      await notificationService.notifyUserOfBookingDecision({
        booking: updatedBooking,
        pg: updatedBooking.pg,
      });
    } catch (error) {
      console.error(
        '[Notifications] Failed to notify user of booking decision:',
        error.message
      );
    }

    return updatedBooking;
  }

  throw new ApiError(400, 'Invalid booking status transition');
};

module.exports = {
  createBooking,
  getUserBookings,
  getOwnerBookings,
  updateBookingStatus,
};
