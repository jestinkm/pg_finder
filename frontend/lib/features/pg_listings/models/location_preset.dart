import 'package:equatable/equatable.dart';

/// Represents a user-selected search area and optional coordinates for
/// querying nearby PGs via `GET /api/pgs/nearby`.
class SelectedLocation extends Equatable {
  const SelectedLocation({
    required this.label,
    this.latitude,
    this.longitude,
  });

  final String label;
  final double? latitude;
  final double? longitude;

  bool get hasCoordinates => latitude != null && longitude != null;

  static const SelectedLocation defaultLocation = SelectedLocation(
    label: 'Koramangala, Bengaluru',
    latitude: 12.9352,
    longitude: 77.6245,
  );

  static const List<SelectedLocation> quickCities = <SelectedLocation>[
    SelectedLocation(
      label: 'Koramangala, Bengaluru',
      latitude: 12.9352,
      longitude: 77.6245,
    ),
    SelectedLocation(
      label: 'Indiranagar, Bengaluru',
      latitude: 12.9784,
      longitude: 77.6408,
    ),
    SelectedLocation(
      label: 'HSR Layout, Bengaluru',
      latitude: 12.9116,
      longitude: 77.6389,
    ),
    SelectedLocation(
      label: 'Madhapur, Hyderabad',
      latitude: 17.4483,
      longitude: 78.3915,
    ),
    SelectedLocation(
      label: 'Hinjewadi, Pune',
      latitude: 18.5913,
      longitude: 73.7389,
    ),
    SelectedLocation(
      label: 'Sector 62, Noida',
      latitude: 28.6279,
      longitude: 77.3649,
    ),
    SelectedLocation(
      label: 'Pallavaram, Chennai',
      latitude: 12.9675,
      longitude: 80.1491,
    ),
    SelectedLocation(
      label: 'Velachery, Chennai',
      latitude: 12.9815,
      longitude: 80.2180,
    ),
    SelectedLocation(
      label: 'Tambaram, Chennai',
      latitude: 12.9249,
      longitude: 80.1000,
    ),
  ];

  /// Attempts to resolve known localities or `"lat, lng"` strings into coordinates.
  static SelectedLocation? matchByQuery(String rawQuery) {
    final String query = rawQuery.trim();
    if (query.isEmpty) return null;

    final RegExp coordRegex =
        RegExp(r'^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$');
    final Match? coordMatch = coordRegex.firstMatch(query);
    if (coordMatch != null) {
      final double? lat = double.tryParse(coordMatch.group(1)!);
      final double? lng = double.tryParse(coordMatch.group(2)!);
      if (lat != null &&
          lng != null &&
          lat >= -90 &&
          lat <= 90 &&
          lng >= -180 &&
          lng <= 180) {
        return SelectedLocation(
          label: '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
          latitude: lat,
          longitude: lng,
        );
      }
    }

    final String lower = query.toLowerCase();
    for (final SelectedLocation preset in quickCities) {
      if (preset.label.toLowerCase().contains(lower)) {
        return preset;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'label': label,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory SelectedLocation.fromJson(Map<String, dynamic> json) {
    return SelectedLocation(
      label: (json['label'] ?? defaultLocation.label).toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }

  @override
  List<Object?> get props => <Object?>[label, latitude, longitude];
}

