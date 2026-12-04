import 'package:equatable/equatable.dart';

import '../../../core/config/app_config.dart';
import '../../pg_listings/models/pg_model.dart';

enum BookingStatus {
  pending('Pending'),
  accepted('Accepted'),
  rejected('Rejected'),
  cancelled('Cancelled');

  const BookingStatus(this.apiValue);

  final String apiValue;

  static BookingStatus fromApiValue(String? raw) {
    final String normalized = (raw ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'accepted':
        return BookingStatus.accepted;
      case 'rejected':
        return BookingStatus.rejected;
      case 'cancelled':
        return BookingStatus.cancelled;
      case 'pending':
      default:
        return BookingStatus.pending;
    }
  }
}

class BookingPgSummary extends Equatable {
  const BookingPgSummary({
    required this.id,
    required this.pgName,
    required this.address,
    this.rent,
    this.roomType,
    this.genderType,
    this.photoUrl,
    this.contact,
  });

  final String id;
  final String pgName;
  final String address;
  final PgRent? rent;
  final String? roomType;
  final String? genderType;
  final String? photoUrl;
  final String? contact;

  factory BookingPgSummary.fromDynamic(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final dynamic rawPhotos = raw['photos'];
      String? firstPhoto;
      if (rawPhotos is List && rawPhotos.isNotEmpty) {
        final String resolved =
            AppConfig.resolveMediaUrl(rawPhotos.first.toString());
        if (resolved.isNotEmpty) firstPhoto = resolved;
      }

      return BookingPgSummary(
        id: (raw['_id'] ?? raw['id'] ?? '').toString(),
        pgName: (raw['pgName'] ?? 'PG Listing').toString(),
        address: (raw['address'] ?? '').toString(),
        rent: raw['rent'] is Map<String, dynamic>
            ? PgRent.fromJson(raw['rent'] as Map<String, dynamic>)
            : null,
        roomType: raw['roomType'] as String?,
        genderType: raw['genderType'] as String?,
        photoUrl: firstPhoto,
        contact: raw['contact'] as String?,
      );
    }

    return BookingPgSummary(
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
        contact,
      ];
}

class BookingParticipant extends Equatable {
  const BookingParticipant({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.gender,
    this.occupation,
    this.profilePicture,
  });

  final String id;
  final String name;
  final String? email;
  final String? phone;
  final String? gender;
  final String? occupation;
  final String? profilePicture;

  factory BookingParticipant.fromDynamic(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return BookingParticipant(
        id: (raw['_id'] ?? raw['id'] ?? '').toString(),
        name: (raw['name'] ?? 'PG Finder Member').toString(),
        email: raw['email'] as String?,
        phone: raw['phone'] as String?,
        gender: raw['gender'] as String?,
        occupation: raw['occupation'] as String?,
        profilePicture: raw['profilePicture'] as String?,
      );
    }
    return BookingParticipant(
      id: raw?.toString() ?? '',
      name: 'PG Finder Member',
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        email,
        phone,
        gender,
        occupation,
        profilePicture,
      ];
}

class BookingCounts extends Equatable {
  const BookingCounts({
    this.total = 0,
    this.pending = 0,
    this.accepted = 0,
    this.rejected = 0,
    this.cancelled = 0,
  });

  final int total;
  final int pending;
  final int accepted;
  final int rejected;
  final int cancelled;

  factory BookingCounts.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const BookingCounts();
    return BookingCounts(
      total: (json['total'] as num?)?.toInt() ?? 0,
      pending: (json['pending'] as num?)?.toInt() ?? 0,
      accepted: (json['accepted'] as num?)?.toInt() ?? 0,
      rejected: (json['rejected'] as num?)?.toInt() ?? 0,
      cancelled: (json['cancelled'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        total,
        pending,
        accepted,
        rejected,
        cancelled,
      ];
}

class BookingModel extends Equatable {
  const BookingModel({
    required this.id,
    required this.pg,
    required this.user,
    required this.owner,
    required this.moveInDate,
    required this.duration,
    required this.message,
    required this.status,
    this.ownerResponseNote,
    this.respondedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final BookingPgSummary pg;
  final BookingParticipant user;
  final BookingParticipant owner;
  final DateTime? moveInDate;
  final String duration;
  final String message;
  final BookingStatus status;
  final String? ownerResponseNote;
  final DateTime? respondedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPending => status == BookingStatus.pending;

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    return BookingModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      pg: BookingPgSummary.fromDynamic(json['pg']),
      user: BookingParticipant.fromDynamic(json['user']),
      owner: BookingParticipant.fromDynamic(json['owner']),
      moveInDate: json['moveInDate'] is String
          ? DateTime.tryParse(json['moveInDate'] as String)
          : null,
      duration: (json['duration'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      status: BookingStatus.fromApiValue(json['status']?.toString()),
      ownerResponseNote: json['ownerResponseNote'] as String?,
      respondedAt: json['respondedAt'] is String
          ? DateTime.tryParse(json['respondedAt'] as String)
          : null,
      createdAt: json['createdAt'] is String
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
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
        moveInDate,
        duration,
        message,
        status,
        ownerResponseNote,
        respondedAt,
        createdAt,
        updatedAt,
      ];
}

class OwnerBookingsResult {
  const OwnerBookingsResult({
    required this.bookings,
    required this.counts,
  });

  final List<BookingModel> bookings;
  final BookingCounts counts;
}
