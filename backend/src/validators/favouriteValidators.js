const { param } = require('express-validator');

const pgIdParamValidation = [
  param('pgId').isMongoId().withMessage('Invalid PG listing ID'),
];

module.exports = {
  pgIdParamValidation,
};

