const mongoose = require('mongoose');
const { ROLES } = require('../constants/roles');
const Conversation = require('../models/Conversation');
const Message = require('../models/Message');
const PG = require('../models/PG');
const ApiError = require('../utils/ApiError');
const { sanitizeChatMessageText } = require('../validators/chatValidators');
const notificationService = require('./notificationService');
const socketService = require('./socketService');

// Restrict populated chat fields to public non-PII attributes (no phone numbers,
// contact fields, or personal email addresses exposed over chat endpoints).
const PG_PUBLIC_FIELDS = 'pgName address rent photos roomType genderType isActive';
const USER_PUBLIC_FIELDS = 'name role profilePicture';

const CONVERSATION_POPULATE_PATHS = [
  { path: 'pg', select: PG_PUBLIC_FIELDS },
  { path: 'user', select: USER_PUBLIC_FIELDS },
  { path: 'owner', select: USER_PUBLIC_FIELDS },
];

// Supports both Mongoose Query and Document without chaining `.populate()` calls.
const populateConversation = (target) => {
  if (!target) return null;
  return target.populate(CONVERSATION_POPULATE_PATHS);
};

const assertConversationParticipant = async (
  conversationId,
  userId,
  userRole = null
) => {
  if (!mongoose.Types.ObjectId.isValid(conversationId)) {
    throw new ApiError(400, 'Invalid conversation ID');
  }

  const conversation = await Conversation.findById(conversationId);
  if (!conversation) {
    throw new ApiError(404, 'Conversation not found');
  }

  const uid = userId.toString();
  const isUser = conversation.user.toString() === uid;
  const isOwner = conversation.owner.toString() === uid;

  if (userRole === ROLES.USER && !isUser) {
    throw new ApiError(403, 'You do not have access to this conversation');
  }
  if (userRole === ROLES.OWNER && !isOwner) {
    throw new ApiError(403, 'You do not have access to this conversation');
  }
  if (!isUser && !isOwner) {
    throw new ApiError(403, 'You do not have access to this conversation');
  }

  return { conversation, isUser, isOwner };
};

/**
 * Starts or retrieves the conversation thread between an authenticated user
 * and the owner of the specified PG listing.
 */
const startOrGetConversation = async ({
  pgId,
  userId,
  userRole = ROLES.USER,
}) => {
  if (userRole !== ROLES.USER) {
    throw new ApiError(403, 'Only user accounts can start a PG enquiry chat');
  }
  if (!mongoose.Types.ObjectId.isValid(pgId)) {
    throw new ApiError(400, 'Invalid PG listing ID');
  }

  const pg = await PG.findById(pgId).select('_id owner pgName isActive').lean();
  if (!pg || pg.isActive === false || !pg.owner) {
    throw new ApiError(404, 'PG listing not found or unavailable');
  }

  if (pg.owner.toString() === userId.toString()) {
    throw new ApiError(403, 'PG owners cannot start a chat with their own listing');
  }

  let conversation = await Conversation.findOne({ pg: pgId, user: userId });
  if (!conversation) {
    try {
      conversation = await Conversation.create({
        pg: pgId,
        user: userId,
        owner: pg.owner,
      });
    } catch (error) {
      if (error && error.code === 11000) {
        conversation = await Conversation.findOne({ pg: pgId, user: userId });
      } else {
        throw error;
      }
    }
  }

  if (!conversation) {
    throw new ApiError(404, 'Conversation not found');
  }

  await populateConversation(conversation);
  return conversation;
};

/**
 * Lists conversations involving the authenticated user or PG owner, along with
 * total unread count for the caller.
 */
const listUserConversations = async (
  userId,
  { pgId, userRole = null } = {}
) => {
  const roleScopedParticipantFilter =
    userRole === ROLES.USER
      ? { user: userId }
      : userRole === ROLES.OWNER
        ? { owner: userId }
        : { $or: [{ user: userId }, { owner: userId }] };

  const filter = {
    ...roleScopedParticipantFilter,
    ...(pgId ? { pg: pgId } : {}),
  };

  const conversations = await populateConversation(
    Conversation.find(filter).sort({ lastMessageAt: -1, updatedAt: -1 })
  );

  const uid = userId.toString();
  let totalUnreadCount = 0;
  for (const conv of conversations) {
    const convUserId = (conv.user?._id || conv.user || '').toString();
    totalUnreadCount +=
      convUserId === uid
        ? conv.userUnreadCount || 0
        : conv.ownerUnreadCount || 0;
  }

  return {
    conversations,
    totalUnreadCount,
  };
};

/**
 * Retrieves paginated message history for an authorized participant and marks
 * incoming messages read automatically.
 */
const getConversationMessages = async ({
  conversationId,
  userId,
  userRole = null,
  page = 1,
  limit = 40,
}) => {
  const { conversation } = await assertConversationParticipant(
    conversationId,
    userId,
    userRole
  );

  const readResult = await markConversationRead({
    conversationId,
    userId,
    userRole,
  });

  const safePage = Number.isInteger(page) && page >= 1 ? page : 1;
  const safeLimit =
    Number.isInteger(limit) && limit >= 1 && limit <= 100 ? limit : 40;
  const skip = (safePage - 1) * safeLimit;

  const [messagesDesc, total] = await Promise.all([
    Message.find({ conversation: conversationId })
      .populate('sender', USER_PUBLIC_FIELDS)
      .sort({ createdAt: -1 })
      .skip(skip)
      .limit(safeLimit),
    Message.countDocuments({ conversation: conversationId }),
  ]);

  const messages = messagesDesc.reverse();

  return {
    conversation: readResult.conversation || conversation,
    messages,
    pagination: {
      total,
      page: safePage,
      limit: safeLimit,
      totalPages: Math.max(1, Math.ceil(total / safeLimit)),
    },
  };
};

