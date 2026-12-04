import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/errors/api_exception.dart';
import '../../pg_listings/models/location_preset.dart';
import '../../pg_listings/models/pg_filter_model.dart';
import '../../pg_listings/models/pg_model.dart';
import '../services/location_service.dart';
import '../services/pg_map_service.dart';

/// Holds Google Map camera/search center, radius, nearby PG markers,
/// selected PG card, and location permission state.
class PgMapProvider extends ChangeNotifier {
  PgMapProvider({
    required PgMapService pgMapService,
    LocationService? locationService,
  })  : _pgMapService = pgMapService,
        _locationService = locationService ?? LocationService();

  final PgMapService _pgMapService;
  final LocationService _locationService;

  double _latitude = SelectedLocation.defaultLocation.latitude!;
  double _longitude = SelectedLocation.defaultLocation.longitude!;
  String _locationLabel = SelectedLocation.defaultLocation.label;
  bool _isUsingDeviceLocation = false;
  double _radiusKm = 10;
  PgFilter _filter = const PgFilter();
  String _sort = 'distance';

  List<PgModel> _nearbyPgs = <PgModel>[];
  PgModel? _selectedPg;

  bool _isLoadingLocation = false;
  bool _isLoadingPgs = false;
  LocationIssue? _locationIssue;
  String? _locationMessage;
  String? _errorMessage;

  double get latitude => _latitude;
  double get longitude => _longitude;
  String get locationLabel => _locationLabel;
  SelectedLocation get currentLocation => SelectedLocation(
        label: _locationLabel,
        latitude: _latitude,
        longitude: _longitude,
      );
  bool get isUsingDeviceLocation => _isUsingDeviceLocation;
  double get radiusKm => _radiusKm;
  PgFilter get filter => _filter;
  String get sort => _sort;

  List<PgModel> get nearbyPgs => _nearbyPgs;
  PgModel? get selectedPg => _selectedPg;

  bool get isLoadingLocation => _isLoadingLocation;
  bool get isLoadingPgs => _isLoadingPgs;
  bool get isBusy => _isLoadingLocation || _isLoadingPgs;
  LocationIssue? get locationIssue => _locationIssue;
  String? get locationMessage => _locationMessage;
  String? get errorMessage => _errorMessage;

  Future<void> initialize({SelectedLocation? fallbackLocation}) async {
    if (fallbackLocation != null && fallbackLocation.hasCoordinates) {
      _latitude = fallbackLocation.latitude!;
      _longitude = fallbackLocation.longitude!;
      _locationLabel = fallbackLocation.label;
    }

    await detectCurrentLocationAndLoad(fallbackOnFailure: true);
  }

  Future<void> detectCurrentLocationAndLoad({
    bool fallbackOnFailure = false,
  }) async {
    _isLoadingLocation = true;
    _locationIssue = null;
    _locationMessage = null;
    notifyListeners();

    try {
      final Position pos = await _locationService.getCurrentPosition();
      _latitude = pos.latitude;
      _longitude = pos.longitude;
      _locationLabel = 'Current Location';
      _isUsingDeviceLocation = true;
      _locationIssue = null;
      _locationMessage = null;
    } on LocationFailure catch (failure) {
      _locationIssue = failure.issue;
      _locationMessage = failure.message;
      _isUsingDeviceLocation = false;
      if (!fallbackOnFailure) {
        _isLoadingLocation = false;
        notifyListeners();
        return;
      }
    } finally {
      _isLoadingLocation = false;
      notifyListeners();
    }

    await loadNearbyPgs();
  }

  Future<void> setManualLocation(SelectedLocation location) async {
    if (!location.hasCoordinates) {
      _errorMessage =
          'Please pick a locality with coordinates to search on the map.';
      notifyListeners();
      return;
    }

    _latitude = location.latitude!;
    _longitude = location.longitude!;
    _locationLabel = location.label;
    _isUsingDeviceLocation = false;
    _locationIssue = null;
    _locationMessage = null;
    _selectedPg = null;
    notifyListeners();

    await loadNearbyPgs();
  }

  /// Performs a one-shot GPS lookup and returns a [SelectedLocation] without
  /// overwriting map state unless selected by caller.
  Future<SelectedLocation?> detectCurrentLocationOnly() async {
    try {
      final Position pos = await _locationService.getCurrentPosition();
      _locationIssue = null;
      _locationMessage = null;
      return SelectedLocation(
        label: 'Current Location',
        latitude: pos.latitude,
        longitude: pos.longitude,
      );
    } on LocationFailure catch (failure) {
      _locationIssue = failure.issue;
      _locationMessage = failure.message;
      notifyListeners();
      return null;
    }
  }

  Future<void> searchArea({
    required double latitude,
    required double longitude,
    String label = 'Selected Map Area',
  }) async {
    _latitude = latitude;
    _longitude = longitude;
    _locationLabel = label;
    _isUsingDeviceLocation = false;
    _locationIssue = null;
    _locationMessage = null;
    _selectedPg = null;
    notifyListeners();

    await loadNearbyPgs();
  }

  Future<void> updateRadius(double nextRadiusKm) async {
    if (_radiusKm == nextRadiusKm) return;
    _radiusKm = nextRadiusKm;
    _selectedPg = null;
    notifyListeners();

    await loadNearbyPgs();
  }

  Future<void> updateSort(String nextSort) async {
    if (_sort == nextSort) return;
    _sort = nextSort;
    notifyListeners();

    await loadNearbyPgs();
  }

  Future<void> applyFilter(PgFilter nextFilter) async {
    _filter = nextFilter;
    _selectedPg = null;
    notifyListeners();

    await loadNearbyPgs();
  }

  Future<void> clearFilter() {
    return applyFilter(const PgFilter());
  }

  Future<void> loadNearbyPgs() async {
    _isLoadingPgs = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<PgModel> results = await _pgMapService.getNearbyPgs(
        latitude: _latitude,
        longitude: _longitude,
        radiusKm: _radiusKm,
        filter: _filter,
        sort: _sort,
      );
      _nearbyPgs = results;

      if (_selectedPg != null &&
          !results.any((PgModel pg) => pg.id == _selectedPg!.id)) {
        _selectedPg = null;
      }
    } on ApiException catch (error) {
      _errorMessage = error.message;
    } catch (_) {
      _errorMessage = 'Failed to load nearby PG listings.';
    } finally {
      _isLoadingPgs = false;
      notifyListeners();
    }
  }

  void selectPg(PgModel? pg) {
    _selectedPg = pg;
    notifyListeners();
  }

  Future<bool> openDirections(
    PgModel pg, {
    Future<bool> Function(Uri uri)? urlLauncher,
  }) {
    return _pgMapService.openDirections(pg, urlLauncher: urlLauncher);
  }

  Future<void> openAppSettings() => _locationService.openAppSettings();

  Future<void> openLocationSettings() =>
      _locationService.openLocationSettings();

  void reset() {
    _latitude = SelectedLocation.defaultLocation.latitude!;
    _longitude = SelectedLocation.defaultLocation.longitude!;
    _locationLabel = SelectedLocation.defaultLocation.label;
    _isUsingDeviceLocation = false;
    _radiusKm = 10;
    _filter = const PgFilter();
    _sort = 'distance';
    _nearbyPgs = <PgModel>[];
    _selectedPg = null;
    _locationIssue = null;
    _locationMessage = null;
    _errorMessage = null;
    notifyListeners();
  }
}

