import 'package:dio/dio.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../models/chat_model.dart';

/// REST API client wrapper for PG Finder real-time chat conversations & history.
class ChatService {
  ChatService(this._apiClient);

  final ApiClient _apiClient;

  Future<ConversationModel> startOrGetConversation(String pgId) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.chatConversations,
      data: <String, dynamic>{'pgId': pgId},
    );

    final Map<String, dynamic> data = _extractData(response.data);
    final dynamic rawConv = data['conversation'];
    if (rawConv is Map<String, dynamic>) {
      return ConversationModel.fromJson(rawConv);
    }
    throw const ApiException(message: 'Unexpected conversation response');
  }

  Future<ConversationListResult> listConversations({String? pgId}) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.chatConversations,
      queryParameters: pgId != null && pgId.isNotEmpty
          ? <String, dynamic>{'pgId': pgId}
          : null,
    );

    final Map<String, dynamic> data = _extractData(response.data);
    final dynamic rawList = data['conversations'];
    final List<ConversationModel> conversations = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(ConversationModel.fromJson)
            .toList()
        : <ConversationModel>[];

    final int totalUnreadCount =
        (data['totalUnreadCount'] as num?)?.toInt() ?? 0;

    return ConversationListResult(
      conversations: conversations,
      totalUnreadCount: totalUnreadCount,
    );
  }

  Future<ConversationMessagesResult> getMessages(
    String conversationId, {
    int page = 1,
    int limit = 40,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.chatMessages(conversationId),
      queryParameters: <String, dynamic>{
        'page': page,
        'limit': limit,
      },
    );

    final Map<String, dynamic> data = _extractData(response.data);
    final dynamic rawMessages = data['messages'];
    final List<ChatMessageModel> messages = rawMessages is List
        ? rawMessages
            .whereType<Map<String, dynamic>>()
            .map(ChatMessageModel.fromJson)
            .toList()
        : <ChatMessageModel>[];

    final ConversationModel? conv = data['conversation'] is Map<String, dynamic>
        ? ConversationModel.fromJson(
            data['conversation'] as Map<String, dynamic>,
          )
        : null;

    final ChatPagination? pagination =
        data['pagination'] is Map<String, dynamic>
            ? ChatPagination.fromJson(
                data['pagination'] as Map<String, dynamic>,
              )
            : null;

    return ConversationMessagesResult(
      conversation: conv,
      messages: messages,
      pagination: pagination,
    );
  }

  Future<SendMessageResult> sendMessage({
    required String conversationId,
    required String text,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.chatMessages(conversationId),
      data: <String, dynamic>{'text': text.trim()},
    );

    final Map<String, dynamic> data = _extractData(response.data);
    final ChatMessageModel? message = data['message'] is Map<String, dynamic>
        ? ChatMessageModel.fromJson(data['message'] as Map<String, dynamic>)
        : null;
    final ConversationModel? conv = data['conversation'] is Map<String, dynamic>
        ? ConversationModel.fromJson(
            data['conversation'] as Map<String, dynamic>,
          )
        : null;

    return SendMessageResult(message: message, conversation: conv);
  }

  Future<void> markConversationRead(String conversationId) async {
    await _apiClient.patch<Map<String, dynamic>>(
      ApiEndpoints.chatMarkRead(conversationId),
    );
  }

  Map<String, dynamic> _extractData(Map<String, dynamic>? body) {
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw const ApiException(message: 'Unexpected response format from server');
  }
}
