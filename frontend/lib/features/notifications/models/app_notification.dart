import 'package:equatable/equatable.dart';

class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.data,
    required this.isRead,
    this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final Map<String, dynamic> data;
  final bool isRead;
  final DateTime? createdAt;

  String? get pgId {
    final dynamic raw = data['pgId'];
    if (raw == null) return null;
    final String value = raw.toString().trim();
    return value.isEmpty ? null : value;
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final dynamic rawData = json['data'];
    return AppNotification(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      type: (json['type'] ?? 'general').toString(),
      data: rawData is Map<String, dynamic>
          ? rawData
          : const <String, dynamic>{},
      isRead: json['isRead'] is bool ? json['isRead'] as bool : false,
      createdAt: json['createdAt'] is String
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        title,
        body,
        type,
        data,
        isRead,
        createdAt,
      ];
}

