const ApiResponse = require('../utils/ApiResponse');
const chatService = require('../services/chatService');

/**
 * POST /api/chat/conversations
 * Starts or returns an existing conversation between an authenticated user and
 * the owner of the given PG listing.
 */
const startConversation = async (req, res) => {
  const conversation = await chatService.startOrGetConversation({
    pgId: req.body.pgId,
    userId: req.user._id,
    userRole: req.user.role,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Conversation ready',
    data: { conversation },
  });
};

/**
 * GET /api/chat/conversations
 * Returns conversations for the authenticated user or PG owner.
 */
const listConversations = async (req, res) => {
  const result = await chatService.listUserConversations(req.user._id, {
    pgId: req.query.pgId,
    userRole: req.user.role,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Conversations fetched successfully',
    data: result,
  });
};

/**
 * GET /api/chat/conversations/:conversationId/messages
 * Returns message history for an authorized conversation participant.
 */
const getMessages = async (req, res) => {
  const result = await chatService.getConversationMessages({
    conversationId: req.params.conversationId,
    userId: req.user._id,
    userRole: req.user.role,
    page: req.query.page,
    limit: req.query.limit,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Messages fetched successfully',
    data: result,
  });
};

/**
 * POST /api/chat/conversations/:conversationId/messages
 * Sends a text message in the conversation and triggers real-time broadcast + FCM.
 */
const sendMessage = async (req, res) => {
  const result = await chatService.sendMessage({
    conversationId: req.params.conversationId,
    senderId: req.user._id,
    senderRole: req.user.role,
    text: req.body.text,
  });

  return ApiResponse.ok(res, {
    statusCode: 201,
    message: 'Message sent successfully',
    data: result,
  });
};

/**
 * PATCH /api/chat/conversations/:conversationId/read
 * Marks unread messages addressed to the authenticated participant as read.
 */
const markAsRead = async (req, res) => {
  const result = await chatService.markConversationRead({
    conversationId: req.params.conversationId,
    userId: req.user._id,
    userRole: req.user.role,
  });

  return ApiResponse.ok(res, {
    statusCode: 200,
    message: 'Conversation marked as read',
    data: result,
  });
};

module.exports = {
  startConversation,
  listConversations,
  getMessages,
  sendMessage,
  markAsRead,
};
