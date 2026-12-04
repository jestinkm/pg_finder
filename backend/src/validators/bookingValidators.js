const { body, param, query } = require('express-validator');
const { BOOKING_STATUSES } = require('../models/Booking');

const STATUS_FILTER_VALUES = BOOKING_STATUSES;
const TRANSITION_STATUS_VALUES = ['Accepted', 'Rejected', 'Cancelled'];

const createBookingValidation = [
  body('pgId')
    .notEmpty()
    .withMessage('PG listing ID is required')
    .isMongoId()
    .withMessage('Invalid PG listing ID'),
  body('moveInDate')
    .notEmpty()
    .withMessage('Preferred move-in date is required')
    .isISO8601()
    .withMessage('Move-in date must be a valid ISO-8601 date')
    .custom((value) => {
      const parsed = new Date(value);
      if (Number.isNaN(parsed.getTime())) {
        throw new Error('Move-in date is invalid');
      }
      const today = new Date();
      today.setUTCHours(0, 0, 0, 0);
      const chosen = new Date(parsed);
      chosen.setUTCHours(0, 0, 0, 0);
      if (chosen < today) {
        throw new Error('Move-in date cannot be in the past');
      }
      return true;
    }),
  body('duration')
    .isString()
    .withMessage('Duration must be text')
    .trim()
    .notEmpty()
    .withMessage('Stay duration is required')
    .isLength({ min: 2, max: 80 })
    .withMessage('Stay duration must be between 2 and 80 characters'),
  body('message')
    .optional({ values: 'null' })
    .isString()
    .withMessage('Message must be text')
    .trim()
    .isLength({ max: 1000 })
    .withMessage('Message cannot exceed 1000 characters'),
];

const listBookingsQueryValidation = [
  query('status')
    .optional({ values: 'falsy' })
    .isIn(STATUS_FILTER_VALUES)
    .withMessage(
      `Status must be one of: ${STATUS_FILTER_VALUES.join(', ')}`
    ),
  query('pgId')
    .optional({ values: 'falsy' })
    .isMongoId()
    .withMessage('Invalid PG listing ID'),
];

const updateBookingStatusValidation = [
  param('id').isMongoId().withMessage('Invalid booking ID'),
  body('status')
    .notEmpty()
    .withMessage('Booking status is required')
    .isIn(TRANSITION_STATUS_VALUES)
    .withMessage(
      `Status must be one of: ${TRANSITION_STATUS_VALUES.join(', ')}`
    ),
  body('ownerResponseNote')
    .optional({ values: 'null' })
    .isString()
    .withMessage('Response note must be text')
    .trim()
    .isLength({ max: 500 })
    .withMessage('Response note cannot exceed 500 characters'),
];

module.exports = {
  createBookingValidation,
  listBookingsQueryValidation,
  updateBookingStatusValidation,
};
