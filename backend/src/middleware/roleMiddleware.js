const ApiError = require('../utils/ApiError');
const { ROLES } = require('../constants/roles');

/**
 * Restricts route access to users holding one of the permitted roles.
 *
 * @param  {...string} allowedRoles
 */
const authorizeRoles = (...allowedRoles) => {
  return (req, _res, next) => {
    if (!req.user) {
      return next(new ApiError(401, 'Authentication required'));
    }

    if (!allowedRoles.includes(req.user.role)) {
      return next(
        new ApiError(403, 'Access denied: you do not have permission to perform this action')
      );
    }

    return next();
  };
};

const requireUser = authorizeRoles(ROLES.USER);
const requireOwner = authorizeRoles(ROLES.OWNER);

module.exports = {
  authorizeRoles,
  requireUser,
  requireOwner,
};

