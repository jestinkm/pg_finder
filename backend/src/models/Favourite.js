const mongoose = require('mongoose');

const favouriteSchema = new mongoose.Schema(
  {
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'User reference is required'],
    },
    pg: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'PG',
      required: [true, 'PG reference is required'],
    },
  },
  {
    timestamps: { createdAt: true, updatedAt: false },
  }
);

// Prevent the same user from favouriting the same PG multiple times
favouriteSchema.index({ user: 1, pg: 1 }, { unique: true });
favouriteSchema.index({ pg: 1 });
favouriteSchema.index({ user: 1, createdAt: -1 });

const Favourite = mongoose.model('Favourite', favouriteSchema);

module.exports = Favourite;

