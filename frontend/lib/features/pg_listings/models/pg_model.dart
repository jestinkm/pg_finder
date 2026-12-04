import 'package:equatable/equatable.dart';

import '../../../core/config/app_config.dart';

class PgLocation extends Equatable {
  const PgLocation({
    this.latitude,
    this.longitude,
  });

  final double? latitude;
  final double? longitude;

  bool get hasCoordinates => latitude != null && longitude != null;

  factory PgLocation.fromJson(Map<String, dynamic> json) {
    return PgLocation(
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }

  @override
  List<Object?> get props => <Object?>[latitude, longitude];
}

class PgRent extends Equatable {
  const PgRent({
    required this.minimum,
    required this.maximum,
  });

  final int minimum;
  final int maximum;

  factory PgRent.fromJson(Map<String, dynamic> json) {
    return PgRent(
      minimum: (json['minimum'] as num?)?.round() ?? 0,
      maximum: (json['maximum'] as num?)?.round() ?? 0,
    );
  }

  String get formattedRange {
    if (minimum == maximum) {
      return '₹$minimum/mo';
    }
    return '₹$minimum - ₹$maximum/mo';
  }

  @override
  List<Object?> get props => <Object?>[minimum, maximum];
}

class PgOwnerSummary extends Equatable {
  const PgOwnerSummary({
    required this.id,
    this.name,
    this.phone,
    this.email,
  });

  final String id;
  final String? name;
  final String? phone;
  final String? email;

  factory PgOwnerSummary.fromDynamic(dynamic rawOwner) {
    if (rawOwner is Map<String, dynamic>) {
      return PgOwnerSummary(
        id: (rawOwner['_id'] ?? rawOwner['id'] ?? '').toString(),
        name: rawOwner['name'] as String?,
        phone: rawOwner['phone'] as String?,
        email: rawOwner['email'] as String?,
      );
    }
    return PgOwnerSummary(id: rawOwner?.toString() ?? '');
  }

  @override
  List<Object?> get props => <Object?>[id, name, phone, email];
}

class PgModel extends Equatable {
  const PgModel({
    required this.id,
    required this.owner,
    required this.pgName,
    required this.contact,
    required this.address,
    required this.rent,
    required this.genderType,
    required this.sharing,
    required this.roomType,
    required this.food,
    required this.features,
    required this.photos,
    this.isActive = true,
    this.favouritesCount = 0,
    this.averageRating = 0,
    this.totalReviews = 0,
    this.email,
    this.location,
    this.createdAt,
    this.distanceKm,
  });

  final String id;
  final PgOwnerSummary owner;
  final String pgName;
  final String contact;
  final String? email;
  final String address;
  final PgLocation? location;
  final PgRent rent;
  final String genderType;
  final List<int> sharing;
  final String roomType;
  final String food;
  final List<String> features;
  final List<String> photos;
  final bool isActive;
  final int favouritesCount;
  final double averageRating;
  final int totalReviews;
  final DateTime? createdAt;
  final double? distanceKm;

  PgModel copyWithRating({
    double? averageRating,
    int? totalReviews,
  }) {
    return PgModel(
      id: id,
      owner: owner,
      pgName: pgName,
      contact: contact,
      email: email,
      address: address,
      location: location,
      rent: rent,
      genderType: genderType,
      sharing: sharing,
      roomType: roomType,
      food: food,
      features: features,
      photos: photos,
      isActive: isActive,
      favouritesCount: favouritesCount,
      averageRating: averageRating ?? this.averageRating,
      totalReviews: totalReviews ?? this.totalReviews,
      createdAt: createdAt,
      distanceKm: distanceKm,
    );
  }

  List<String> get resolvedPhotos => photos
      .map(AppConfig.resolveMediaUrl)
      .where((String url) => url.isNotEmpty)
      .toList();

  String get genderLabel {
    switch (genderType) {
      case 'boys':
        return 'Boys';
      case 'girls':
        return 'Girls';
      case 'unisex':
        return 'Unisex';
      default:
        return genderType;
    }
  }

  String get foodLabel => food == 'with_food' ? 'With Food' : 'No Food';

  String get sharingLabel {
    if (sharing.isEmpty) return 'Flexible Sharing';
    final List<int> sorted = List<int>.from(sharing)..sort();
    return '${sorted.join(', ')} Sharing';
  }

  factory PgModel.fromJson(Map<String, dynamic> json) {
    final dynamic rawLocation = json['location'];
    final dynamic rawRent = json['rent'];
    final dynamic rawSharing = json['sharing'];
    final dynamic rawFeatures = json['features'];
    final dynamic rawPhotos = json['photos'];

    return PgModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      owner: PgOwnerSummary.fromDynamic(json['owner']),
      pgName: (json['pgName'] ?? '').toString(),
      contact: (json['contact'] ?? '').toString(),
      email: json['email'] as String?,
      address: (json['address'] ?? '').toString(),
      location: rawLocation is Map<String, dynamic>
          ? PgLocation.fromJson(rawLocation)
          : null,
      rent: rawRent is Map<String, dynamic>
          ? PgRent.fromJson(rawRent)
          : const PgRent(minimum: 0, maximum: 0),
      genderType: (json['genderType'] ?? '').toString(),
      sharing: rawSharing is List
          ? rawSharing.map((dynamic e) => (e as num).toInt()).toList()
          : const <int>[],
      roomType: (json['roomType'] ?? '').toString(),
      food: (json['food'] ?? '').toString(),
      features: rawFeatures is List
          ? rawFeatures.map((dynamic e) => e.toString()).toList()
          : const <String>[],
      photos: rawPhotos is List
          ? rawPhotos.map((dynamic e) => e.toString()).toList()
          : const <String>[],
      isActive: json['isActive'] is bool ? json['isActive'] as bool : true,
      favouritesCount: (json['favouritesCount'] as num?)?.toInt() ?? 0,
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0.0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] is String
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        owner,
        pgName,
        contact,
        email,
        address,
        location,
        rent,
        genderType,
        sharing,
        roomType,
        food,
        features,
        photos,
        isActive,
        favouritesCount,
        averageRating,
        totalReviews,
        createdAt,
        distanceKm,
      ];
}

