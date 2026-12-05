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

const normalizeId = (value) => {
  if (!value) return '';
  if (typeof value === 'string') return value.trim();
  if (value instanceof mongoose.Types.ObjectId) return value.toString();
  if (typeof value === 'object') {
    if (value._id && value._id !== value) return normalizeId(value._id);
    if (value.id && value.id !== value) return normalizeId(value.id);
  }
  return String(value).trim();
};

const toObjectId = (value) => {
  const id = normalizeId(value);
  return mongoose.Types.ObjectId.isValid(id)
    ? new mongoose.Types.ObjectId(id)
    : null;
};

const buildParticipantIds = (...refs) => {
  const seen = new Set();
  const result = [];
  for (const ref of refs) {
    if (Array.isArray(ref)) {
      for (const nested of buildParticipantIds(...ref)) {
        const key = nested.toString();
        if (!seen.has(key)) {
          seen.add(key);
          result.push(nested);
        }
      }
      continue;
    }
    const oid = toObjectId(ref);
    if (!oid) continue;
    const key = oid.toString();
    if (!seen.has(key)) {
      seen.add(key);
      result.push(oid);
    }
  }
  return result;
};

const hasSameParticipantSet = (existing = [], expected = []) => {
  const a = existing.map(normalizeId).filter(Boolean);
  const b = expected.map(normalizeId).filter(Boolean);
  if (a.length !== b.length) return false;
  const aSet = new Set(a);
  return b.every((id) => aSet.has(id));
};

const resolveOtherParticipantId = (conversation, currentUserId) => {
  const uid = normalizeId(currentUserId);
  const userIdStr = normalizeId(conversation.user);
  const ownerIdStr = normalizeId(conversation.owner);

  if (userIdStr && userIdStr === uid && ownerIdStr && ownerIdStr !== uid) {
    return ownerIdStr;
  }
  if (ownerIdStr && ownerIdStr === uid && userIdStr && userIdStr !== uid) {
    return userIdStr;
  }

  for (const participant of conversation.participants || []) {
    const pid = normalizeId(participant);
    if (pid && pid !== uid) {
      return pid;
    }
  }

  if (userIdStr && userIdStr !== uid) return userIdStr;
  if (ownerIdStr && ownerIdStr !== uid) return ownerIdStr;
  return '';
};

const repairConversationParticipants = async (conversation, callerId = '') => {
  if (!conversation) return conversation;

  let userIdStr = normalizeId(conversation.user);
  let ownerIdStr = normalizeId(conversation.owner);
  const existingParticipants = Array.isArray(conversation.participants)
    ? conversation.participants
    : [];
  const existingParticipantStrs = existingParticipants
    .map(normalizeId)
    .filter((id) => mongoose.Types.ObjectId.isValid(id));

  let dirty = false;

  const callerNotInDoc =
    callerId &&
    callerId !== userIdStr &&
    callerId !== ownerIdStr &&
    !existingParticipantStrs.includes(callerId);

  if ((!ownerIdStr || !userIdStr || callerNotInDoc) && conversation.pg) {
    const pgId = toObjectId(conversation.pg);
    if (pgId) {
      const pg = await PG.findById(pgId).select('owner').lean();
      if (pg && pg.owner) {
        const pgOwnerStr = normalizeId(pg.owner);
        if (!ownerIdStr || (callerId && callerId === pgOwnerStr && ownerIdStr !== pgOwnerStr)) {
          conversation.owner = pg.owner;
          ownerIdStr = pgOwnerStr;
          dirty = true;
        }
      }
    }
  }

  if (!userIdStr && existingParticipantStrs.length > 0) {
    const inferredUser = existingParticipantStrs.find((id) => id !== ownerIdStr);
    if (inferredUser) {
      conversation.user = toObjectId(inferredUser) || inferredUser;
      userIdStr = inferredUser;
      dirty = true;
    }
  }

  const repairedParticipants = buildParticipantIds(
    conversation.user,
    conversation.owner,
    existingParticipants
  );

  if (!hasSameParticipantSet(existingParticipants, repairedParticipants)) {
    conversation.participants = repairedParticipants;
    dirty = true;
  }

  if (dirty) {
    if (typeof conversation.save === 'function') {
      await conversation.save();
    } else if (conversation._id) {
      await Conversation.updateOne(
        { _id: conversation._id },
        {
          $set: {
            ...(conversation.user ? { user: conversation.user } : {}),
            ...(conversation.owner ? { owner: conversation.owner } : {}),
            participants: repairedParticipants,
          },
        }
      );
    }
  }

  return conversation;
};

