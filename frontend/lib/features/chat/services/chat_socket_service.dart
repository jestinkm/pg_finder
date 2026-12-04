import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../core/config/app_config.dart';

/// Wraps Socket.IO client lifecycle and real-time PG chat events without
/// hardcoding backend URLs.
class ChatSocketService {
  io.Socket? _socket;
  bool _isConnected = false;

  bool get isConnected => _isConnected;

  void connect({
    required String token,
    required void Function(Map<String, dynamic> data) onNewMessage,
    required void Function(Map<String, dynamic> data) onMessagesRead,
    required void Function(Map<String, dynamic> data) onTyping,
    required void Function(bool connected) onConnectionChanged,
  }) {
    disconnect();

    final io.Socket socket = io.io(
      AppConfig.serverOrigin,
      io.OptionBuilder()
          .setTransports(<String>['websocket', 'polling'])
          .setAuth(<String, dynamic>{'token': token})
          .enableReconnection()
          .setReconnectionAttempts(10)
          .setReconnectionDelay(1500)
          .disableAutoConnect()
          .build(),
    );

    socket.onConnect((_) {
      _isConnected = true;
      onConnectionChanged(true);
    });

    socket.onDisconnect((_) {
      _isConnected = false;
      onConnectionChanged(false);
    });

    socket.onConnectError((_) {
      _isConnected = false;
      onConnectionChanged(false);
    });

    socket.on('chat:new_message', (dynamic payload) {
      if (payload is Map) {
        onNewMessage(Map<String, dynamic>.from(payload));
      }
    });

    socket.on('chat:messages_read', (dynamic payload) {
      if (payload is Map) {
        onMessagesRead(Map<String, dynamic>.from(payload));
      }
    });

    socket.on('chat:typing', (dynamic payload) {
      if (payload is Map) {
        onTyping(Map<String, dynamic>.from(payload));
      }
    });

    _socket = socket;
    socket.connect();
  }

  void joinConversation(String conversationId) {
    final io.Socket? socket = _socket;
    if (socket == null || !_isConnected) return;
    socket.emit('chat:join', <String, dynamic>{
      'conversationId': conversationId,
    });
  }

  void leaveConversation(String conversationId) {
    final io.Socket? socket = _socket;
    if (socket == null) return;
    socket.emit('chat:leave', <String, dynamic>{
      'conversationId': conversationId,
    });
  }

  void emitTyping(String conversationId, bool isTyping) {
    final io.Socket? socket = _socket;
    if (socket == null || !_isConnected) return;
    socket.emit('chat:typing', <String, dynamic>{
      'conversationId': conversationId,
      'isTyping': isTyping,
    });
  }

  void emitMarkRead(String conversationId) {
    final io.Socket? socket = _socket;
    if (socket == null || !_isConnected) return;
    socket.emit('chat:mark_read', <String, dynamic>{
      'conversationId': conversationId,
    });
  }

  Future<Map<String, dynamic>?> emitSendMessage({
    required String conversationId,
    required String text,
  }) async {
    final io.Socket? socket = _socket;
    if (socket == null || !_isConnected) return null;

    final Completer<Map<String, dynamic>?> completer =
        Completer<Map<String, dynamic>?>();

    socket.emitWithAck(
      'chat:send_message',
      <String, dynamic>{
        'conversationId': conversationId,
        'text': text,
      },
      ack: (dynamic response) {
        if (completer.isCompleted) return;
        if (response is Map) {
          completer.complete(Map<String, dynamic>.from(response));
        } else {
          completer.complete(null);
        }
      },
    );

    return completer.future.timeout(
      const Duration(seconds: 4),
      onTimeout: () => null,
    );
  }

  void disconnect() {
    _isConnected = false;
    final io.Socket? existing = _socket;
    _socket = null;
    if (existing != null) {
      existing.dispose();
    }
  }
}
