const ApiResponse = require('../utils/ApiResponse');
const authService = require('../services/authService');

/**
 * POST /api/auth/register
 * Registers a new user (role automatically assigned to "user").
 */
const registerUser = async (req, res) => {
  const result = await authService.registerUser(req.body);

  return ApiResponse.ok(res, {
    statusCode: 201,
    message: 'User registered successfully',
    data: result,
  });
};

/**
 * POST /api/auth/register-owner
 * Registers a new PG owner (role automatically assigned to "owner").
 */
const registerOwner = async (req, res) => {
  const result = await authService.registerOwner(req.body);

  return ApiResponse.ok(res, {
    statusCode: 201,
    message: 'PG owner registered successfully',
    data: result,
  });
};

/**
 * POST /api/auth/login
 * Authenticates user/owner credentials and returns a JWT token + profile.
 */
const login = async (req, res) => {
  const result = await authService.login(req.body);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Login successful',
    data: result,
  });
};

/**
 * POST /api/auth/google
 * Verifies a Google ID token and returns a JWT token + profile.
 */
const googleLogin = async (req, res) => {
  const result = await authService.loginWithGoogle(req.body.idToken, {
    requireExisting: req.body.requireExisting !== false,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: result.registrationRequired
      ? 'Google account verified. Complete your profile to finish registration.'
      : 'Google login successful',
    data: result,
  });
};

/**
 * GET /api/auth/me
 * Returns the authenticated user's profile without password information.
 */
const getProfile = (req, res) => {
  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Profile fetched successfully',
    data: {
      user: req.user,
    },
  });
};

/**
 * PUT /api/auth/me
 * Updates permitted profile fields for the authenticated user.
 */
const updateProfile = async (req, res) => {
  const user = await authService.updateProfile(req.user._id, req.body);

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Profile updated successfully',
    data: {
      user,
    },
  });
};

module.exports = {
  registerUser,
  registerOwner,
  login,
  googleLogin,
  getProfile,
  updateProfile,
};

