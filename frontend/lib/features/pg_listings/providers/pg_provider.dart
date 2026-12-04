import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../models/location_preset.dart';
import '../models/pg_filter_model.dart';
import '../models/pg_model.dart';
import '../models/recommendation_model.dart';
import '../models/review_model.dart';
import '../services/pg_service.dart';
import '../services/review_service.dart';
import '../services/user_preferences_service.dart';

/// Manages PG listings, search/filters, nearby lookup, compare selection,
/// location, and PG ratings & reviews.
class PgProvider extends ChangeNotifier {
  static const int maxComparePgs = 4;

  PgProvider({
    required PgService pgService,
    UserPreferencesService? preferencesService,
    ReviewService? reviewService,
  })  : _pgService = pgService,
        _preferencesService = preferencesService ?? UserPreferencesService(),
        _reviewService = reviewService ?? ReviewService(pgService.apiClient);

  final PgService _pgService;
  final UserPreferencesService _preferencesService;
  final ReviewService _reviewService;

  String? _activeUserId;
  String? _userGender;

  SelectedLocation _selectedLocation = SelectedLocation.defaultLocation;
  PgFilter _filter = const PgFilter();

  List<PgModel> _nearbyPgs = <PgModel>[];
  List<PgModel> _recentPgs = <PgModel>[];
  List<PgModel> _recommendedPgs = <PgModel>[];
  List<RecommendedPg> _smartRecommendations = <RecommendedPg>[];
  RecommendationPreferences _recommendationPreferences =
      const RecommendationPreferences();
  List<PgModel> _allPgs = <PgModel>[];
  final List<PgModel> _comparePgs = <PgModel>[];
  PgModel? _selectedPg;

  bool _isLoadingHome = false;
  bool _isLoadingRecommendations = false;
  bool _isSavingPreferences = false;
  bool _isLoadingList = false;
  bool _isLoadingMore = false;
  bool _isLoadingDetails = false;
  bool _isLoadingReviews = false;
  bool _isSubmittingReview = false;
  String? _deletingReviewId;

  List<ReviewModel> _selectedPgReviews = <ReviewModel>[];
  ReviewSummary _selectedPgReviewSummary =
      const ReviewSummary(averageRating: 0, totalReviews: 0);

  int _currentPage = 1;
  int _totalPages = 1;
  int _totalPgsCount = 0;

  String? _homeError;
  String? _recommendationsError;
  String? _preferencesError;
  String? _listError;
  String? _detailsError;
  String? _reviewsError;
  String? _reviewActionError;

  SelectedLocation get selectedLocation => _selectedLocation;
  PgFilter get filter => _filter;

  List<PgModel> get nearbyPgs => _nearbyPgs;
  List<PgModel> get recentPgs => _recentPgs;
  List<PgModel> get recommendedPgs => _recommendedPgs;
  List<RecommendedPg> get smartRecommendations => _smartRecommendations;
  RecommendationPreferences get recommendationPreferences =>
      _recommendationPreferences;
  List<PgModel> get allPgs => _allPgs;
  List<PgModel> get comparePgs => List<PgModel>.unmodifiable(_comparePgs);
  bool get isCompareFull => _comparePgs.length >= maxComparePgs;
  PgModel? get selectedPg => _selectedPg;

  bool get isLoadingHome => _isLoadingHome;
  bool get isLoadingRecommendations => _isLoadingRecommendations;
  bool get isSavingPreferences => _isSavingPreferences;
  bool get isLoadingList => _isLoadingList;
  bool get isLoadingMore => _isLoadingMore;
  bool get isLoadingDetails => _isLoadingDetails;
  bool get isLoadingReviews => _isLoadingReviews;
  bool get isSubmittingReview => _isSubmittingReview;
  String? get deletingReviewId => _deletingReviewId;
  bool get hasMorePgs => _currentPage < _totalPages;
  int get totalPgsCount => _totalPgsCount;

  List<ReviewModel> get selectedPgReviews =>
      List<ReviewModel>.unmodifiable(_selectedPgReviews);
  ReviewSummary get selectedPgReviewSummary => _selectedPgReviewSummary;

  String? get homeError => _homeError;
  String? get recommendationsError => _recommendationsError;
  String? get preferencesError => _preferencesError;
  String? get listError => _listError;
  String? get detailsError => _detailsError;
  String? get reviewsError => _reviewsError;
  String? get reviewActionError => _reviewActionError;

