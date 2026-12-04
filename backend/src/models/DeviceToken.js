const mongoose = require('mongoose');

const PLATFORMS = Object.freeze(['android', 'ios', 'web']);

const deviceTokenSchema = new mongoose.Schema(
  {
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'User reference is required'],
    },
    token: {
      type: String,
      required: [true, 'FCM device token is required'],
      trim: true,
      minlength: [10, 'FCM device token is invalid'],
    },
    platform: {
      type: String,
      enum: {
        values: PLATFORMS,
        message: 'Platform must be one of: android, ios, web',
      },
      default: 'android',
    },
    isActive: {
      type: Boolean,
      default: true,
    },
    lastUsedAt: {
      type: Date,
      default: Date.now,
    },
  },
  {
    timestamps: true,
  }
);

deviceTokenSchema.index({ token: 1 }, { unique: true });
deviceTokenSchema.index({ user: 1, isActive: 1 });

const DeviceToken = mongoose.model('DeviceToken', deviceTokenSchema);

module.exports = DeviceToken;

