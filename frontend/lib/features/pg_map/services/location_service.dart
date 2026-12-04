import 'package:geolocator/geolocator.dart';

enum LocationIssue {
  serviceDisabled,
  permissionDenied,
  permissionPermanentlyDenied,
  unavailable,
}

class LocationFailure implements Exception {
  const LocationFailure({
    required this.issue,
    required this.message,
  });

  final LocationIssue issue;
  final String message;

  @override
  String toString() => 'LocationFailure($issue: $message)';
}

/// Handles one-shot GPS location checks, runtime permissions, and retrieval.
class LocationService {
  LocationService({
    Future<bool> Function()? isLocationServiceEnabled,
    Future<LocationPermission> Function()? checkPermission,
    Future<LocationPermission> Function()? requestPermission,
    Future<Position> Function()? getCurrentPositionFn,
    Future<bool> Function()? openAppSettingsFn,
    Future<bool> Function()? openLocationSettingsFn,
  })  : _isLocationServiceEnabled =
            isLocationServiceEnabled ?? Geolocator.isLocationServiceEnabled,
        _checkPermission = checkPermission ?? Geolocator.checkPermission,
        _requestPermission = requestPermission ?? Geolocator.requestPermission,
        _getCurrentPosition = getCurrentPositionFn ??
            (() => Geolocator.getCurrentPosition(
                  locationSettings: const LocationSettings(
                    accuracy: LocationAccuracy.high,
                  ),
                )),
        _openAppSettings = openAppSettingsFn ?? Geolocator.openAppSettings,
        _openLocationSettings =
            openLocationSettingsFn ?? Geolocator.openLocationSettings;

  final Future<bool> Function() _isLocationServiceEnabled;
  final Future<LocationPermission> Function() _checkPermission;
  final Future<LocationPermission> Function() _requestPermission;
  final Future<Position> Function() _getCurrentPosition;
  final Future<bool> Function() _openAppSettings;
  final Future<bool> Function() _openLocationSettings;

  Future<bool> isServiceEnabled() => _isLocationServiceEnabled();

  Future<LocationPermission> checkPermission() => _checkPermission();

  Future<bool> openAppSettings() => _openAppSettings();

  Future<bool> openLocationSettings() => _openLocationSettings();

  /// Checks location services & permissions and retrieves a one-shot position.
  Future<Position> getCurrentPosition() async {
    final bool serviceEnabled = await _isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationFailure(
        issue: LocationIssue.serviceDisabled,
        message:
            'Location services are turned off. Enable GPS or choose a location manually.',
      );
    }

    LocationPermission permission = await _checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationFailure(
        issue: LocationIssue.permissionDenied,
        message:
            'Location permission denied. Allow location access or select a location manually.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        issue: LocationIssue.permissionPermanentlyDenied,
        message:
            'Location permission is permanently denied. Enable it in app settings or pick a location manually.',
      );
    }

    try {
      return await _getCurrentPosition();
    } catch (_) {
      throw const LocationFailure(
        issue: LocationIssue.unavailable,
        message: 'Unable to detect your current GPS coordinates.',
      );
    }
  }
}

