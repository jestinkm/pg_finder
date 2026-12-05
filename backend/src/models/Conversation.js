const mongoose = require('mongoose');

const conversationSchema = new mongoose.Schema(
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
    participants: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
      },
    ],
    lastMessageText: {
      type: String,
      trim: true,
      maxlength: [2000, 'Last message cannot exceed 2000 characters'],
      default: '',
    },
    lastMessageAt: {
      type: Date,
    },
    lastMessageSender: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
    },
    userUnreadCount: {
      type: Number,
      default: 0,
      min: [0, 'Unread count cannot be negative'],
    },
    ownerUnreadCount: {
      type: Number,
      default: 0,
      min: [0, 'Unread count cannot be negative'],
    },
  },
  {
    timestamps: true,
  }
);

// One conversation thread per user per PG listing (supports multiple PGs cleanly).
conversationSchema.index({ pg: 1, user: 1 }, { unique: true });
conversationSchema.index({ user: 1, lastMessageAt: -1, updatedAt: -1 });
conversationSchema.index({ owner: 1, lastMessageAt: -1, updatedAt: -1 });
conversationSchema.index({ participants: 1, lastMessageAt: -1, updatedAt: -1 });

const Conversation = mongoose.model('Conversation', conversationSchema);

module.exports = Conversation;
