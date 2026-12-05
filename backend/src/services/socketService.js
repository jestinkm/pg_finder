const jwt = require('jsonwebtoken');
const { Server } = require('socket.io');
const { env } = require('../config/env');
const { ROLES } = require('../constants/roles');
const { checkChatMessageLimit, checkRateLimit } = require('../middleware/rateLimitMiddleware');
const User = require('../models/User');

let ioInstance = null;

const ALLOWED_CHAT_ROLES = new Set([ROLES.USER, ROLES.OWNER]);
const DISALLOWED_SOCKET_IDENTITY_KEYS = [
  'sender',
  'senderId',
  'recipient',
  'recipientId',
  'userId',
  'ownerId',
  'user',
  'owner',
  'participants',
  'pgId',
];

const extractSocketToken = (socket) => {
  const authToken = socket.handshake?.auth?.token;
  if (typeof authToken === 'string' && authToken.trim()) {
    return authToken.trim().replace(/^Bearer\s+/i, '');
  }

  const header = socket.handshake?.headers?.authorization;
  if (typeof header === 'string' && header.startsWith('Bearer ')) {
    return header.slice(7).trim();
  }

  const queryToken = socket.handshake?.query?.token;
  if (typeof queryToken === 'string' && queryToken.trim()) {
    return queryToken.trim();
  }

  return '';
};

const normalizeSocketRefId = (value) => {
  if (!value) return '';
  if (typeof value === 'string') return value.trim();
  if (typeof value === 'object' && value._id && value._id !== value) {
    return normalizeSocketRefId(value._id);
  }
  return value.toString();
};

const userRoom = (userId) => `user:${normalizeSocketRefId(userId)}`;
const conversationRoom = (conversationId) =>
  `conversation:${normalizeSocketRefId(conversationId)}`;

const getIO = () => ioInstance;

const emitToUser = (userId, event, payload) => {
  const uid = normalizeSocketRefId(userId);
  if (!ioInstance || !uid) return;
  ioInstance.to(userRoom(uid)).emit(event, payload);
};

const emitToConversation = (conversationId, event, payload) => {
  const cid = normalizeSocketRefId(conversationId);
  if (!ioInstance || !cid) return;
  ioInstance.to(conversationRoom(cid)).emit(event, payload);
};

/**
 * Returns true if the given user currently has an active socket joined in the
 * specified conversation room (i.e. actively viewing that chat thread).
 */
const isUserViewingConversation = (userId, conversationId) => {
  const targetId = normalizeSocketRefId(userId);
  const cid = normalizeSocketRefId(conversationId);
  if (!ioInstance || !targetId || !cid) return false;
  const room = ioInstance.sockets.adapter.rooms.get(conversationRoom(cid));
  if (!room || room.size === 0) return false;

  for (const socketId of room) {
    const client = ioInstance.sockets.sockets.get(socketId);
    if (client && client.data?.userId === targetId) {
      return true;
    }
  }
  return false;
};

/**
 * Initializes the Socket.IO server on the existing Node HTTP server with JWT
 * authentication, role authorization, rate limiting, and real-time PG chat events.
 */