  ReviewModel? userReviewFor(String? userId) {
    if (userId == null || userId.isEmpty) return null;
    for (final ReviewModel review in _selectedPgReviews) {
      if (review.user.id == userId) {
        return review;
      }
    }
    return null;
  }

  bool isSelectedForCompare(String pgId) =>
      _comparePgs.any((PgModel pg) => pg.id == pgId);

  List<PgModel> get availableCompareCandidates {
    final Map<String, PgModel> byId = <String, PgModel>{};
    for (final PgModel pg in <PgModel>[
      ..._allPgs,
      ..._nearbyPgs,
      ..._recentPgs,
      ..._recommendedPgs,
    ]) {
      byId[pg.id] = pg;
    }
    return byId.values.toList();
  }

  /// Adds [pg] to comparison if not already selected and below [maxComparePgs].
  bool addToCompare(PgModel pg) {
    if (isSelectedForCompare(pg.id) || isCompareFull) {
      return false;
    }
    _comparePgs.add(pg);
    notifyListeners();
    return true;
  }

  /// Toggles [pg] in comparison; returns `false` if blocked by [maxComparePgs].
  bool toggleCompare(PgModel pg) {
    if (isSelectedForCompare(pg.id)) {
      removeFromCompare(pg.id);
      return true;
    }
    return addToCompare(pg);
  }

  /// Verifies selected comparison listings against the backend and removes any
  /// deleted or deactivated listings, returning removed PG names.
  Future<List<String>> refreshCompareListings() async {
    if (_comparePgs.isEmpty) return const <String>[];

    final List<String> removedNames = <String>[];
    final List<PgModel> refreshed = <PgModel>[];

    for (final PgModel current in List<PgModel>.from(_comparePgs)) {
      try {
        final PgModel latest = await _pgService.getPgById(current.id);
        if (latest.isActive) {
          refreshed.add(latest);
        } else {
          removedNames.add(current.pgName);
        }
      } on ApiException catch (error) {
        if (error.statusCode == 404) {
          removedNames.add(current.pgName);
        } else {
          refreshed.add(current);
        }
      } catch (_) {
        refreshed.add(current);
      }
    }

    _comparePgs
      ..clear()
      ..addAll(refreshed);
    notifyListeners();
    return removedNames;
  }

  void removeFromCompare(String pgId) {
    _comparePgs.removeWhere((PgModel pg) => pg.id == pgId);
    notifyListeners();
  }

  void clearCompare() {
    _comparePgs.clear();
    notifyListeners();
  }

  Future<void> initForUser({
    required String userId,
    String? userGender,
  }) async {
    if (_activeUserId == userId && _recentPgs.isNotEmpty) {
      return;
    }

    _activeUserId = userId;
    _userGender = userGender;

    _selectedLocation = await _preferencesService.getSelectedLocation(userId);
    notifyListeners();

    await Future.wait<void>(<Future<void>>[
      loadHomeData(),
      loadAllPgs(),
    ]);
  }

  Future<void> loadHomeData() async {
    _isLoadingHome = true;
    _homeError = null;
    _recommendationsError = null;
    notifyListeners();

    try {
      final Future<PgListResult> recentFuture = _pgService.getAllPgs(
        filter: const PgFilter(sort: 'newest'),
        limit: 10,
      );

      final Future<List<PgModel>> nearbyFuture = _selectedLocation.hasCoordinates
          ? _pgService.getNearbyPgs(
              latitude: _selectedLocation.latitude!,
              longitude: _selectedLocation.longitude!,
              radiusKm: 15,
            )
          : _pgService
              .getAllPgs(
                filter: PgFilter(location: _selectedLocation.label),
                limit: 10,
              )
              .then((PgListResult res) => res.pgs);

      final Future<RecommendationFeedResult?> recommendationsFuture =
          _fetchRecommendationsSafely();

      final List<dynamic> results = await Future.wait<dynamic>(<Future<dynamic>>[
        recentFuture,
        nearbyFuture,
        recommendationsFuture,
      ]);

      final PgListResult recentResult = results[0] as PgListResult;
      final List<PgModel> nearbyResult = results[1] as List<PgModel>;
      final RecommendationFeedResult? feed =
          results[2] as RecommendationFeedResult?;

      _recentPgs = recentResult.pgs;
      _nearbyPgs = nearbyResult;

      if (feed != null) {
        _smartRecommendations = feed.recommendations;
        _recommendationPreferences = feed.preferences;
      } else {
        _smartRecommendations =
            _deriveLocalRecommendations(recentResult.pgs, nearbyResult);
      }
      _recommendedPgs = _smartRecommendations
          .map((RecommendedPg item) => item.pg)
          .toList();
    } on ApiException catch (error) {
      _homeError = error.message;
    } catch (_) {
      _homeError = 'Unable to load PG listings right now.';
    } finally {
      _isLoadingHome = false;
      notifyListeners();
    }
  }

