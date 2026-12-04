import 'package:equatable/equatable.dart';

import 'pg_model.dart';

/// User-saved smart PG recommendation preferences stored in MongoDB.
class RecommendationPreferences extends Equatable {
  const RecommendationPreferences({
    this.preferredLocation,
    this.latitude,
    this.longitude,
    this.minRent,
    this.maxRent,
    this.genderPreference,
    this.roomType,
    this.foodPreference,
    this.sharingPreference,
    this.maxDistanceKm = 15,
  });

  final String? preferredLocation;
  final double? latitude;
  final double? longitude;
  final int? minRent;
  final int? maxRent;
  final String? genderPreference;
  final String? roomType;
  final String? foodPreference;
  final int? sharingPreference;
  final double maxDistanceKm;

  bool get hasCoordinates => latitude != null && longitude != null;

  int get activePreferenceCount {
    int count = 0;
    if (preferredLocation != null && preferredLocation!.trim().isNotEmpty) {
      count++;
    } else if (hasCoordinates) {
      count++;
    }
    if (minRent != null || maxRent != null) count++;
    if (genderPreference != null && genderPreference!.isNotEmpty) count++;
    if (roomType != null && roomType!.isNotEmpty) count++;
    if (foodPreference != null && foodPreference!.isNotEmpty) count++;
    if (sharingPreference != null) count++;
    return count;
  }

  bool get hasAnyPreference => activePreferenceCount > 0;

  List<String> get summaryChips {
    final List<String> chips = <String>[];
    if (preferredLocation != null && preferredLocation!.trim().isNotEmpty) {
      chips.add(preferredLocation!.trim());
    }
    if (minRent != null && maxRent != null) {
      chips.add('₹$minRent - ₹$maxRent');
    } else if (minRent != null) {
      chips.add('Min ₹$minRent');
    } else if (maxRent != null) {
      chips.add('Up to ₹$maxRent');
    }
    if (genderPreference != null && genderPreference!.isNotEmpty) {
      chips.add(
        switch (genderPreference) {
          'boys' => 'Boys',
          'girls' => 'Girls',
          'unisex' => 'Unisex',
          _ => genderPreference!,
        },
      );
    }
    if (roomType != null && roomType!.isNotEmpty) {
      chips.add(roomType!);
    }
    if (foodPreference != null && foodPreference!.isNotEmpty) {
      chips.add(
        foodPreference == 'with_food' ? 'With Food' : 'No Food',
      );
    }
    if (sharingPreference != null) {
      chips.add('$sharingPreference Sharing');
    }
    if (hasCoordinates || (preferredLocation?.trim().isNotEmpty ?? false)) {
      chips.add('≤ ${maxDistanceKm.round()} km');
    }
    return chips;
  }

  RecommendationPreferences copyWith({
    String? preferredLocation,
    bool clearPreferredLocation = false,
    double? latitude,
    double? longitude,
    bool clearCoordinates = false,
    int? minRent,
    bool clearMinRent = false,
    int? maxRent,
    bool clearMaxRent = false,
    String? genderPreference,
    bool clearGenderPreference = false,
    String? roomType,
    bool clearRoomType = false,
    String? foodPreference,
    bool clearFoodPreference = false,
    int? sharingPreference,
    bool clearSharingPreference = false,
    double? maxDistanceKm,
  }) {
    return RecommendationPreferences(
      preferredLocation: clearPreferredLocation
          ? null
          : (preferredLocation ?? this.preferredLocation),
      latitude: clearCoordinates ? null : (latitude ?? this.latitude),
      longitude: clearCoordinates ? null : (longitude ?? this.longitude),
      minRent: clearMinRent ? null : (minRent ?? this.minRent),
      maxRent: clearMaxRent ? null : (maxRent ?? this.maxRent),
      genderPreference: clearGenderPreference
          ? null
          : (genderPreference ?? this.genderPreference),
      roomType: clearRoomType ? null : (roomType ?? this.roomType),
      foodPreference:
          clearFoodPreference ? null : (foodPreference ?? this.foodPreference),
      sharingPreference: clearSharingPreference
          ? null
          : (sharingPreference ?? this.sharingPreference),
      maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'preferredLocation': preferredLocation?.trim().isNotEmpty == true
          ? preferredLocation!.trim()
          : null,
      'latitude': hasCoordinates ? latitude : null,
      'longitude': hasCoordinates ? longitude : null,
      'minRent': minRent,
      'maxRent': maxRent,
      'genderPreference': genderPreference,
      'roomType': roomType,
      'foodPreference': foodPreference,
      'sharingPreference': sharingPreference,
      'maxDistanceKm': maxDistanceKm,
    };
  }

  factory RecommendationPreferences.fromJson(Map<String, dynamic> json) {
    final String? rawLocation =
        json['preferredLocation']?.toString().trim();
    return RecommendationPreferences(
      preferredLocation:
          (rawLocation != null && rawLocation.isNotEmpty) ? rawLocation : null,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      minRent: (json['minRent'] as num?)?.round(),
      maxRent: (json['maxRent'] as num?)?.round(),
      genderPreference: json['genderPreference'] as String?,
      roomType: json['roomType'] as String?,
      foodPreference: json['foodPreference'] as String?,
      sharingPreference: (json['sharingPreference'] as num?)?.toInt(),
      maxDistanceKm: (json['maxDistanceKm'] as num?)?.toDouble() ?? 15,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        preferredLocation,
        latitude,
        longitude,
        minRent,
        maxRent,
        genderPreference,
        roomType,
        foodPreference,
        sharingPreference,
        maxDistanceKm,
      ];
}

/// A PG listing paired with its relevance score and truthful match reasons.
class RecommendedPg extends Equatable {
  const RecommendedPg({
    required this.pg,
    required this.relevanceScore,
    required this.matchLabel,
    required this.reasons,
  });

  final PgModel pg;
  final int relevanceScore;
  final String matchLabel;
  final List<String> reasons;

  factory RecommendedPg.fromJson(Map<String, dynamic> json) {
    final dynamic rawPg = json['pg'];
    final PgModel pgModel = rawPg is Map<String, dynamic>
        ? PgModel.fromJson(rawPg)
        : PgModel.fromJson(json);

    final List<dynamic> rawReasons =
        (json['reasons'] as List<dynamic>?) ?? const <dynamic>[];

    return RecommendedPg(
      pg: pgModel,
      relevanceScore: ((json['relevanceScore'] as num?)?.round() ?? 0)
          .clamp(0, 100),
      matchLabel: (json['matchLabel'] as String?)?.trim().isNotEmpty == true
          ? (json['matchLabel'] as String).trim()
          : 'Recommended',
      reasons: rawReasons
          .map((dynamic e) => e.toString().trim())
          .where((String s) => s.isNotEmpty)
          .toList(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        pg,
        relevanceScore,
        matchLabel,
        reasons,
      ];
}

class RecommendationFeedResult {
  const RecommendationFeedResult({
    required this.recommendations,
    required this.preferences,
    required this.total,
  });

  final List<RecommendedPg> recommendations;
  final RecommendationPreferences preferences;
  final int total;
}
