import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../models/pg_model.dart';
import '../services/favourite_service.dart';

/// Manages authenticated user's MongoDB-backed favourite PG listings.
class FavouriteProvider extends ChangeNotifier {
  FavouriteProvider({required FavouriteService favouriteService})
      : _favouriteService = favouriteService;

  final FavouriteService _favouriteService;

  String? _activeUserId;
  List<PgModel> _favouritePgs = <PgModel>[];
  Set<String> _favouriteIds = <String>{};
  final Set<String> _pendingPgIds = <String>{};

  bool _isLoading = false;
  String? _errorMessage;

  List<PgModel> get favouritePgs => _favouritePgs;
  Set<String> get favouriteIds => _favouriteIds;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool isFavourite(String pgId) => _favouriteIds.contains(pgId);
  bool isPending(String pgId) => _pendingPgIds.contains(pgId);

  Future<void> initForUser(String userId) async {
    if (_activeUserId == userId && _favouritePgs.isNotEmpty) {
      return;
    }
    _activeUserId = userId;
    await loadFavourites();
  }

  Future<void> loadFavourites() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<PgModel> pgs = await _favouriteService.getFavourites();
      _favouritePgs = pgs;
      _favouriteIds = pgs.map((PgModel pg) => pg.id).toSet();
    } on ApiException catch (error) {
      _errorMessage = error.message;
    } catch (_) {
      _errorMessage = 'Unable to load your favourite PGs.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Optimistically toggles favourite state and syncs with `/api/favourites`.
  Future<bool> toggleFavourite(PgModel pg) async {
    if (_pendingPgIds.contains(pg.id)) return false;

    final bool wasFavourite = _favouriteIds.contains(pg.id);
    final List<PgModel> previousList = List<PgModel>.from(_favouritePgs);
    final Set<String> previousIds = Set<String>.from(_favouriteIds);

    _pendingPgIds.add(pg.id);
    _errorMessage = null;

    if (wasFavourite) {
      _favouriteIds = Set<String>.from(_favouriteIds)..remove(pg.id);
      _favouritePgs =
          _favouritePgs.where((PgModel item) => item.id != pg.id).toList();
    } else {
      _favouriteIds = Set<String>.from(_favouriteIds)..add(pg.id);
      if (!_favouritePgs.any((PgModel item) => item.id == pg.id)) {
        _favouritePgs = <PgModel>[pg, ..._favouritePgs];
      }
    }
    notifyListeners();

    try {
      if (wasFavourite) {
        await _favouriteService.removeFavourite(pg.id);
      } else {
        await _favouriteService.addFavourite(pg.id);
      }
      return true;
    } on ApiException catch (error) {
      // Idempotent sync if backend already matches target state
      if ((!wasFavourite && error.statusCode == 409) ||
          (wasFavourite && error.statusCode == 404)) {
        return true;
      }

      _favouritePgs = previousList;
      _favouriteIds = previousIds;
      _errorMessage = !wasFavourite && error.statusCode == 404
          ? 'This PG listing is no longer available.'
          : error.message;
      notifyListeners();
      return false;
    } catch (_) {
      _favouritePgs = previousList;
      _favouriteIds = previousIds;
      _errorMessage = 'Unable to update favourite. Please try again.';
      notifyListeners();
      return false;
    } finally {
      _pendingPgIds.remove(pg.id);
    }
  }

  void reset() {
    _activeUserId = null;
    _favouritePgs = <PgModel>[];
    _favouriteIds = <String>{};
    _pendingPgIds.clear();
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }
}

