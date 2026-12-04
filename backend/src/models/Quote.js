const mongoose = require('mongoose');

const quoteSchema = new mongoose.Schema(
  {
    text: {
      type: String,
      required: [true, 'Quote text is required'],
      trim: true,
      maxlength: [500, 'Quote text cannot exceed 500 characters'],
    },
    author: {
      type: String,
      trim: true,
      default: 'PG Finder',
      maxlength: [100, 'Author name cannot exceed 100 characters'],
    },
    category: {
      type: String,
      trim: true,
      default: 'Motivation',
      maxlength: [60, 'Category cannot exceed 60 characters'],
    },
    isActive: {
      type: Boolean,
      default: true,
    },
    lastSentDateKey: {
      type: String,
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

quoteSchema.index({ isActive: 1, lastSentDateKey: 1 });

const Quote = mongoose.model('Quote', quoteSchema);

module.exports = Quote;

