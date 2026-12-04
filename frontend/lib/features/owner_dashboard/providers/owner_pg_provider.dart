import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/api_exception.dart';
import '../../pg_listings/models/pg_model.dart';
import '../../pg_listings/models/pg_upsert_request.dart';
import '../../pg_listings/services/pg_service.dart';

/// Manages PG Owner dashboard stats, listings, image uploads, and CRUD.
class OwnerPgProvider extends ChangeNotifier {
  OwnerPgProvider({required PgService pgService}) : _pgService = pgService;

  final PgService _pgService;

  String? _activeOwnerId;
  List<PgModel> _listings = <PgModel>[];
  int _totalListings = 0;
  int _activeListings = 0;
  int _inactiveListings = 0;
  int _totalFavourites = 0;

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _deletingPgId;
  String? _togglingStatusPgId;
  String? _errorMessage;
  Map<String, String> _fieldErrors = const <String, String>{};

  List<PgModel> get listings => _listings;
  List<PgModel> get recentListings => _listings.take(5).toList();
  int get totalListings => _totalListings;
  int get activeListings => _activeListings;
  int get inactiveListings => _inactiveListings;
  int get totalFavourites => _totalFavourites;

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get deletingPgId => _deletingPgId;
  String? get togglingStatusPgId => _togglingStatusPgId;
  String? get errorMessage => _errorMessage;
  Map<String, String> get fieldErrors => _fieldErrors;

  String? fieldError(String field) => _fieldErrors[field];

  void clearErrors() {
    if (_errorMessage != null || _fieldErrors.isNotEmpty) {
      _errorMessage = null;
      _fieldErrors = const <String, String>{};
      notifyListeners();
    }
  }

  Future<void> initForOwner(String ownerId) async {
    if (_activeOwnerId == ownerId && _listings.isNotEmpty) {
      return;
    }
    _activeOwnerId = ownerId;
    await loadMyListings();
  }

  Future<void> loadMyListings() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final OwnerListingsResult result = await _pgService.getMyListings();
      _listings = result.pgs;
      _totalListings = result.totalListings;
      _activeListings = result.activeListings;
      _inactiveListings = result.inactiveListings;
      _totalFavourites = result.totalFavourites;
    } on ApiException catch (error) {
      _errorMessage = error.message;
    } catch (_) {
      _errorMessage = 'Unable to load your PG listings.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createPg({
    required PgUpsertRequest request,
    List<XFile> newImages = const <XFile>[],
  }) async {
    if (_isSubmitting) return false;

    _isSubmitting = true;
    _errorMessage = null;
    _fieldErrors = const <String, String>{};
    notifyListeners();

    try {
      final List<String> uploadedPaths = newImages.isNotEmpty
          ? await _pgService.uploadPgImages(newImages)
          : const <String>[];

      final PgUpsertRequest finalRequest = PgUpsertRequest(
        pgName: request.pgName,
        contact: request.contact,
        email: request.email,
        address: request.address,
        latitude: request.latitude,
        longitude: request.longitude,
        minimumRent: request.minimumRent,
        maximumRent: request.maximumRent,
        genderType: request.genderType,
        sharing: request.sharing,
        roomType: request.roomType,
        food: request.food,
        features: request.features,
        photos: <String>[...request.photos, ...uploadedPaths],
        isActive: request.isActive,
      );

      final PgModel created = await _pgService.createPg(finalRequest);
      _listings = <PgModel>[created, ..._listings];
      _recomputeStats();
      return true;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      _fieldErrors = error.fieldErrors;
      return false;
    } catch (_) {
      _errorMessage = 'Failed to create PG listing. Please try again.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> updatePg({
    required String pgId,
    required PgUpsertRequest request,
    List<XFile> newImages = const <XFile>[],
  }) async {
    if (_isSubmitting) return false;

    _isSubmitting = true;
    _errorMessage = null;
    _fieldErrors = const <String, String>{};
    notifyListeners();

    try {
      final List<String> uploadedPaths = newImages.isNotEmpty
          ? await _pgService.uploadPgImages(newImages)
          : const <String>[];

      final PgUpsertRequest finalRequest = PgUpsertRequest(
        pgName: request.pgName,
        contact: request.contact,
        email: request.email,
        address: request.address,
        latitude: request.latitude,
        longitude: request.longitude,
        minimumRent: request.minimumRent,
        maximumRent: request.maximumRent,
        genderType: request.genderType,
        sharing: request.sharing,
        roomType: request.roomType,
        food: request.food,
        features: request.features,
        photos: <String>[...request.photos, ...uploadedPaths],
        isActive: request.isActive,
      );

      final PgModel updated = await _pgService.updatePg(pgId, finalRequest);
      _listings = _listings
          .map((PgModel pg) => pg.id == pgId ? updated : pg)
          .toList();
      _recomputeStats();
      return true;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      _fieldErrors = error.fieldErrors;
      return false;
    } catch (_) {
      _errorMessage = 'Failed to update PG listing. Please try again.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> togglePgActive(PgModel pg) async {
    if (_togglingStatusPgId != null) return false;

    _togglingStatusPgId = pg.id;
    _errorMessage = null;
    notifyListeners();

    try {
      final PgModel updated =
          await _pgService.updatePgStatus(pg.id, !pg.isActive);
      _listings = _listings
          .map((PgModel item) => item.id == pg.id ? updated : item)
          .toList();
      _recomputeStats();
      return true;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (_) {
      _errorMessage = 'Failed to update listing status.';
      return false;
    } finally {
      _togglingStatusPgId = null;
      notifyListeners();
    }
  }

  Future<bool> deletePg(String pgId) async {
    if (_deletingPgId != null) return false;

    _deletingPgId = pgId;
    _errorMessage = null;
    notifyListeners();

    try {
      await _pgService.deletePg(pgId);
      _listings = _listings.where((PgModel pg) => pg.id != pgId).toList();
      _recomputeStats();
      return true;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (_) {
      _errorMessage = 'Failed to delete PG listing.';
      return false;
    } finally {
      _deletingPgId = null;
      notifyListeners();
    }
  }

  void reset() {
    _activeOwnerId = null;
    _listings = <PgModel>[];
    _totalListings = 0;
    _activeListings = 0;
    _inactiveListings = 0;
    _totalFavourites = 0;
    _togglingStatusPgId = null;
    _errorMessage = null;
    _fieldErrors = const <String, String>{};
    notifyListeners();
  }

  void _recomputeStats() {
    _totalListings = _listings.length;
    _activeListings = _listings.where((PgModel pg) => pg.isActive).length;
    _inactiveListings = _totalListings - _activeListings;
    _totalFavourites = _listings.fold<int>(
      0,
      (int sum, PgModel pg) => sum + pg.favouritesCount,
    );
  }
}

