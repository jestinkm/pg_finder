const jwt = require('jsonwebtoken');
const { OAuth2Client } = require('google-auth-library');
const User = require('../models/User');
const { env } = require('../config/env');
const { ROLES } = require('../constants/roles');
const ApiError = require('../utils/ApiError');

const googleOAuthClient = new OAuth2Client();
const VALID_GOOGLE_ISSUERS = new Set([
  'accounts.google.com',
  'https://accounts.google.com',
]);

const generateToken = (user) => {
  return jwt.sign(
    {
      sub: user._id.toString(),
      role: user.role,
    },
    env.jwtSecret,
    {
      expiresIn: env.jwtExpiresIn,
    }
  );
};

const sanitizeUser = (user) => user.toObject();

const ensureEmailAvailable = async (email) => {
  const existing = await User.exists({ email: email.toLowerCase().trim() });
  if (existing) {
    throw new ApiError(409, 'An account with this email already exists');
  }
};

const verifyGoogleIdToken = async (idToken) => {
  if (!Array.isArray(env.googleClientIds) || env.googleClientIds.length === 0) {
    throw new ApiError(500, 'Google authentication is not configured on the server');
  }

  let ticket;
  try {
    ticket = await googleOAuthClient.verifyIdToken({
      idToken,
      audience: env.googleClientIds,
    });
  } catch (_error) {
    throw new ApiError(401, 'Invalid or expired Google ID token');
  }

  const payload = ticket.getPayload();
  if (!payload || !VALID_GOOGLE_ISSUERS.has(payload.iss)) {
    throw new ApiError(401, 'Invalid Google authentication token');
  }

  if (payload.email_verified !== true) {
    throw new ApiError(401, 'Google account email must be verified');
  }

  const googleId = typeof payload.sub === 'string' ? payload.sub.trim() : '';
  const rawEmail = typeof payload.email === 'string' ? payload.email : '';
  const email = rawEmail.toLowerCase().trim();

  if (!googleId || !email) {
    throw new ApiError(401, 'Google token missing required identity claims');
  }

  const rawName = typeof payload.name === 'string' ? payload.name.trim() : '';
  const name =
    rawName.length >= 2
      ? rawName.slice(0, 100)
      : email.split('@')[0].slice(0, 100).padEnd(2, '0');
  const picture =
    typeof payload.picture === 'string' && payload.picture.trim()
      ? payload.picture.trim()
      : undefined;

  return {
    googleId,
    email,
    name,
    picture,
  };
};

const resolveRegistrationIdentity = async (payload) => {
  const googleToken =
    typeof payload.googleIdToken === 'string'
      ? payload.googleIdToken.trim()
      : '';

  if (!googleToken) {
    await ensureEmailAvailable(payload.email);
    return {
      name: payload.name,
      email: payload.email,
      password: payload.password,
      authProvider: 'local',
    };
  }

  const googleProfile = await verifyGoogleIdToken(googleToken);
  const existing = await User.exists({
    $or: [{ email: googleProfile.email }, { googleId: googleProfile.googleId }],
  });
  if (existing) {
    throw new ApiError(
      409,
      'An account with this Google email already exists. Please login instead.'
    );
  }

  return {
    name: payload.name || googleProfile.name,
    email: googleProfile.email,
    ...(payload.password ? { password: payload.password } : {}),
    authProvider: 'google',
    googleId: googleProfile.googleId,
    ...(googleProfile.picture ? { profilePicture: googleProfile.picture } : {}),
  };
};

/**
 * Registers a standard PG seeker account with role locked to "user".
 */
const registerUser = async (payload) => {
  const identity = await resolveRegistrationIdentity(payload);

  const userData = {
    ...identity,
    dateOfBirth: payload.dateOfBirth || undefined,
    address: payload.address,
    phone: payload.phone,
    gender: payload.gender,
    role: ROLES.USER,
    occupation: payload.occupation,
  };

  if (payload.occupation === 'studying' && payload.educationDetails) {
    userData.educationDetails = {
      institutionName: payload.educationDetails.institutionName,
      course: payload.educationDetails.course,
      yearOfStudy: payload.educationDetails.yearOfStudy,
    };
  }

  if (payload.occupation === 'employee' && payload.employmentDetails) {
    userData.employmentDetails = {
      experience: payload.employmentDetails.experience,
      companyName: payload.employmentDetails.companyName,
    };
  }

  const user = await User.create(userData);
  const token = generateToken(user);

  return {
    token,
    user: sanitizeUser(user),
  };
};

