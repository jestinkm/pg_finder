import 'package:equatable/equatable.dart';

class PgFilter extends Equatable {
  const PgFilter({
    this.search = '',
    this.location = '',
    this.minRent,
    this.maxRent,
    this.genderType,
    this.roomType,
    this.food,
    this.sharing,
    this.sort = 'newest',
  });

  final String search;
  final String location;
  final int? minRent;
  final int? maxRent;
  final String? genderType;
  final String? roomType;
  final String? food;
  final int? sharing;
  final String sort;

  int get activeFilterCount {
    int count = 0;
    if (location.trim().isNotEmpty) count++;
    if (minRent != null || maxRent != null) count++;
    if (genderType != null && genderType!.isNotEmpty) count++;
    if (roomType != null && roomType!.isNotEmpty) count++;
    if (food != null && food!.isNotEmpty) count++;
    if (sharing != null) count++;
    return count;
  }

  bool get hasAnyFilter =>
      search.trim().isNotEmpty || activeFilterCount > 0;

  PgFilter copyWith({
    String? search,
    String? location,
    int? minRent,
    bool clearMinRent = false,
    int? maxRent,
    bool clearMaxRent = false,
    String? genderType,
    bool clearGenderType = false,
    String? roomType,
    bool clearRoomType = false,
    String? food,
    bool clearFood = false,
    int? sharing,
    bool clearSharing = false,
    String? sort,
  }) {
    return PgFilter(
      search: search ?? this.search,
      location: location ?? this.location,
      minRent: clearMinRent ? null : (minRent ?? this.minRent),
      maxRent: clearMaxRent ? null : (maxRent ?? this.maxRent),
      genderType: clearGenderType ? null : (genderType ?? this.genderType),
      roomType: clearRoomType ? null : (roomType ?? this.roomType),
      food: clearFood ? null : (food ?? this.food),
      sharing: clearSharing ? null : (sharing ?? this.sharing),
      sort: sort ?? this.sort,
    );
  }

  PgFilter cleared() => const PgFilter();

  Map<String, dynamic> toQueryParameters({int page = 1, int limit = 20}) {
    return <String, dynamic>{
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (location.trim().isNotEmpty) 'location': location.trim(),
      if (minRent != null) 'minRent': minRent,
      if (maxRent != null) 'maxRent': maxRent,
      if (genderType != null && genderType!.isNotEmpty)
        'genderType': genderType,
      if (roomType != null && roomType!.isNotEmpty) 'roomType': roomType,
      if (food != null && food!.isNotEmpty) 'food': food,
      if (sharing != null) 'sharing': sharing,
      'sort': sort,
      'page': page,
      'limit': limit,
    };
  }

  @override
  List<Object?> get props => <Object?>[
        search,
        location,
        minRent,
        maxRent,
        genderType,
        roomType,
        food,
        sharing,
        sort,
      ];
}

