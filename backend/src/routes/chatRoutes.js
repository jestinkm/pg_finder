const express = require('express');
const chatController = require('../controllers/chatController');
const authenticate = require('../middleware/authMiddleware');
const { ROLES } = require('../constants/roles');
const { authorizeRoles, requireUser } = require('../middleware/roleMiddleware');
const {
  chatConversationLimiter,
  chatMessageLimiter,
} = require('../middleware/rateLimitMiddleware');
const validateRequest = require('../middleware/validateRequest');
const {
  startConversationValidation,
  listConversationsQueryValidation,
  conversationIdParamValidation,
  getMessagesValidation,
  sendMessageValidation,
} = require('../validators/chatValidators');

const router = express.Router();

router.use(authenticate, authorizeRoles(ROLES.USER, ROLES.OWNER));

router.post(
  '/conversations',
  requireUser,
  chatConversationLimiter,
  startConversationValidation,
  validateRequest,
  chatController.startConversation
);

router.get(
  '/conversations',
  listConversationsQueryValidation,
  validateRequest,
  chatController.listConversations
);

router.get(
  '/conversations/:conversationId/messages',
  getMessagesValidation,
  validateRequest,
  chatController.getMessages
);

router.post(
  '/conversations/:conversationId/messages',
  chatMessageLimiter,
  sendMessageValidation,
  validateRequest,
  chatController.sendMessage
);

router.patch(
  '/conversations/:conversationId/read',
  conversationIdParamValidation,
  validateRequest,
  chatController.markAsRead
);

module.exports = router;
