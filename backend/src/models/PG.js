const mongoose = require('mongoose');

const GENDER_TYPES = Object.freeze(['boys', 'girls', 'unisex']);
const ROOM_TYPES = Object.freeze(['AC', 'Non-AC']);
const FOOD_OPTIONS = Object.freeze(['with_food', 'without_food']);

const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const PHONE_REGEX = /^\+?[0-9]{10,15}$/;

const locationSchema = new mongoose.Schema(
  {
    latitude: {
      type: Number,
      min: [-90, 'Latitude must be between -90 and 90'],
      max: [90, 'Latitude must be between -90 and 90'],
    },
    longitude: {
      type: Number,
      min: [-180, 'Longitude must be between -180 and 180'],
      max: [180, 'Longitude must be between -180 and 180'],
    },
  },
  { _id: false }
);

const geoPointSchema = new mongoose.Schema(
  {
    type: {
      type: String,
      enum: ['Point'],
      required: true,
    },
    coordinates: {
      type: [Number],
      required: true,
      validate: {
        validator: (coords) =>
          Array.isArray(coords) &&
          coords.length === 2 &&
          typeof coords[0] === 'number' &&
          typeof coords[1] === 'number' &&
          coords[0] >= -180 &&
          coords[0] <= 180 &&
          coords[1] >= -90 &&
          coords[1] <= 90,
        message: 'GeoJSON Point coordinates must be [longitude, latitude]',
      },
    },
  },
  { _id: false }
);

const rentSchema = new mongoose.Schema(
  {
    minimum: {
      type: Number,
      required: [true, 'Minimum rent is required'],
      min: [0, 'Minimum rent cannot be negative'],
    },
    maximum: {
      type: Number,
      required: [true, 'Maximum rent is required'],
      min: [0, 'Maximum rent cannot be negative'],
      validate: {
        validator: function (value) {
          if (this && typeof this.minimum === 'number') {
            return value >= this.minimum;
          }
          return true;
        },
        message: 'Maximum rent must be greater than or equal to minimum rent',
      },
    },
  },
  { _id: false }
);

const pgImageSchema = new mongoose.Schema(
  {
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
  { _id: false }
);

const pgSchema = new mongoose.Schema(
  {
    owner: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'Owner reference is required'],
    },
    pgName: {
      type: String,
      required: [true, 'PG name is required'],
      trim: true,
      minlength: [2, 'PG name must be at least 2 characters long'],
      maxlength: [120, 'PG name cannot exceed 120 characters'],
    },
    contact: {
      type: String,
      required: [true, 'Contact number is required'],
      trim: true,
      match: [PHONE_REGEX, 'Please provide a valid contact number (10-15 digits)'],
    },
    email: {
      type: String,
      trim: true,
      lowercase: true,
      match: [EMAIL_REGEX, 'Please provide a valid email address'],
    },
    address: {
      type: String,
      required: [true, 'Address is required'],
      trim: true,
      minlength: [5, 'Address must be at least 5 characters long'],
      maxlength: [300, 'Address cannot exceed 300 characters'],
    },
    location: {
      type: locationSchema,
      default: undefined,
    },
    geoLocation: {
      type: geoPointSchema,
      default: undefined,
    },
    rent: {
      type: rentSchema,
      required: [true, 'Rent range is required'],
    },
    genderType: {
      type: String,
      required: [true, 'Gender type is required'],
      enum: {
        values: GENDER_TYPES,
        message: 'Gender type must be one of: boys, girls, unisex',
      },
    },
    sharing: {
      type: [Number],
      default: [],
      validate: {
        validator: (values) =>
          Array.isArray(values) &&
          values.every((v) => Number.isInteger(v) && v >= 1 && v <= 10),
        message: 'Sharing options must be whole numbers between 1 and 10',
      },
    },
    roomType: {
      type: String,
      required: [true, 'Room type is required'],
      enum: {
        values: ROOM_TYPES,
        message: 'Room type must be either AC or Non-AC',
      },
    },
    food: {
      type: String,
      required: [true, 'Food option is required'],
      enum: {
        values: FOOD_OPTIONS,
        message: 'Food option must be either with_food or without_food',
      },
    },
    features: {
      type: [
        {
          type: String,
          trim: true,
          maxlength: [60, 'Each feature cannot exceed 60 characters'],
        },
      ],
      default: [],
    },
    photos: {
      type: [
        {
          type: String,
          trim: true,
        },
      ],
      default: [],
    },
    images: {
      type: [pgImageSchema],
      default: [],
    },
    isActive: {
      type: Boolean,
      default: true,
    },
    favouritesCount: {
      type: Number,
      default: 0,
      min: [0, 'Favourites count cannot be negative'],
    },
    averageRating: {
      type: Number,
      default: 0,
      min: [0, 'Average rating cannot be negative'],
      max: [5, 'Average rating cannot exceed 5'],
    },
    totalReviews: {
      type: Number,
      default: 0,
      min: [0, 'Total reviews cannot be negative'],
    },
  },
  {
    timestamps: true,
  }
);

pgSchema.index({ owner: 1, createdAt: -1 });
pgSchema.index({ genderType: 1, roomType: 1, food: 1 });
pgSchema.index({ 'rent.minimum': 1, 'rent.maximum': 1 });
pgSchema.index({ sharing: 1 });
pgSchema.index({ 'location.latitude': 1, 'location.longitude': 1 });
pgSchema.index({ geoLocation: '2dsphere' });
pgSchema.index({ pgName: 'text', address: 'text', features: 'text' });
pgSchema.index({ createdAt: -1 });

pgSchema.pre('save', function () {
  if (
    this.location &&
    typeof this.location.latitude === 'number' &&
    typeof this.location.longitude === 'number'
  ) {
    this.geoLocation = {
      type: 'Point',
      coordinates: [this.location.longitude, this.location.latitude],
    };
  } else if (
    this.geoLocation &&
    Array.isArray(this.geoLocation.coordinates) &&
    this.geoLocation.coordinates.length === 2
  ) {
    this.location = {
      latitude: this.geoLocation.coordinates[1],
      longitude: this.geoLocation.coordinates[0],
    };
  }
});

const PG = mongoose.model('PG', pgSchema);

module.exports = PG;