/**
 * Registers a PG owner account with role locked to "owner".
 */
const registerOwner = async (payload) => {
  const identity = await resolveRegistrationIdentity(payload);

  const user = await User.create({
    ...identity,
    phone: payload.phone,
    address: payload.address,
    role: ROLES.OWNER,
  });

  const token = generateToken(user);

  return {
    token,
    user: sanitizeUser(user),
  };
};

/**
 * Authenticates a user or owner by email and password and issues a JWT.
 */
const login = async ({ email, password }) => {
  const normalizedEmail = email.toLowerCase().trim();
  const user = await User.findOne({ email: normalizedEmail }).select('+password');

  if (!user) {
    throw new ApiError(401, 'Invalid email or password');
  }

  const isPasswordValid = await user.comparePassword(password);
  if (!isPasswordValid) {
    throw new ApiError(401, 'Invalid email or password');
  }

  const token = generateToken(user);

  return {
    token,
    user: sanitizeUser(user),
  };
};

/**
 * Verifies a Google ID token via Google's official OAuth2Client,
 * links or creates a User account cleanly (never assigning owner role),
 * and issues a standard application JWT.
 */
const loginWithGoogle = async (idToken, { requireExisting = false } = {}) => {
  const { googleId, email: normalizedEmail, name: verifiedName, picture } =
    await verifyGoogleIdToken(idToken);

  let user = await User.findOne({ email: normalizedEmail });
  if (!user) {
    user = await User.findOne({ googleId });
  }

  if (user) {
    if (user.googleId && user.googleId !== googleId) {
      throw new ApiError(
        409,
        'This email is already linked to a different Google account'
      );
    }

    let modified = false;
    if (!user.googleId) {
      user.googleId = googleId;
      modified = true;
    }
    if (!user.profilePicture && picture) {
      user.profilePicture = picture;
      modified = true;
    }

    if (modified) {
      await user.save();
    }
  } else if (requireExisting) {
    return {
      registrationRequired: true,
      googleProfile: {
        name: verifiedName,
        email: normalizedEmail,
        ...(picture ? { picture } : {}),
      },
    };
  } else {
    user = await User.create({
      name: verifiedName,
      email: normalizedEmail,
      role: ROLES.USER,
      authProvider: 'google',
      googleId,
      ...(picture ? { profilePicture: picture } : {}),
    });
  }

  const token = generateToken(user);

  return {
    token,
    user: sanitizeUser(user),
  };
};

/**
 * Updates permitted profile fields for the authenticated user.
 */
const updateProfile = async (userId, payload) => {
  const user = await User.findById(userId);
  if (!user) {
    throw new ApiError(404, 'User not found');
  }

  if (payload.name !== undefined) user.name = payload.name;
  if (payload.phone !== undefined) user.phone = payload.phone;
  if (payload.address !== undefined) user.address = payload.address;
  if (payload.dateOfBirth !== undefined) {
    user.dateOfBirth = payload.dateOfBirth || undefined;
  }
  if (payload.gender !== undefined) {
    user.gender = payload.gender || undefined;
  }
  if (payload.occupation !== undefined) {
    user.occupation = payload.occupation || undefined;
  }

  const targetOccupation = user.occupation;
  if (targetOccupation === 'studying') {
    if (payload.educationDetails) {
      user.educationDetails = {
        institutionName: payload.educationDetails.institutionName,
        course: payload.educationDetails.course,
        yearOfStudy: payload.educationDetails.yearOfStudy,
      };
    }
    user.employmentDetails = undefined;
  } else if (targetOccupation === 'employee') {
    if (payload.employmentDetails) {
      user.employmentDetails = {
        experience: payload.employmentDetails.experience,
        companyName: payload.employmentDetails.companyName,
      };
    }
    user.educationDetails = undefined;
  }

  await user.save();
  return sanitizeUser(user);
};

module.exports = {
  registerUser,
  registerOwner,
  login,
  loginWithGoogle,
  updateProfile,
};

