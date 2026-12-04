const express = require('express');
const authController = require('../controllers/authController');
const authenticate = require('../middleware/authMiddleware');
const validateRequest = require('../middleware/validateRequest');
const {
  registerUserValidation,
  registerOwnerValidation,
  loginValidation,
  googleLoginValidation,
  updateProfileValidation,
} = require('../validators/authValidators');

const router = express.Router();

router.post(
  '/register',
  registerUserValidation,
  validateRequest,
  authController.registerUser
);

router.post(
  '/register-owner',
  registerOwnerValidation,
  validateRequest,
  authController.registerOwner
);

router.post(
  '/login',
  loginValidation,
  validateRequest,
  authController.login
);

router.post(
  '/google',
  googleLoginValidation,
  validateRequest,
  authController.googleLogin
);

router.get('/me', authenticate, authController.getProfile);

router.put(
  '/me',
  authenticate,
  updateProfileValidation,
  validateRequest,
  authController.updateProfile
);

router.patch(
  '/me',
  authenticate,
  updateProfileValidation,
  validateRequest,
  authController.updateProfile
);

module.exports = router;

