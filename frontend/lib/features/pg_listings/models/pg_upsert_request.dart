/// Payload for creating (`POST /api/pgs`) or updating (`PUT /api/pgs/:id`) a PG.
class PgUpsertRequest {
  const PgUpsertRequest({
    required this.pgName,
    required this.contact,
    required this.address,
    required this.minimumRent,
    required this.maximumRent,
    required this.genderType,
    required this.sharing,
    required this.roomType,
    required this.food,
    required this.features,
    required this.photos,
    this.email,
    this.latitude,
    this.longitude,
    this.isActive = true,
  });

  final String pgName;
  final String contact;
  final String? email;
  final String address;
  final double? latitude;
  final double? longitude;
  final int minimumRent;
  final int maximumRent;
  final String genderType;
  final List<int> sharing;
  final String roomType;
  final String food;
  final List<String> features;
  final List<String> photos;
  final bool isActive;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'pgName': pgName.trim(),
      'contact': contact.trim(),
      if (email != null && email!.trim().isNotEmpty) 'email': email!.trim(),
      'address': address.trim(),
      if (latitude != null && longitude != null)
        'location': <String, dynamic>{
          'latitude': latitude,
          'longitude': longitude,
        },
      'rent': <String, dynamic>{
        'minimum': minimumRent,
        'maximum': maximumRent,
      },
      'genderType': genderType,
      'sharing': sharing,
      'roomType': roomType,
      'food': food,
      'features': features,
      'photos': photos,
      'isActive': isActive,
    };
  }
}

