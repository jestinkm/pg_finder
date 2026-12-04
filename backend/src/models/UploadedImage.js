const mongoose = require('mongoose');

const uploadedImageSchema = new mongoose.Schema(
  {
    owner: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    pg: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'PG',
      default: null,
      index: true,
    },
    secure_url: {
      type: String,
      required: true,
      trim: true,
    },
    public_id: {
      type: String,
      required: true,
      trim: true,
    },
  },
  {
    timestamps: true,
  }
);

uploadedImageSchema.index({ owner: 1, secure_url: 1 });
uploadedImageSchema.index({ public_id: 1 }, { unique: true });

const UploadedImage = mongoose.model('UploadedImage', uploadedImageSchema);

module.exports = UploadedImage;