const initSocketServer = (httpServer) => {
  const chatService = require('./chatService');

  ioInstance = new Server(httpServer, {
    cors: {
      origin: env.corsOrigin,
      credentials: env.corsOrigin !== '*',
    },
  });

  ioInstance.use(async (socket, next) => {
    try {
      const token = extractSocketToken(socket);
      if (!token) {
        return next(new Error('Authentication required'));
      }

      const decoded = jwt.verify(token, env.jwtSecret);
      const user = await User.findById(decoded.sub).select('_id name role');
      if (!user) {
        return next(new Error('Invalid authentication token'));
      }

      if (!ALLOWED_CHAT_ROLES.has(user.role)) {
        return next(new Error('Unauthorized account role for chat'));
      }

      socket.user = user;
      socket.data.userId = user._id.toString();
      socket.data.role = user.role;
      return next();
    } catch (_error) {
      return next(new Error('Invalid or expired authentication token'));
    }
  });

  ioInstance.on('connection', (socket) => {
    const userId = socket.user._id.toString();
    const userRole = socket.user.role;
    socket.join(userRoom(userId));

    socket.on('chat:join', async (payload = {}, ack) => {
      try {
        if (!payload || typeof payload !== 'object' || Array.isArray(payload)) {
          throw new Error('Invalid join payload');
        }
        const conversationId = String(payload.conversationId || '').trim();
        await chatService.assertConversationParticipant(
          conversationId,
          userId,
          userRole
        );
        socket.join(conversationRoom(conversationId));
        if (typeof ack === 'function') {
          ack({ success: true, conversationId });
        }
      } catch (error) {
        if (typeof ack === 'function') {
          ack({
            success: false,
            message: error.message || 'Unable to join conversation',
          });
        }
      }
    });

    socket.on('chat:leave', (payload = {}) => {
      if (!payload || typeof payload !== 'object') return;
      const conversationId = String(payload.conversationId || '').trim();
      if (conversationId) {
        socket.leave(conversationRoom(conversationId));
      }
    });

    socket.on('chat:send_message', async (payload = {}, ack) => {
      try {
        if (!payload || typeof payload !== 'object' || Array.isArray(payload)) {
          throw new Error('Invalid message payload');
        }

        for (const forbiddenKey of DISALLOWED_SOCKET_IDENTITY_KEYS) {
          if (Object.prototype.hasOwnProperty.call(payload, forbiddenKey)) {
            throw new Error(`Client cannot supply ${forbiddenKey}`);
          }
        }

        const rate = checkChatMessageLimit(userId);
        if (!rate.allowed) {
          if (typeof ack === 'function') {
            ack({
              success: false,
              message:
                'You are sending messages too quickly. Please wait a moment.',
              retryAfterSeconds: rate.retryAfterSeconds,
            });
          }
          return;
        }

        const conversationId = String(payload.conversationId || '').trim();
        const text = typeof payload.text === 'string' ? payload.text : '';
        const result = await chatService.sendMessage({
          conversationId,
          senderId: userId,
          senderRole: userRole,
          text,
        });
        if (typeof ack === 'function') {
          ack({ success: true, data: result });
        }
      } catch (error) {
        if (typeof ack === 'function') {
          ack({
            success: false,
            message: error.message || 'Unable to send message',
          });
        }
      }
    });

    socket.on('chat:mark_read', async (payload = {}, ack) => {
      try {
        if (!payload || typeof payload !== 'object' || Array.isArray(payload)) {
          throw new Error('Invalid read-receipt payload');
        }
        const conversationId = String(payload.conversationId || '').trim();
        const result = await chatService.markConversationRead({
          conversationId,
          userId,
          userRole,
        });
        if (typeof ack === 'function') {
          ack({ success: true, data: result });
        }
      } catch (error) {
        if (typeof ack === 'function') {
          ack({
            success: false,
            message: error.message || 'Unable to mark conversation read',
          });
        }
      }
    });

    socket.on('chat:typing', async (payload = {}) => {
      try {
        if (!payload || typeof payload !== 'object') return;
        const rate = checkRateLimit(`chat_typing:${userId}`, {
          windowMs: 10000,
          max: 30,
        });
        if (!rate.allowed) return;

        const conversationId = String(payload.conversationId || '').trim();
        if (!conversationId) return;
        await chatService.assertConversationParticipant(
          conversationId,
          userId,
          userRole
        );
        socket.to(conversationRoom(conversationId)).emit('chat:typing', {
          conversationId,
          userId,
          isTyping: payload.isTyping === true,
        });
      } catch (_error) {}
    });
  });

  return ioInstance;
};

module.exports = {
  initSocketServer,
  getIO,
  emitToUser,
  emitToConversation,
  isUserViewingConversation,
};
