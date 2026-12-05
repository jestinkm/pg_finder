import 'package:equatable/equatable.dart';

import '../../../core/config/app_config.dart';
import '../../pg_listings/models/pg_model.dart';

class ChatPgSummary extends Equatable {
  const ChatPgSummary({
    required this.id,
    required this.pgName,
    required this.address,
    this.rent,
    this.roomType,
    this.genderType,
    this.photoUrl,
  });

  final String id;
  final String pgName;
  final String address;
  final PgRent? rent;
  final String? roomType;
  final String? genderType;
  final String? photoUrl;

  factory ChatPgSummary.fromDynamic(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final dynamic rawPhotos = raw['photos'];
      String? firstPhoto;
      if (rawPhotos is List && rawPhotos.isNotEmpty) {
        final String resolved =
            AppConfig.resolveMediaUrl(rawPhotos.first.toString());
        if (resolved.isNotEmpty) firstPhoto = resolved;
      }

      return ChatPgSummary(
        id: (raw['_id'] ?? raw['id'] ?? '').toString(),
        pgName: (raw['pgName'] ?? 'PG Listing').toString(),
        address: (raw['address'] ?? '').toString(),
        rent: raw['rent'] is Map<String, dynamic>
            ? PgRent.fromJson(raw['rent'] as Map<String, dynamic>)
            : null,
        roomType: raw['roomType'] as String?,
        genderType: raw['genderType'] as String?,
        photoUrl: firstPhoto,
      );
    }
    return ChatPgSummary(
      id: raw?.toString() ?? '',
      pgName: 'PG Listing',
      address: '',
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        pgName,
        address,
        rent,
        roomType,
        genderType,
        photoUrl,
      ];
}

class ChatParticipant extends Equatable {
  const ChatParticipant({
    required this.id,
    required this.name,
    this.role,
    this.profilePicture,
  });

  final String id;
  final String name;
  final String? role;
  final String? profilePicture;

  factory ChatParticipant.fromDynamic(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return ChatParticipant(
        id: (raw['_id'] ?? raw['id'] ?? '').toString(),
        name: (raw['name'] ?? 'PG Finder Member').toString(),
        role: raw['role'] as String?,
        profilePicture: raw['profilePicture'] as String?,
      );
    }
    return ChatParticipant(
      id: raw?.toString() ?? '',
      name: 'PG Finder Member',
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        role,
        profilePicture,
      ];
}

String _extractEntityId(dynamic raw) {
  if (raw == null) return '';
  if (raw is Map) {
    return (raw['_id'] ?? raw['id'] ?? '').toString().trim();
  }
  return raw.toString().trim();
}

class ChatMessageModel extends Equatable {
  const ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.pgId,
    required this.sender,
    required this.recipientId,
    required this.text,
    required this.isRead,
    this.readAt,
    this.createdAt,
  });

  final String id;
  final String conversationId;
  final String pgId;
  final ChatParticipant sender;
  final String recipientId;
  final String text;
  final bool isRead;
  final DateTime? readAt;
  final DateTime? createdAt;

  ChatMessageModel copyWith({
    bool? isRead,
    DateTime? readAt,
  }) {
    return ChatMessageModel(
      id: id,
      conversationId: conversationId,
      pgId: pgId,
      sender: sender,
      recipientId: recipientId,
      text: text,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      conversationId: _extractEntityId(json['conversation']),
      pgId: _extractEntityId(json['pg']),
      sender: ChatParticipant.fromDynamic(json['sender']),
      recipientId: _extractEntityId(json['recipient']),
      text: (json['text'] ?? '').toString(),
      isRead: json['isRead'] is bool ? json['isRead'] as bool : false,
      readAt: json['readAt'] is String
          ? DateTime.tryParse(json['readAt'] as String)
          : null,
      createdAt: json['createdAt'] is String
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        conversationId,
        pgId,
        sender,
        recipientId,
        text,
        isRead,
        readAt,
        createdAt,
      ];
}

class ConversationModel extends Equatable {
  const ConversationModel({
    required this.id,
    required this.pg,
    required this.user,
    required this.owner,
    this.participantIds = const <String>[],
    required this.lastMessageText,
    this.lastMessageAt,
    this.lastMessageSenderId,
    this.userUnreadCount = 0,
    this.ownerUnreadCount = 0,
    this.updatedAt,
  });

