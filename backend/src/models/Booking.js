const mongoose = require('mongoose');

const BOOKING_STATUSES = Object.freeze([
  'Pending',
  'Accepted',
  'Rejected',
  'Cancelled',
]);

const bookingSchema = new mongoose.Schema(
  {
    pg: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'PG',
      required: [true, 'PG reference is required'],
    },
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'User reference is required'],
    },
    owner: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'Owner reference is required'],
    },
    moveInDate: {
      type: Date,
      required: [true, 'Preferred move-in date is required'],
    },
    duration: {
      type: String,
      required: [true, 'Stay duration is required'],
      trim: true,
      minlength: [2, 'Duration must be at least 2 characters long'],
      maxlength: [80, 'Duration cannot exceed 80 characters'],
    },
    message: {
      type: String,
      trim: true,
      maxlength: [1000, 'Message cannot exceed 1000 characters'],
      default: '',
    },
    status: {
      type: String,
      enum: {
        values: BOOKING_STATUSES,
        message: 'Status must be one of: Pending, Accepted, Rejected, Cancelled',
      },
      default: 'Pending',
    },
    ownerResponseNote: {
      type: String,
      trim: true,
      maxlength: [500, 'Response note cannot exceed 500 characters'],
    },
    respondedAt: {
      type: Date,
    },
  },
  {
    timestamps: true,
  }
);

bookingSchema.index({ user: 1, createdAt: -1 });
bookingSchema.index({ owner: 1, status: 1, createdAt: -1 });
bookingSchema.index({ pg: 1, createdAt: -1 });
bookingSchema.index(
  { pg: 1, user: 1 },
  {
    unique: true,
    partialFilterExpression: { status: 'Pending' },
  }
);

const Booking = mongoose.model('Booking', bookingSchema);
Booking.BOOKING_STATUSES = BOOKING_STATUSES;

module.exports = Booking;