  Future<RecommendationFeedResult?> _fetchRecommendationsSafely() async {
    try {
      return await _pgService.getRecommendations(
        latitude: _selectedLocation.latitude,
        longitude: _selectedLocation.longitude,
        limit: 10,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 404 || error.statusCode == 403) {
        return null;
      }
      _recommendationsError = error.message;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshRecommendations() async {
    _isLoadingRecommendations = true;
    _recommendationsError = null;
    notifyListeners();

    try {
      final RecommendationFeedResult feed =
          await _pgService.getRecommendations(
        latitude: _selectedLocation.latitude,
        longitude: _selectedLocation.longitude,
        limit: 10,
      );
      _smartRecommendations = feed.recommendations;
      _recommendationPreferences = feed.preferences;
      _recommendedPgs = _smartRecommendations
          .map((RecommendedPg item) => item.pg)
          .toList();
    } on ApiException catch (error) {
      _recommendationsError = error.message;
    } catch (_) {
      _recommendationsError = 'Unable to load recommendations right now.';
    } finally {
      _isLoadingRecommendations = false;
      notifyListeners();
    }
  }

  Future<bool> saveRecommendationPreferences(
    RecommendationPreferences preferences,
  ) async {
    _isSavingPreferences = true;
    _preferencesError = null;
    notifyListeners();

    try {
      _recommendationPreferences =
          await _pgService.updateRecommendationPreferences(preferences);
      await refreshRecommendations();
      return true;
    } on ApiException catch (error) {
      _preferencesError = error.message;
      return false;
    } catch (_) {
      _preferencesError = 'Failed to save recommendation preferences.';
      return false;
    } finally {
      _isSavingPreferences = false;
      notifyListeners();
    }
  }

  Future<bool> resetRecommendationPreferences() async {
    _isSavingPreferences = true;
    _preferencesError = null;
    notifyListeners();

    try {
      _recommendationPreferences =
          await _pgService.updateRecommendationPreferences(
        const RecommendationPreferences(),
        reset: true,
      );
      await refreshRecommendations();
      return true;
    } on ApiException catch (error) {
      _preferencesError = error.message;
      return false;
    } catch (_) {
      _preferencesError = 'Failed to reset recommendation preferences.';
      return false;
    } finally {
      _isSavingPreferences = false;
      notifyListeners();
    }
  }

  Future<void> loadAllPgs({PgFilter? overrideFilter}) async {
    if (overrideFilter != null) {
      _filter = overrideFilter;
    }

    _isLoadingList = true;
    _listError = null;
    notifyListeners();

    try {
      final PgListResult result = await _pgService.getAllPgs(
        filter: _filter,
        page: 1,
        limit: 20,
      );
      _allPgs = result.pgs;
      _currentPage = result.page;
      _totalPages = result.totalPages;
      _totalPgsCount = result.total;
    } on ApiException catch (error) {
      _listError = error.message;
    } catch (_) {
      _listError = 'Unable to fetch PG listings.';
    } finally {
      _isLoadingList = false;
      notifyListeners();
    }
  }

  Future<void> loadMorePgs() async {
    if (_isLoadingMore || _isLoadingList || !hasMorePgs) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final PgListResult result = await _pgService.getAllPgs(
        filter: _filter,
        page: _currentPage + 1,
        limit: 20,
      );
      final Set<String> existingIds =
          _allPgs.map((PgModel pg) => pg.id).toSet();
      final List<PgModel> nextItems = result.pgs
          .where((PgModel pg) => !existingIds.contains(pg.id))
          .toList();
      _allPgs = <PgModel>[..._allPgs, ...nextItems];
      _currentPage = result.page;
      _totalPages = result.totalPages;
      _totalPgsCount = result.total;
    } catch (_) {
      // Preserve loaded items if load-more fails silently
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> updateSearchQuery(String query) {
    return loadAllPgs(overrideFilter: _filter.copyWith(search: query));
  }

  Future<void> applyFilters(PgFilter nextFilter) {
    return loadAllPgs(overrideFilter: nextFilter);
  }

  Future<void> clearFilters() {
    return loadAllPgs(overrideFilter: _filter.cleared());
  }

  Future<void> updateLocation(SelectedLocation location) async {
    _selectedLocation = location;
    notifyListeners();

    if (_activeUserId != null) {
      await _preferencesService.saveSelectedLocation(_activeUserId!, location);
    }

    await loadHomeData();
  }

  Future<void> loadPgDetails(String pgId) async {
    _isLoadingDetails = true;
    _selectedPg = null;
    _detailsError = null;
    _selectedPgReviews = <ReviewModel>[];
    _selectedPgReviewSummary =
        const ReviewSummary(averageRating: 0, totalReviews: 0);
    _reviewsError = null;
    _reviewActionError = null;
    notifyListeners();

    try {
      final PgModel pg = await _pgService.getPgById(pgId);
      _selectedPg = pg;
      _selectedPgReviewSummary = ReviewSummary(
        averageRating: pg.averageRating,
        totalReviews: pg.totalReviews,
      );
    } on ApiException catch (error) {
      _detailsError = error.message;
    } catch (_) {
      _detailsError = 'Unable to load PG details.';
    } finally {
      _isLoadingDetails = false;
      notifyListeners();
    }

    if (_selectedPg != null) {
      await loadReviewsForPg(pgId);
    }
  }

  Future<void> loadReviewsForPg(String pgId) async {
    _isLoadingReviews = true;
    _reviewsError = null;
    notifyListeners();

    try {
      final PgReviewsResponse res = await _reviewService.getReviewsForPg(pgId);
      _selectedPgReviews = res.reviews;
      _selectedPgReviewSummary = res.summary;
      _syncPgRatingCache(pgId, res.summary);
    } on ApiException catch (error) {
      _reviewsError = error.message;
    } catch (_) {
      _reviewsError = 'Unable to load reviews right now.';
    } finally {
      _isLoadingReviews = false;
      notifyListeners();
    }
  }

  Future<bool> addReview({
    required String pgId,
    required int rating,
    required String comment,
  }) async {
    if (_isSubmittingReview) return false;

    _isSubmittingReview = true;
    _reviewActionError = null;
    notifyListeners();

    try {
      final ReviewMutationResult res = await _reviewService.addReview(
        pgId: pgId,
        rating: rating,
        comment: comment,
      );
      _selectedPgReviewSummary = res.summary;
      _syncPgRatingCache(pgId, res.summary);
      if (res.review != null) {
        _selectedPgReviews = <ReviewModel>[
          res.review!,
          ..._selectedPgReviews.where((ReviewModel r) => r.id != res.review!.id),
        ];
      }
      await loadReviewsForPg(pgId);
      return true;
    } on ApiException catch (error) {
      _reviewActionError = error.message;
      return false;
    } catch (_) {
      _reviewActionError = 'Unable to submit your review. Please try again.';
      return false;
    } finally {
      _isSubmittingReview = false;
      notifyListeners();
    }
  }

  Future<bool> updateReview({
    required String pgId,
    required String reviewId,
    required int rating,
    required String comment,
  }) async {
    if (_isSubmittingReview) return false;

    _isSubmittingReview = true;
    _reviewActionError = null;
    notifyListeners();

    try {
      final ReviewMutationResult res = await _reviewService.updateReview(
        reviewId: reviewId,
        rating: rating,
        comment: comment,
      );
      _selectedPgReviewSummary = res.summary;
      _syncPgRatingCache(pgId, res.summary);
      await loadReviewsForPg(pgId);
      return true;
    } on ApiException catch (error) {
      _reviewActionError = error.message;
      return false;
    } catch (_) {
      _reviewActionError = 'Unable to update your review. Please try again.';
      return false;
    } finally {
      _isSubmittingReview = false;
      notifyListeners();
    }
  }

  Future<bool> deleteReview({
    required String pgId,
    required String reviewId,
  }) async {
    if (_deletingReviewId != null) return false;

    _deletingReviewId = reviewId;
    _reviewActionError = null;
    notifyListeners();

    try {
      final ReviewMutationResult res =
          await _reviewService.deleteReview(reviewId);
      _selectedPgReviews = _selectedPgReviews
          .where((ReviewModel r) => r.id != reviewId)
          .toList();
      _selectedPgReviewSummary = res.summary;
      _syncPgRatingCache(pgId, res.summary);
      await loadReviewsForPg(pgId);
      return true;
    } on ApiException catch (error) {
      _reviewActionError = error.message;
      return false;
    } catch (_) {
      _reviewActionError = 'Unable to delete your review. Please try again.';
      return false;
    } finally {
      _deletingReviewId = null;
      notifyListeners();
    }
  }

  void _syncPgRatingCache(String pgId, ReviewSummary summary) {
    if (_selectedPg?.id == pgId) {
      _selectedPg = _selectedPg!.copyWithRating(
        averageRating: summary.averageRating,
        totalReviews: summary.totalReviews,
      );
    }

    _allPgs = _replacePgRating(_allPgs, pgId, summary);
    _nearbyPgs = _replacePgRating(_nearbyPgs, pgId, summary);
    _recentPgs = _replacePgRating(_recentPgs, pgId, summary);
    _recommendedPgs = _replacePgRating(_recommendedPgs, pgId, summary);
  }

  List<PgModel> _replacePgRating(
    List<PgModel> list,
    String pgId,
    ReviewSummary summary,
  ) {
    return list
        .map(
          (PgModel item) => item.id == pgId
              ? item.copyWithRating(
                  averageRating: summary.averageRating,
                  totalReviews: summary.totalReviews,
                )
              : item,
        )
        .toList();
  }

  void reset() {
    _activeUserId = null;
    _userGender = null;
    _selectedLocation = SelectedLocation.defaultLocation;
    _filter = const PgFilter();
    _nearbyPgs = <PgModel>[];
    _recentPgs = <PgModel>[];
    _recommendedPgs = <PgModel>[];
    _smartRecommendations = <RecommendedPg>[];
    _recommendationPreferences = const RecommendationPreferences();
    _allPgs = <PgModel>[];
    _currentPage = 1;
    _totalPages = 1;
    _totalPgsCount = 0;
    _isLoadingMore = false;
    _isLoadingRecommendations = false;
    _isSavingPreferences = false;
    _isLoadingReviews = false;
    _isSubmittingReview = false;
    _deletingReviewId = null;
    _comparePgs.clear();
    _selectedPg = null;
    _selectedPgReviews = <ReviewModel>[];
    _selectedPgReviewSummary =
        const ReviewSummary(averageRating: 0, totalReviews: 0);
    _homeError = null;
    _recommendationsError = null;
    _preferencesError = null;
    _listError = null;
    _detailsError = null;
    _reviewsError = null;
    _reviewActionError = null;
    notifyListeners();
  }

  List<RecommendedPg> _deriveLocalRecommendations(
    List<PgModel> recent,
    List<PgModel> nearby,
  ) {
    final Map<String, PgModel> combined = <String, PgModel>{};
    for (final PgModel pg in <PgModel>[...nearby, ...recent]) {
      if (pg.isActive) {
        combined[pg.id] = pg;
      }
    }

    final List<PgModel> pool = combined.values.toList();
    final List<PgModel> genderMatched = pool.where((PgModel pg) {
      if (_userGender == 'male') {
        return pg.genderType == 'boys' || pg.genderType == 'unisex';
      }
      if (_userGender == 'female') {
        return pg.genderType == 'girls' || pg.genderType == 'unisex';
      }
      return true;
    }).toList();

    final List<PgModel> target = genderMatched.isNotEmpty ? genderMatched : pool;
    target.sort((PgModel a, PgModel b) => a.rent.minimum.compareTo(b.rent.minimum));

    return target.take(8).map((PgModel pg) {
      final List<String> reasons = <String>[];
      int score = 70;
      if (pg.distanceKm != null && pg.distanceKm! <= 5) {
        reasons.add('Near your selected area');
        score += 15;
      }
      if (_userGender == 'male' &&
          (pg.genderType == 'boys' || pg.genderType == 'unisex')) {
        reasons.add('Suitable for ${pg.genderLabel} accommodation');
        score += 10;
      } else if (_userGender == 'female' &&
          (pg.genderType == 'girls' || pg.genderType == 'unisex')) {
        reasons.add('Suitable for ${pg.genderLabel} accommodation');
        score += 10;
      }
      if (reasons.isEmpty) {
        reasons.add('Active PG listing available');
      }
      final int clamped = score.clamp(0, 100);
      return RecommendedPg(
        pg: pg,
        relevanceScore: clamped,
        matchLabel: clamped >= 85
            ? 'Top Match'
            : clamped >= 70
                ? 'Great Match'
                : 'Good Match',
        reasons: reasons,
      );
    }).toList();
  }
}
