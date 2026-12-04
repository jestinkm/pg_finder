const { body } = require('express-validator');

const INDIAN_PHONE_REGEX = /^[6-9]\d{9}$/;
const STRONG_PASSWORD_REGEX = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z\d]).+$/;

const nameRule = body('name')
  .trim()
  .notEmpty()
  .withMessage('Name is required')
  .isLength({ min: 2, max: 100 })
  .withMessage('Name must be between 2 and 100 characters');

const emailRule = body('email')
  .trim()
  .notEmpty()
  .withMessage('Email is required')
  .isEmail()
  .withMessage('Please provide a valid email address')
  .toLowerCase();

const passwordForRegistrationRule = body('password').custom((value, { req }) => {
  const hasGoogleToken =
    typeof req.body?.googleIdToken === 'string' &&
    req.body.googleIdToken.trim().length > 0;
  const rawPassword = typeof value === 'string' ? value : '';

  if (!rawPassword) {
    if (hasGoogleToken) {
      return true;
    }
    throw new Error('Password is required');
  }

  if (rawPassword.length < 8) {
    throw new Error('Password must be at least 8 characters long');
  }
  if (!STRONG_PASSWORD_REGEX.test(rawPassword)) {
    throw new Error(
      'Password must include uppercase, lowercase, number, and special character'
    );
  }
  return true;
});

const optionalGoogleIdTokenRule = body('googleIdToken')
  .optional({ values: 'falsy' })
  .isString()
  .withMessage('Google ID token must be a string')
  .trim();

const indianPhoneRule = body('phone')
  .trim()
  .notEmpty()
  .withMessage('Phone number is required')
  .matches(INDIAN_PHONE_REGEX)
  .withMessage('Please provide a valid 10-digit Indian phone number');

const addressRule = body('address')
  .optional({ values: 'falsy' })
  .isString()
  .withMessage('Address must be a string')
  .trim()
  .isLength({ max: 300 })
  .withMessage('Address cannot exceed 300 characters');

const disallowRoleOverride = body('role')
  .not()
  .exists()
  .withMessage('Role cannot be selected or overridden during registration');

const registerUserValidation = [
  disallowRoleOverride,
  nameRule,
  emailRule,
  passwordForRegistrationRule,
  optionalGoogleIdTokenRule,
  indianPhoneRule,
  addressRule,
  body('dateOfBirth')
    .optional({ values: 'falsy' })
    .isISO8601()
    .withMessage('Date of birth must be a valid ISO-8601 date')
    .custom((value) => {
      if (new Date(value) > new Date()) {
        throw new Error('Date of birth cannot be in the future');
      }
      return true;
    }),
  body('gender')
    .optional({ values: 'falsy' })
    .isIn(['male', 'female', 'other'])
    .withMessage('Gender must be one of: male, female, other'),
  body('occupation')
    .optional({ values: 'falsy' })
    .isIn(['studying', 'employee'])
    .withMessage('Occupation must be either studying or employee'),
  body('educationDetails')
    .optional({ values: 'null' })
    .isObject()
    .withMessage('educationDetails must be an object'),
  body('educationDetails.institutionName')
    .optional({ values: 'falsy' })
    .isString()
    .trim()
    .isLength({ max: 150 })
    .withMessage('Institution name cannot exceed 150 characters'),
  body('educationDetails.course')
    .optional({ values: 'falsy' })
    .isString()
    .trim()
    .isLength({ max: 100 })
    .withMessage('Course cannot exceed 100 characters'),
  body('educationDetails.yearOfStudy')
    .optional({ values: 'falsy' })
    .isString()
    .trim()
    .isLength({ max: 50 })
    .withMessage('Year of study cannot exceed 50 characters'),
  body('employmentDetails')
    .optional({ values: 'null' })
    .isObject()
    .withMessage('employmentDetails must be an object'),
  body('employmentDetails.experience')
    .optional({ values: 'null' })
    .isFloat({ min: 0, max: 70 })
    .withMessage('Experience must be a number between 0 and 70'),
  body('employmentDetails.companyName')
    .optional({ values: 'falsy' })
    .isString()
    .trim()
    .isLength({ max: 150 })
    .withMessage('Company name cannot exceed 150 characters'),
];

const registerOwnerValidation = [
  disallowRoleOverride,
  nameRule,
  emailRule,
  passwordForRegistrationRule,
  optionalGoogleIdTokenRule,
  indianPhoneRule,
  addressRule,
];

const loginValidation = [
  emailRule,
  body('password').notEmpty().withMessage('Password is required'),
];

const googleLoginValidation = [
  disallowRoleOverride,
  body('idToken')
    .isString()
    .withMessage('Google ID token must be a string')
    .trim()
    .notEmpty()
    .withMessage('Google ID token is required'),
  body('requireExisting')
    .optional()
    .isBoolean()
    .withMessage('requireExisting must be a boolean'),
];

const updateProfileValidation = [
  body('role')
    .not()
    .exists()
    .withMessage('Role cannot be modified'),
  body('email')
    .not()
    .exists()
    .withMessage('Email cannot be modified'),
  body('password')
    .not()
    .exists()
    .withMessage('Password cannot be modified through this endpoint'),
  body('name')
    .optional()
    .trim()
    .isLength({ min: 2, max: 100 })
    .withMessage('Name must be between 2 and 100 characters'),
  body('phone')
    .optional()
    .trim()
    .matches(INDIAN_PHONE_REGEX)
    .withMessage('Please provide a valid 10-digit Indian phone number'),
  addressRule,
  body('dateOfBirth')
    .optional({ values: 'null' })
    .isISO8601()
    .withMessage('Date of birth must be a valid ISO-8601 date')
    .custom((value) => {
      if (new Date(value) > new Date()) {
        throw new Error('Date of birth cannot be in the future');
      }
      return true;
    }),
  body('gender')
    .optional({ values: 'falsy' })
    .isIn(['male', 'female', 'other'])
    .withMessage('Gender must be one of: male, female, other'),
  body('occupation')
    .optional({ values: 'falsy' })
    .isIn(['studying', 'employee'])
    .withMessage('Occupation must be either studying or employee'),
  body('educationDetails')
    .optional({ values: 'null' })
    .isObject()
    .withMessage('educationDetails must be an object'),
  body('educationDetails.institutionName')
    .optional({ values: 'falsy' })
    .isString()
    .trim()
    .isLength({ max: 150 })
    .withMessage('Institution name cannot exceed 150 characters'),
  body('educationDetails.course')
    .optional({ values: 'falsy' })
    .isString()
    .trim()
    .isLength({ max: 100 })
    .withMessage('Course cannot exceed 100 characters'),
  body('educationDetails.yearOfStudy')
    .optional({ values: 'falsy' })
    .isString()
    .trim()
    .isLength({ max: 50 })
    .withMessage('Year of study cannot exceed 50 characters'),
  body('employmentDetails')
    .optional({ values: 'null' })
    .isObject()
    .withMessage('employmentDetails must be an object'),
  body('employmentDetails.experience')
    .optional({ values: 'null' })
    .isFloat({ min: 0, max: 70 })
    .withMessage('Experience must be a number between 0 and 70'),
  body('employmentDetails.companyName')
    .optional({ values: 'falsy' })
    .isString()
    .trim()
    .isLength({ max: 150 })
    .withMessage('Company name cannot exceed 150 characters'),
];

module.exports = {
  registerUserValidation,
  registerOwnerValidation,
  loginValidation,
  googleLoginValidation,
  updateProfileValidation,
};

