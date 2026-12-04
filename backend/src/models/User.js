const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');
const { ROLES, ALL_ROLES } = require('../constants/roles');

const GENDERS = Object.freeze(['male', 'female', 'other']);
const OCCUPATIONS = Object.freeze(['studying', 'employee']);

const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const PHONE_REGEX = /^[6-9]\d{9}$/;
const BCRYPT_SALT_ROUNDS = 12;

const educationDetailsSchema = new mongoose.Schema(
  {
    institutionName: {
      type: String,
      trim: true,
      maxlength: [150, 'Institution name cannot exceed 150 characters'],
    },
    course: {
      type: String,
      trim: true,
      maxlength: [100, 'Course cannot exceed 100 characters'],
    },
    yearOfStudy: {
      type: String,
      trim: true,
      maxlength: [50, 'Year of study cannot exceed 50 characters'],
    },
  },
  { _id: false }
);

const employmentDetailsSchema = new mongoose.Schema(
  {
    experience: {
      type: Number,
      min: [0, 'Experience cannot be negative'],
      max: [70, 'Experience cannot exceed 70 years'],
    },
    companyName: {
      type: String,
      trim: true,
      maxlength: [150, 'Company name cannot exceed 150 characters'],
    },
  },
  { _id: false }
);

const recommendationPreferencesSchema = new mongoose.Schema(
  {
    preferredLocation: {
      type: String,
      trim: true,
      maxlength: [200, 'Preferred location cannot exceed 200 characters'],
    },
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
    minRent: {
      type: Number,
      min: [0, 'Minimum rent cannot be negative'],
    },
    maxRent: {
      type: Number,
      min: [0, 'Maximum rent cannot be negative'],
    },
    genderPreference: {
      type: String,
      enum: {
        values: ['boys', 'girls', 'unisex'],
        message: 'Gender preference must be one of: boys, girls, unisex',
      },
    },
    roomType: {
      type: String,
      enum: {
        values: ['AC', 'Non-AC'],
        message: 'Room type preference must be either AC or Non-AC',
      },
    },
    foodPreference: {
      type: String,
      enum: {
        values: ['with_food', 'without_food'],
        message: 'Food preference must be either with_food or without_food',
      },
    },
    sharingPreference: {
      type: Number,
      min: [1, 'Sharing preference must be at least 1'],
      max: [10, 'Sharing preference cannot exceed 10'],
    },
    maxDistanceKm: {
      type: Number,
      min: [1, 'Maximum distance must be at least 1 km'],
      max: [100, 'Maximum distance cannot exceed 100 km'],
      default: 15,
    },
  },
  { _id: false }
);

const userSchema = new mongoose.Schema(
  {
    name: {
      type: String,
      required: [true, 'Name is required'],
      trim: true,
      minlength: [2, 'Name must be at least 2 characters long'],
      maxlength: [100, 'Name cannot exceed 100 characters'],
    },
    dateOfBirth: {
      type: Date,
      validate: {
        validator: (value) => !value || value <= new Date(),
        message: 'Date of birth cannot be in the future',
      },
    },
    email: {
      type: String,
      required: [true, 'Email is required'],
      trim: true,
      lowercase: true,
      match: [EMAIL_REGEX, 'Please provide a valid email address'],
    },
    password: {
      type: String,
      required: [
        function () {
          return this.authProvider !== 'google' && !this.googleId;
        },
        'Password is required',
      ],
      minlength: [6, 'Password must be at least 6 characters long'],
      select: false,
    },
    address: {
      type: String,
      trim: true,
      maxlength: [300, 'Address cannot exceed 300 characters'],
    },
    phone: {
      type: String,
      required: [
        function () {
          return this.authProvider !== 'google' && !this.googleId;
        },
        'Phone number is required',
      ],
      trim: true,
      validate: {
        validator: (value) => !value || PHONE_REGEX.test(value),
        message: 'Please provide a valid 10-digit Indian phone number',
      },
    },
    gender: {
      type: String,
      enum: {
        values: GENDERS,
        message: 'Gender must be one of: male, female, other',
      },
    },
    role: {
      type: String,
      required: [true, 'Role is required'],
      enum: {
        values: ALL_ROLES,
        message: 'Role must be either user or owner',
      },
      default: ROLES.USER,
    },
    occupation: {
      type: String,
      enum: {
        values: OCCUPATIONS,
        message: 'Occupation must be either studying or employee',
      },
    },
    educationDetails: {
      type: educationDetailsSchema,
      default: undefined,
    },
    employmentDetails: {
      type: employmentDetailsSchema,
      default: undefined,
    },
    dailyQuoteEnabled: {
      type: Boolean,
      default: true,
    },
    authProvider: {
      type: String,
      enum: {
        values: ['local', 'google'],
        message: 'Auth provider must be either local or google',
      },
      default: 'local',
    },
    googleId: {
      type: String,
      trim: true,
    },
    profilePicture: {
      type: String,
      trim: true,
    },
    recommendationPreferences: {
      type: recommendationPreferencesSchema,
      default: undefined,
    },
  },
  {
    timestamps: true,
    toJSON: {
      transform: (_doc, ret) => {
        delete ret.password;
        delete ret.__v;
        return ret;
      },
    },
    toObject: {
      transform: (_doc, ret) => {
        delete ret.password;
        delete ret.__v;
        return ret;
      },
    },
  }
);

userSchema.index({ email: 1 }, { unique: true });
userSchema.index({ googleId: 1 }, { unique: true, sparse: true });
userSchema.index({ role: 1 });

userSchema.pre('save', async function () {
  if (!this.isModified('password')) {
    return;
  }

  const salt = await bcrypt.genSalt(BCRYPT_SALT_ROUNDS);
  this.password = await bcrypt.hash(this.password, salt);
});

userSchema.methods.comparePassword = async function (candidatePassword) {
  if (!this.password || !candidatePassword) {
    return false;
  }
  return bcrypt.compare(candidatePassword, this.password);
};

const User = mongoose.model('User', userSchema);

module.exports = User;