/**
 * Sends a sanitized text message inside an existing conversation, updates
 * unread counts, broadcasts real-time Socket.IO events, and sends FCM push
 * notifications when the recipient is not actively viewing that conversation.
 */
const sendMessage = async ({
  conversationId,
  senderId,
  senderRole = null,
  text,
}) => {
  const sanitizedText = sanitizeChatMessageText(text);
  if (!sanitizedText) {
    throw new ApiError(400, 'Message cannot be empty');
  }
  if (sanitizedText.length > 2000) {
    throw new ApiError(400, 'Message cannot exceed 2000 characters');
  }

  const { conversation, isUser } = await assertConversationParticipant(
    conversationId,
    senderId,
    senderRole
  );

  const recipientId = isUser ? conversation.owner : conversation.user;
  const recipientViewing = socketService.isUserViewingConversation(
    recipientId,
    conversation._id
  );
  const now = new Date();

  const message = await Message.create({
    conversation: conversation._id,
    pg: conversation.pg,
    sender: senderId,
    recipient: recipientId,
    text: sanitizedText,
    isRead: recipientViewing,
    ...(recipientViewing ? { readAt: now } : {}),
  });

  const conversationUpdate = recipientViewing
    ? {
        $set: {
          lastMessageText: sanitizedText,
          lastMessageAt: now,
          lastMessageSender: senderId,
        },
      }
    : {
        $set: {
          lastMessageText: sanitizedText,
          lastMessageAt: now,
          lastMessageSender: senderId,
        },
        $inc: isUser ? { ownerUnreadCount: 1 } : { userUnreadCount: 1 },
      };

  const updatedConversation = await populateConversation(
    Conversation.findByIdAndUpdate(conversation._id, conversationUpdate, {
      returnDocument: 'after',
    })
  );

  await message.populate('sender', USER_PUBLIC_FIELDS);

  const eventPayload = {
    conversationId: conversation._id.toString(),
    message: message.toObject(),
    conversation: updatedConversation ? updatedConversation.toObject() : null,
  };

  socketService.emitToConversation(
    conversation._id,
    'chat:new_message',
    eventPayload
  );
  socketService.emitToUser(
    conversation.user,
    'chat:new_message',
    eventPayload
  );
  socketService.emitToUser(
    conversation.owner,
    'chat:new_message',
    eventPayload
  );

  if (recipientViewing) {
    const readPayload = {
      conversationId: conversation._id.toString(),
      readerId: recipientId.toString(),
      readAt: now.toISOString(),
      updatedCount: 1,
      conversation: updatedConversation ? updatedConversation.toObject() : null,
    };
    socketService.emitToUser(senderId, 'chat:messages_read', readPayload);
  } else {
    try {
      await notificationService.notifyUserOfChatMessage({
        conversation: updatedConversation || conversation,
        message,
        sender: message.sender,
        recipientId,
        pg: updatedConversation?.pg,
      });
    } catch (error) {
      console.error(
        '[Notifications] Failed to notify recipient of chat message:',
        error.message
      );
    }
  }

  return {
    message,
    conversation: updatedConversation,
  };
};

/**
 * Marks all unread messages addressed to [userId] in [conversationId] as read
 * and emits real-time read receipts.
 */
const markConversationRead = async ({
  conversationId,
  userId,
  userRole = null,
}) => {
  const { conversation, isUser } = await assertConversationParticipant(
    conversationId,
    userId,
    userRole
  );

  const now = new Date();
  const [updateRes, updatedConversation] = await Promise.all([
    Message.updateMany(
      {
        conversation: conversationId,
        recipient: userId,
        isRead: false,
      },
      {
        $set: {
          isRead: true,
          readAt: now,
        },
      }
    ),
    populateConversation(
      Conversation.findByIdAndUpdate(
        conversationId,
        {
          $set: isUser ? { userUnreadCount: 0 } : { ownerUnreadCount: 0 },
        },
        { returnDocument: 'after' }
      )
    ),
  ]);

  const readPayload = {
    conversationId: conversationId.toString(),
    readerId: userId.toString(),
    readAt: now.toISOString(),
    updatedCount: updateRes.modifiedCount || 0,
    conversation: updatedConversation ? updatedConversation.toObject() : null,
  };

  socketService.emitToConversation(
    conversationId,
    'chat:messages_read',
    readPayload
  );
  socketService.emitToUser(conversation.user, 'chat:messages_read', readPayload);
  socketService.emitToUser(
    conversation.owner,
    'chat:messages_read',
    readPayload
  );

  return readPayload;
};

module.exports = {
  assertConversationParticipant,
  startOrGetConversation,
  listUserConversations,
  getConversationMessages,
  sendMessage,
  markConversationRead,
};
