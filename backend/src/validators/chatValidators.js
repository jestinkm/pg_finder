const { body, param, query } = require('express-validator');

/**
 * Strips invisible control characters and HTML tags to prevent script/HTML
 * injection while preserving ordinary user punctuation cleanly.
 */
const sanitizeChatMessageText = (rawValue) => {
  if (typeof rawValue !== 'string') return '';
  return rawValue
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '')
    .replace(/<[^>]*>/g, '')
    .replace(/\r\n/g, '\n')
    .replace(/\n{4,}/g, '\n\n\n')
    .trim();
};

const disallowSpoofedParticipantFields = [
  body('sender').not().exists().withMessage('Client cannot specify sender'),
  body('senderId').not().exists().withMessage('Client cannot specify senderId'),
  body('recipient').not().exists().withMessage('Client cannot specify recipient'),
  body('recipientId').not().exists().withMessage('Client cannot specify recipientId'),
  body('userId').not().exists().withMessage('Client cannot specify userId'),
  body('ownerId').not().exists().withMessage('Client cannot specify ownerId'),
  body('user').not().exists().withMessage('Client cannot specify user'),
  body('owner').not().exists().withMessage('Client cannot specify owner'),
  body('participants')
    .not()
    .exists()
    .withMessage('Client cannot specify participants'),
];

const startConversationValidation = [
  ...disallowSpoofedParticipantFields,
  body('pgId')
    .notEmpty()
    .withMessage('PG listing ID is required')
    .isMongoId()
    .withMessage('Invalid PG listing ID'),
];

const listConversationsQueryValidation = [
  query('pgId')
    .optional({ values: 'falsy' })
    .isMongoId()
    .withMessage('Invalid PG listing ID'),
];

const conversationIdParamValidation = [
  param('conversationId')
    .isMongoId()
    .withMessage('Invalid conversation ID'),
];

const getMessagesValidation = [
  ...conversationIdParamValidation,
  query('page')
    .optional()
    .isInt({ min: 1 })
    .withMessage('Page must be a positive integer')
    .toInt(),
  query('limit')
    .optional()
    .isInt({ min: 1, max: 100 })
    .withMessage('Limit must be between 1 and 100')
    .toInt(),
];

const sendMessageValidation = [
  ...conversationIdParamValidation,
  ...disallowSpoofedParticipantFields,
  body('pgId').not().exists().withMessage('Client cannot specify pgId'),
  body('text')
    .isString()
    .withMessage('Message must be text')
    .customSanitizer(sanitizeChatMessageText)
    .notEmpty()
    .withMessage('Message cannot be empty')
    .isLength({ max: 2000 })
    .withMessage('Message cannot exceed 2000 characters'),
];

module.exports = {
  sanitizeChatMessageText,
  startConversationValidation,
  listConversationsQueryValidation,
  conversationIdParamValidation,
  getMessagesValidation,
  sendMessageValidation,
};
