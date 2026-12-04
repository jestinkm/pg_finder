const mongoose = require('mongoose');

const dailyNotificationLogSchema = new mongoose.Schema(
  {
    dateKey: {
      type: String,
      required: true,
      trim: true,
    },
    quote: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Quote',
      required: true,
    },
    recipientCount: {
      type: Number,
      default: 0,
      min: 0,
    },
    sentAt: {
      type: Date,
      default: Date.now,
    },
  },
  {
    timestamps: true,
  }
);

// Guarantees at most one daily quote notification per Asia/Kolkata calendar date
dailyNotificationLogSchema.index({ dateKey: 1 }, { unique: true });

const DailyNotificationLog = mongoose.model(
  'DailyNotificationLog',
  dailyNotificationLogSchema
);

module.exports = DailyNotificationLog;