// Supports both Mongoose Query and Document without chaining `.populate()` calls.
const populateConversation = (target) => {
  if (!target) return null;
  return target.populate(CONVERSATION_POPULATE_PATHS);
};

const assertConversationParticipant = async (
  conversationId,
  userId,
  _userRole = null
) => {
  if (!mongoose.Types.ObjectId.isValid(conversationId)) {
    throw new ApiError(400, 'Invalid conversation ID');
  }

  const uid = normalizeId(userId);
  if (!uid || !mongoose.Types.ObjectId.isValid(uid)) {
    throw new ApiError(401, 'Authentication token is required');
  }

  const conversation = await Conversation.findById(conversationId);
  if (!conversation) {
    throw new ApiError(404, 'Conversation not found');
  }

  await repairConversationParticipants(conversation, uid);

  const userIdStr = normalizeId(conversation.user);
  const ownerIdStr = normalizeId(conversation.owner);
  const participantSet = new Set(
    (conversation.participants || []).map(normalizeId).filter(Boolean)
  );

  const isUser = Boolean(userIdStr && userIdStr === uid);
  const isOwner = Boolean(ownerIdStr && ownerIdStr === uid);
  const isParticipant = participantSet.has(uid);

  if (!isUser && !isOwner && !isParticipant) {
    throw new ApiError(403, 'You do not have access to this conversation');
  }

  return {
    conversation,
    isUser,
    isOwner: isOwner || (!isUser && isParticipant),
  };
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

  const authUserId = toObjectId(userId);
  if (!authUserId) {
    throw new ApiError(401, 'Authentication token is required');
  }

  const pg = await PG.findById(pgId).select('_id owner pgName isActive').lean();
  if (!pg || pg.isActive === false || !pg.owner) {
    throw new ApiError(404, 'PG listing not found or unavailable');
  }

  const pgOwnerId = toObjectId(pg.owner);
  if (!pgOwnerId) {
    throw new ApiError(404, 'PG owner not found');
  }

  if (normalizeId(pgOwnerId) === normalizeId(authUserId)) {
    throw new ApiError(403, 'PG owners cannot start a chat with their own listing');
  }

  const expectedParticipants = buildParticipantIds(authUserId, pgOwnerId);

  let conversation = await Conversation.findOne({ pg: pgId, user: authUserId });
  if (!conversation) {
    conversation = await Conversation.findOne({
      pg: pgId,
      participants: { $all: expectedParticipants },
    });
  }

  if (!conversation) {
    try {
      conversation = await Conversation.create({
        pg: pgId,
        user: authUserId,
        owner: pgOwnerId,
        participants: expectedParticipants,
      });
    } catch (error) {
      if (error && error.code === 11000) {
        conversation = await Conversation.findOne({ pg: pgId, user: authUserId });
      } else {
        throw error;
      }
    }
  } else {
    let needsSave = false;
    if (normalizeId(conversation.owner) !== normalizeId(pgOwnerId)) {
      conversation.owner = pgOwnerId;
      needsSave = true;
    }
    const mergedParticipants = buildParticipantIds(
      authUserId,
      pgOwnerId,
      conversation.participants
    );
    if (!hasSameParticipantSet(conversation.participants, mergedParticipants)) {
      conversation.participants = mergedParticipants;
      needsSave = true;
    }
    if (needsSave) {
      await conversation.save();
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
  const uidObj = toObjectId(userId) || userId;
  const uid = normalizeId(userId);
  if (!uid) {
    throw new ApiError(401, 'Authentication token is required');
  }

  const participantFilter = {
    $or: [
      { participants: uidObj },
      { user: uidObj },
      { owner: uidObj },
    ],
  };

  const filter = {
    ...participantFilter,
    ...(pgId ? { pg: toObjectId(pgId) || pgId } : {}),
  };

  const conversations = await populateConversation(
    Conversation.find(filter).sort({ lastMessageAt: -1, updatedAt: -1 })
  );

  // Repair legacy conversations missing `participants` without disturbing populated refs.
  const repairOps = [];
  let totalUnreadCount = 0;
  for (const conv of conversations) {
    const repairedIds = buildParticipantIds(
      conv.user,
      conv.owner,
      conv.participants
    );
    if (!hasSameParticipantSet(conv.participants, repairedIds)) {
      conv.participants = repairedIds;
      repairOps.push(
        Conversation.updateOne(
          { _id: conv._id },
          { $set: { participants: repairedIds } }
        ).catch(() => {})
      );
    }

    const convUserId = normalizeId(conv.user);
    const convOwnerId = normalizeId(conv.owner);
    if (convUserId === uid) {
      totalUnreadCount += conv.userUnreadCount || 0;
    } else if (convOwnerId === uid || userRole === ROLES.OWNER) {
      totalUnreadCount += conv.ownerUnreadCount || 0;
    }
  }

  if (repairOps.length > 0) {
    await Promise.all(repairOps);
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

  const senderIdStr = normalizeId(senderId);
  const senderObjId = toObjectId(senderId) || senderId;
  const recipientIdStr = resolveOtherParticipantId(conversation, senderIdStr);
  const recipientObjId = toObjectId(recipientIdStr);
  if (!recipientObjId) {
    throw new ApiError(400, 'Conversation recipient could not be resolved');
  }

  const recipientViewing = socketService.isUserViewingConversation(
    recipientIdStr,
    conversation._id
  );
  const now = new Date();

  const message = await Message.create({
    conversation: conversation._id,
    pg: conversation.pg,
    sender: senderObjId,
    recipient: recipientObjId,
    text: sanitizedText,
    isRead: recipientViewing,
    ...(recipientViewing ? { readAt: now } : {}),
  });

  const conversationUpdate = recipientViewing
    ? {
        $set: {
          lastMessageText: sanitizedText,
          lastMessageAt: now,
          lastMessageSender: senderObjId,
        },
      }
    : {
        $set: {
          lastMessageText: sanitizedText,
          lastMessageAt: now,
          lastMessageSender: senderObjId,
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
      readerId: recipientIdStr,
      readAt: now.toISOString(),
      updatedCount: 1,
      conversation: updatedConversation ? updatedConversation.toObject() : null,
    };
    socketService.emitToUser(senderIdStr, 'chat:messages_read', readPayload);
  } else {
    try {
      await notificationService.notifyUserOfChatMessage({
        conversation: updatedConversation || conversation,
        message,
        sender: message.sender,
        recipientId: recipientIdStr,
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

  const readerObjId = toObjectId(userId) || userId;
  const readerIdStr = normalizeId(userId);
  const now = new Date();
  const [updateRes, updatedConversation] = await Promise.all([
    Message.updateMany(
      {
        conversation: conversationId,
        recipient: readerObjId,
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
    conversationId: normalizeId(conversationId),
    readerId: readerIdStr,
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
  repairConversationParticipants,
  startOrGetConversation,
  createOrGetConversation: startOrGetConversation,
  listUserConversations,
  getConversationMessages,
  sendMessage,
  markConversationRead,
};
