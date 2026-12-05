import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../models/chat_model.dart';
import '../services/chat_service.dart';
import '../services/chat_socket_service.dart';

/// Holds real-time Socket.IO connection, conversation threads, message history,
/// typing indicators, and unread counts for both users and PG owners.
class ChatProvider extends ChangeNotifier {
  ChatProvider({
    required ChatService chatService,
    ChatSocketService? socketService,
  })  : _chatService = chatService,
        _socketService = socketService ?? ChatSocketService();

  final ChatService _chatService;
  final ChatSocketService _socketService;

  String? _activeUserId;
  String? _activeConversationId;
  bool _isSocketConnected = false;
  bool _isLoadingConversations = false;
  bool _isStartingConversation = false;
  bool _isLoadingMessages = false;
  bool _isLoadingEarlier = false;
  bool _isSendingMessage = false;

  List<ConversationModel> _conversations = <ConversationModel>[];
  final Map<String, List<ChatMessageModel>> _messagesByConversation =
      <String, List<ChatMessageModel>>{};
  final Map<String, ChatPagination> _paginationByConversation =
      <String, ChatPagination>{};
  final Map<String, bool> _typingByConversation = <String, bool>{};

  String? _conversationsError;
  String? _messagesError;
  String? _actionError;

  String? get activeConversationId => _activeConversationId;
  bool get isSocketConnected => _isSocketConnected;
  bool get isLoadingConversations => _isLoadingConversations;
  bool get isStartingConversation => _isStartingConversation;
  bool get isLoadingMessages => _isLoadingMessages;
  bool get isLoadingEarlier => _isLoadingEarlier;
  bool get isSendingMessage => _isSendingMessage;

  bool hasMoreMessages(String conversationId) =>
      _paginationByConversation[conversationId]?.hasMore ?? false;

  List<ConversationModel> get conversations =>
      List<ConversationModel>.unmodifiable(_conversations);

  String? get conversationsError => _conversationsError;
  String? get messagesError => _messagesError;
  String? get actionError => _actionError;

  int get totalUnreadCount {
    final String uid = _activeUserId ?? '';
    if (uid.isEmpty) return 0;
    int sum = 0;
    for (final ConversationModel conv in _conversations) {
      sum += conv.unreadCountFor(uid);
    }
    return sum;
  }

  List<ChatMessageModel> messagesFor(String conversationId) =>
      List<ChatMessageModel>.unmodifiable(
        _messagesByConversation[conversationId] ?? const <ChatMessageModel>[],
      );

  bool isOtherTyping(String conversationId) =>
      _typingByConversation[conversationId] == true;

  ConversationModel? conversationById(String conversationId) {
    for (final ConversationModel conv in _conversations) {
      if (conv.id == conversationId) return conv;
    }
    return null;
  }

  Future<void> initForUser({
    required String userId,
    required Future<String?> Function() tokenProvider,
    bool enableSocket = true,
  }) async {
    if (_activeUserId == userId) return;
    _activeUserId = userId;

    await loadConversations();
    if (!enableSocket) return;

    try {
      final String? token = await tokenProvider();
      if (token != null && token.trim().isNotEmpty && _activeUserId == userId) {
        _socketService.connect(
          token: token.trim(),
          onNewMessage: _handleIncomingNewMessage,
          onMessagesRead: _handleIncomingMessagesRead,
          onTyping: _handleIncomingTyping,
          onConnectionChanged: (bool connected) {
            final bool wasDisconnected = !_isSocketConnected;
            _isSocketConnected = connected;
            if (connected) {
              if (_activeConversationId != null) {
                _socketService.joinConversation(_activeConversationId!);
                if (wasDisconnected) {
                  unawaited(openConversation(_activeConversationId!));
                }
              }
              if (wasDisconnected && !_isLoadingConversations) {
                unawaited(loadConversations());
              }
            }
            notifyListeners();
          },
        );
      }
    } catch (_) {}
  }

  Future<void> loadConversations({String? pgId}) async {
    _isLoadingConversations = true;
    _conversationsError = null;
    notifyListeners();

    try {
      final ConversationListResult result =
          await _chatService.listConversations(pgId: pgId);
      _conversations = result.conversations;
    } on ApiException catch (error) {
      _conversationsError = error.message;
    } catch (_) {
      _conversationsError = 'Unable to load conversations. Check connection.';
    } finally {
      _isLoadingConversations = false;
      notifyListeners();
    }
  }