  final String id;
  final ChatPgSummary pg;
  final ChatParticipant user;
  final ChatParticipant owner;
  final List<String> participantIds;
  final String lastMessageText;
  final DateTime? lastMessageAt;
  final String? lastMessageSenderId;
  final int userUnreadCount;
  final int ownerUnreadCount;
  final DateTime? updatedAt;

  bool hasParticipant(String userId) {
    final String uid = userId.trim();
    if (uid.isEmpty) return false;
    return user.id == uid || owner.id == uid || participantIds.contains(uid);
  }

  int unreadCountFor(String currentUserId) {
    if (user.id == currentUserId) return userUnreadCount;
    if (owner.id == currentUserId) return ownerUnreadCount;
    return 0;
  }

  ChatParticipant counterpartFor(String currentUserId) {
    if (owner.id == currentUserId) return user;
    return owner;
  }

  ConversationModel copyWith({
    String? lastMessageText,
    DateTime? lastMessageAt,
    String? lastMessageSenderId,
    int? userUnreadCount,
    int? ownerUnreadCount,
  }) {
    return ConversationModel(
      id: id,
      pg: pg,
      user: user,
      owner: owner,
      participantIds: participantIds,
      lastMessageText: lastMessageText ?? this.lastMessageText,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      lastMessageSenderId: lastMessageSenderId ?? this.lastMessageSenderId,
      userUnreadCount: userUnreadCount ?? this.userUnreadCount,
      ownerUnreadCount: ownerUnreadCount ?? this.ownerUnreadCount,
      updatedAt: updatedAt,
    );
  }

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final ChatParticipant parsedUser = ChatParticipant.fromDynamic(json['user']);
    final ChatParticipant parsedOwner =
        ChatParticipant.fromDynamic(json['owner']);
    final List<String> parsedParticipants = <String>{
      if (json['participants'] is List)
        ...(json['participants'] as List<dynamic>)
            .map(_extractEntityId)
            .where((String id) => id.isNotEmpty),
      if (parsedUser.id.isNotEmpty) parsedUser.id,
      if (parsedOwner.id.isNotEmpty) parsedOwner.id,
    }.toList(growable: false);

    return ConversationModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      pg: ChatPgSummary.fromDynamic(json['pg']),
      user: parsedUser,
      owner: parsedOwner,
      participantIds: parsedParticipants,
      lastMessageText: (json['lastMessageText'] ?? '').toString(),
      lastMessageAt: json['lastMessageAt'] is String
          ? DateTime.tryParse(json['lastMessageAt'] as String)
          : null,
      lastMessageSenderId: _extractEntityId(json['lastMessageSender']),
      userUnreadCount: (json['userUnreadCount'] as num?)?.toInt() ?? 0,
      ownerUnreadCount: (json['ownerUnreadCount'] as num?)?.toInt() ?? 0,
      updatedAt: json['updatedAt'] is String
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        pg,
        user,
        owner,
        participantIds,
        lastMessageText,
        lastMessageAt,
        lastMessageSenderId,
        userUnreadCount,
        ownerUnreadCount,
        updatedAt,
      ];
}

class ConversationListResult {
  const ConversationListResult({
    required this.conversations,
    required this.totalUnreadCount,
  });

  final List<ConversationModel> conversations;
  final int totalUnreadCount;
}

class ChatPagination extends Equatable {
  const ChatPagination({
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
  });

  final int total;
  final int page;
  final int limit;
  final int totalPages;

  bool get hasMore => page < totalPages;

  factory ChatPagination.fromJson(Map<String, dynamic> json) {
    return ChatPagination(
      total: (json['total'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 40,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
    );
  }

  @override
  List<Object?> get props => <Object?>[total, page, limit, totalPages];
}

class ConversationMessagesResult {
  const ConversationMessagesResult({
    this.conversation,
    required this.messages,
    this.pagination,
  });

  final ConversationModel? conversation;
  final List<ChatMessageModel> messages;
  final ChatPagination? pagination;
}

class SendMessageResult {
  const SendMessageResult({
    this.message,
    this.conversation,
  });

  final ChatMessageModel? message;
  final ConversationModel? conversation;
}