  Future<ConversationModel?> startOrOpenConversationForPg(String pgId) async {
    if (_isStartingConversation) return null;

    _isStartingConversation = true;
    _actionError = null;
    notifyListeners();

    try {
      final ConversationModel conv =
          await _chatService.startOrGetConversation(pgId);
      _upsertConversation(conv);
      return conv;
    } on ApiException catch (error) {
      _actionError = error.message;
      return null;
    } catch (_) {
      _actionError = 'Unable to open chat right now. Please try again.';
      return null;
    } finally {
      _isStartingConversation = false;
      notifyListeners();
    }
  }

  Future<void> openConversation(String conversationId) async {
    final String cleanId = conversationId.trim();
    if (cleanId.isEmpty) {
      _messagesError = 'Invalid conversation ID.';
      notifyListeners();
      return;
    }

    _activeConversationId = cleanId;
    _messagesError = null;
    _socketService.joinConversation(cleanId);

    _isLoadingMessages = true;
    notifyListeners();

    try {
      final ConversationMessagesResult res =
          await _chatService.getMessages(cleanId);
      _messagesByConversation[cleanId] = res.messages;
      if (res.pagination != null) {
        _paginationByConversation[cleanId] = res.pagination!;
      }
      if (res.conversation != null) {
        _upsertConversation(res.conversation!);
      }
    } on ApiException catch (error) {
      _messagesError = error.message;
    } catch (_) {
      _messagesError = 'Unable to load messages. Check your connection.';
    } finally {
      _isLoadingMessages = false;
      notifyListeners();
    }
  }

  Future<void> loadEarlierMessages(String conversationId) async {
    final ChatPagination? currentPagination =
        _paginationByConversation[conversationId];
    if (_isLoadingEarlier ||
        _isLoadingMessages ||
        currentPagination == null ||
        !currentPagination.hasMore) {
      return;
    }

    _isLoadingEarlier = true;
    notifyListeners();

    try {
      final ConversationMessagesResult res = await _chatService.getMessages(
        conversationId,
        page: currentPagination.page + 1,
        limit: currentPagination.limit,
      );
      if (res.pagination != null) {
        _paginationByConversation[conversationId] = res.pagination!;
      }
      final List<ChatMessageModel> existing =
          _messagesByConversation[conversationId] ?? const <ChatMessageModel>[];
      final Set<String> existingIds =
          existing.map((ChatMessageModel m) => m.id).toSet();
      final List<ChatMessageModel> older = res.messages
          .where((ChatMessageModel m) => !existingIds.contains(m.id))
          .toList();
      if (older.isNotEmpty) {
        _messagesByConversation[conversationId] = <ChatMessageModel>[
          ...older,
          ...existing,
        ];
      }
    } catch (_) {
      // Keep loaded messages intact if older page fetch fails temporarily.
    } finally {
      _isLoadingEarlier = false;
      notifyListeners();
    }
  }

  void closeActiveConversation(String conversationId) {
    if (_activeConversationId == conversationId) {
      _activeConversationId = null;
    }
    _typingByConversation.remove(conversationId);
    _socketService.emitTyping(conversationId, false);
    _socketService.leaveConversation(conversationId);
  }

  void setTyping(String conversationId, bool isTyping) {
    _socketService.emitTyping(conversationId, isTyping);
  }

  Future<bool> sendMessage({
    required String conversationId,
    required String text,
  }) async {
    final String cleanId = conversationId.trim();
    final String trimmed = text.trim();
    if (cleanId.isEmpty || trimmed.isEmpty || _isSendingMessage) return false;

    _isSendingMessage = true;
    _actionError = null;
    notifyListeners();

    try {
      // Attempt real-time Socket.IO ack first when connected, falling back to
      // REST POST so sending remains resilient if WebSocket is reconnecting.
      if (_isSocketConnected) {
        final Map<String, dynamic>? ack = await _socketService.emitSendMessage(
          conversationId: cleanId,
          text: trimmed,
        );
        if (ack != null) {
          if (ack['success'] == true && ack['data'] is Map) {
            final Map<String, dynamic> data =
                Map<String, dynamic>.from(ack['data'] as Map);
            _applySentResultData(cleanId, data);
            return true;
          }
          if (ack['success'] == false) {
            _actionError =
                ack['message']?.toString() ?? 'Unable to send message.';
            return false;
          }
        }
      }

      final SendMessageResult res = await _chatService.sendMessage(
        conversationId: cleanId,
        text: trimmed,
      );
      if (res.message != null) {
        _appendUniqueMessage(cleanId, res.message!);
      }
      if (res.conversation != null) {
        _upsertConversation(res.conversation!);
      }
      return true;
    } on ApiException catch (error) {
      _actionError = error.message;
      return false;
    } catch (_) {
      _actionError = 'Message could not be sent. Please check your connection.';
      return false;
    } finally {
      _isSendingMessage = false;
      notifyListeners();
    }
  }

  void _applySentResultData(String conversationId, Map<String, dynamic> data) {
    if (data['message'] is Map) {
      final ChatMessageModel msg = ChatMessageModel.fromJson(
        Map<String, dynamic>.from(data['message'] as Map),
      );
      _appendUniqueMessage(conversationId, msg);
    }
    if (data['conversation'] is Map) {
      final ConversationModel conv = ConversationModel.fromJson(
        Map<String, dynamic>.from(data['conversation'] as Map),
      );
      _upsertConversation(conv);
    }
  }

  void _handleIncomingNewMessage(Map<String, dynamic> payload) {
    final String convId = (payload['conversationId'] ?? '').toString();
    if (convId.isEmpty) return;

    if (payload['message'] is Map) {
      final ChatMessageModel msg = ChatMessageModel.fromJson(
        Map<String, dynamic>.from(payload['message'] as Map),
      );
      _appendUniqueMessage(convId, msg);

      if (_activeConversationId == convId &&
          msg.sender.id != _activeUserId &&
          _activeUserId != null) {
        if (_isSocketConnected) {
          _socketService.emitMarkRead(convId);
        } else {
          unawaited(_chatService.markConversationRead(convId).catchError((_) {}));
        }
      }
    }

    if (payload['conversation'] is Map) {
      final ConversationModel conv = ConversationModel.fromJson(
        Map<String, dynamic>.from(payload['conversation'] as Map),
      );
      _upsertConversation(conv);
    }

    _typingByConversation[convId] = false;
    notifyListeners();
  }

  void _handleIncomingMessagesRead(Map<String, dynamic> payload) {
    final String convId = (payload['conversationId'] ?? '').toString();
    final String readerId = (payload['readerId'] ?? '').toString();
    if (convId.isEmpty) return;

    final DateTime? readAt = payload['readAt'] is String
        ? DateTime.tryParse(payload['readAt'] as String)
        : DateTime.now();

    final List<ChatMessageModel>? existing = _messagesByConversation[convId];
    if (existing != null) {
      _messagesByConversation[convId] = existing.map((ChatMessageModel msg) {
        if (msg.recipientId == readerId && !msg.isRead) {
          return msg.copyWith(isRead: true, readAt: readAt);
        }
        return msg;
      }).toList();
    }

    if (payload['conversation'] is Map) {
      final ConversationModel conv = ConversationModel.fromJson(
        Map<String, dynamic>.from(payload['conversation'] as Map),
      );
      _upsertConversation(conv);
    }

    notifyListeners();
  }

  void _handleIncomingTyping(Map<String, dynamic> payload) {
    final String convId = (payload['conversationId'] ?? '').toString();
    final String senderId = (payload['userId'] ?? '').toString();
    if (convId.isEmpty || senderId == _activeUserId) return;

    _typingByConversation[convId] = payload['isTyping'] == true;
    notifyListeners();
  }

  void _appendUniqueMessage(String conversationId, ChatMessageModel message) {
    final List<ChatMessageModel> current =
        List<ChatMessageModel>.from(_messagesByConversation[conversationId] ??
            const <ChatMessageModel>[]);
    final int idx =
        current.indexWhere((ChatMessageModel m) => m.id == message.id);
    if (idx >= 0) {
      current[idx] = message;
    } else {
      current.add(message);
    }
    _messagesByConversation[conversationId] = current;
  }

  void _upsertConversation(ConversationModel conv) {
    final List<ConversationModel> next = List<ConversationModel>.from(
      _conversations,
    );
    next.removeWhere((ConversationModel item) => item.id == conv.id);
    next.insert(0, conv);
    next.sort((ConversationModel a, ConversationModel b) {
      final DateTime? ta = a.lastMessageAt ?? a.updatedAt;
      final DateTime? tb = b.lastMessageAt ?? b.updatedAt;
      if (ta == null && tb == null) return 0;
      if (ta == null) return 1;
      if (tb == null) return -1;
      return tb.compareTo(ta);
    });
    _conversations = next;
  }

  void reset() {
    _socketService.disconnect();
    _activeUserId = null;
    _activeConversationId = null;
    _isSocketConnected = false;
    _isLoadingConversations = false;
    _isStartingConversation = false;
    _isLoadingMessages = false;
    _isLoadingEarlier = false;
    _isSendingMessage = false;
    _conversations = <ConversationModel>[];
    _messagesByConversation.clear();
    _paginationByConversation.clear();
    _typingByConversation.clear();
    _conversationsError = null;
    _messagesError = null;
    _actionError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _socketService.disconnect();
    super.dispose();
  }
}
