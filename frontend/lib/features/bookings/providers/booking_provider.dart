import 'package:flutter/foundation.dart';

import '../../../core/constants/user_role.dart';
import '../../../core/errors/api_exception.dart';
import '../../auth/models/user_model.dart';
import '../models/booking_model.dart';
import '../services/booking_service.dart';

/// Holds state for both user booking enquiries and PG owner booking requests.
class BookingProvider extends ChangeNotifier {
  BookingProvider({required BookingService bookingService})
      : _bookingService = bookingService;

  final BookingService _bookingService;

  String? _activeUserId;
  List<BookingModel> _myBookings = <BookingModel>[];
  List<BookingModel> _ownerBookings = <BookingModel>[];
  BookingCounts _ownerCounts = const BookingCounts();

  bool _isLoadingMyBookings = false;
  bool _isLoadingOwnerBookings = false;
  bool _isSubmitting = false;
  String? _updatingBookingId;

  String? _myBookingsError;
  String? _ownerBookingsError;
  String? _actionError;

  List<BookingModel> get myBookings =>
      List<BookingModel>.unmodifiable(_myBookings);
  List<BookingModel> get ownerBookings =>
      List<BookingModel>.unmodifiable(_ownerBookings);
  BookingCounts get ownerCounts => _ownerCounts;

  bool get isLoadingMyBookings => _isLoadingMyBookings;
  bool get isLoadingOwnerBookings => _isLoadingOwnerBookings;
  bool get isSubmitting => _isSubmitting;
  String? get updatingBookingId => _updatingBookingId;

  String? get myBookingsError => _myBookingsError;
  String? get ownerBookingsError => _ownerBookingsError;
  String? get actionError => _actionError;

  List<BookingModel> get pendingOwnerBookings => _ownerBookings
      .where((BookingModel b) => b.status == BookingStatus.pending)
      .toList();

  /// Orders owner bookings with pending requests first, followed by recent
  /// accepted, rejected, or cancelled requests so dashboard cards transition
  /// cleanly to status badges after an owner action.
  List<BookingModel> get dashboardOwnerBookings {
    final List<BookingModel> pending = <BookingModel>[];
    final List<BookingModel> responded = <BookingModel>[];
    for (final BookingModel item in _ownerBookings) {
      if (item.isPending) {
        pending.add(item);
      } else {
        responded.add(item);
      }
    }
    return <BookingModel>[...pending, ...responded];
  }

  BookingModel? activeBookingForPg(String pgId) {
    for (final BookingModel item in _myBookings) {
      if (item.pg.id == pgId && item.isPending) {
        return item;
      }
    }
    return null;
  }

  Future<void> initForUser(UserModel user) async {
    if (_activeUserId == user.id) return;
    _activeUserId = user.id;

    if (user.role == UserRole.owner) {
      await loadOwnerBookings();
    } else {
      await loadMyBookings();
    }
  }

  Future<void> loadMyBookings() async {
    if (_isLoadingMyBookings) return;
    _isLoadingMyBookings = true;
    _myBookingsError = null;
    notifyListeners();

    try {
      _myBookings = await _bookingService.getMyBookings();
    } on ApiException catch (error) {
      _myBookingsError = error.message;
    } catch (_) {
      _myBookingsError = 'Unable to load your booking enquiries.';
    } finally {
      _isLoadingMyBookings = false;
      notifyListeners();
    }
  }

  Future<void> loadOwnerBookings() async {
    if (_isLoadingOwnerBookings) return;
    _isLoadingOwnerBookings = true;
    _ownerBookingsError = null;
    notifyListeners();

    try {
      final OwnerBookingsResult res = await _bookingService.getOwnerBookings();
      _ownerBookings = res.bookings;
      _ownerCounts = res.counts;
    } on ApiException catch (error) {
      _ownerBookingsError = error.message;
    } catch (_) {
      _ownerBookingsError = 'Unable to load incoming booking requests.';
    } finally {
      _isLoadingOwnerBookings = false;
      notifyListeners();
    }
  }

  Future<bool> submitBooking({
    required String pgId,
    required DateTime moveInDate,
    required String duration,
    String message = '',
  }) async {
    if (_isSubmitting) return false;

    _isSubmitting = true;
    _actionError = null;
    notifyListeners();

    try {
      final BookingModel created = await _bookingService.createBooking(
        pgId: pgId,
        moveInDate: moveInDate,
        duration: duration,
        message: message,
      );
      _myBookings = <BookingModel>[
        created,
        ..._myBookings.where((BookingModel b) => b.id != created.id),
      ];
      return true;
    } on ApiException catch (error) {
      _actionError = error.message;
      return false;
    } catch (_) {
      _actionError = 'Unable to submit booking enquiry. Please try again.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> cancelBooking(String bookingId) async {
    if (_updatingBookingId != null) return false;

    final int existingIndex =
        _myBookings.indexWhere((BookingModel b) => b.id == bookingId);
    if (existingIndex >= 0 && !_myBookings[existingIndex].isPending) {
      _actionError =
          _alreadyUpdatedMessage(_myBookings[existingIndex].status);
      notifyListeners();
      return false;
    }

    _updatingBookingId = bookingId;
    _actionError = null;
    notifyListeners();

    try {
      final BookingModel updated = await _bookingService.updateBookingStatus(
        bookingId: bookingId,
        status: BookingStatus.cancelled,
      );
      _myBookings = _myBookings
          .map((BookingModel b) => b.id == bookingId ? updated : b)
          .toList();
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 400 ||
          error.statusCode == 404 ||
          error.statusCode == 409) {
        await _syncMyBookingsSilently();
      }
      _actionError = _friendlyBookingError(error);
      return false;
    } catch (_) {
      _actionError = 'Unable to cancel booking enquiry. Please try again.';
      return false;
    } finally {
      _updatingBookingId = null;
      notifyListeners();
    }
  }

  Future<bool> respondToBooking({
    required String bookingId,
    required bool accept,
    String? ownerResponseNote,
  }) async {
    if (_updatingBookingId != null) return false;

    final int existingIndex =
        _ownerBookings.indexWhere((BookingModel b) => b.id == bookingId);
    if (existingIndex >= 0 && !_ownerBookings[existingIndex].isPending) {
      _actionError =
          _alreadyUpdatedMessage(_ownerBookings[existingIndex].status);
      notifyListeners();
      return false;
    }

    _updatingBookingId = bookingId;
    _actionError = null;
    notifyListeners();

    try {
      final BookingModel updated = await _bookingService.updateBookingStatus(
        bookingId: bookingId,
        status: accept ? BookingStatus.accepted : BookingStatus.rejected,
        ownerResponseNote: ownerResponseNote,
      );
      _ownerBookings = _ownerBookings
          .map((BookingModel b) => b.id == bookingId ? updated : b)
          .toList();
      _ownerCounts = _recomputeCounts(_ownerBookings);
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 400 ||
          error.statusCode == 404 ||
          error.statusCode == 409) {
        await _syncOwnerBookingsSilently();
      }
      _actionError = _friendlyBookingError(error, isOwnerAction: true);
      return false;
    } catch (_) {
      _actionError = 'Unable to update booking status. Please try again.';
      return false;
    } finally {
      _updatingBookingId = null;
      notifyListeners();
    }
  }

  Future<void> _syncOwnerBookingsSilently() async {
    try {
      final OwnerBookingsResult res = await _bookingService.getOwnerBookings();
      _ownerBookings = res.bookings;
      _ownerCounts = res.counts;
    } catch (_) {}
  }

  Future<void> _syncMyBookingsSilently() async {
    try {
      _myBookings = await _bookingService.getMyBookings();
    } catch (_) {}
  }

  String _alreadyUpdatedMessage(BookingStatus status) {
    return switch (status) {
      BookingStatus.accepted =>
        'This booking enquiry has already been accepted.',
      BookingStatus.rejected =>
        'This booking enquiry has already been rejected.',
      BookingStatus.cancelled =>
        'This booking enquiry was cancelled by the applicant.',
      BookingStatus.pending =>
        'This booking enquiry has already been updated.',
    };
  }

  String _friendlyBookingError(
    ApiException error, {
    bool isOwnerAction = false,
  }) {
    final String lower = error.message.toLowerCase();
    if (lower.contains('already accepted')) {
      return 'This booking enquiry has already been accepted.';
    }
    if (lower.contains('already rejected')) {
      return 'This booking enquiry has already been rejected.';
    }
    if (lower.contains('already cancelled')) {
      return 'This booking enquiry was already cancelled.';
    }
    if (lower.contains('already') || error.statusCode == 409) {
      return 'This booking enquiry has already been updated. Showing the latest status.';
    }
    if (error.statusCode == 404) {
      return 'This booking enquiry is no longer available.';
    }
    if (error.statusCode == 403) {
      return isOwnerAction
          ? 'You do not have permission to update this booking.'
          : 'You do not have permission to cancel this enquiry.';
    }
    if (error.statusCode == 401) {
      return 'Your session expired. Please sign in again.';
    }
    if (error.statusCode != null && error.statusCode! >= 500) {
      return 'Service is temporarily unavailable. Please try again shortly.';
    }
    return isOwnerAction
        ? 'Could not update booking status. Please try again.'
        : 'Could not cancel booking enquiry. Please try again.';
  }

  BookingCounts _recomputeCounts(List<BookingModel> list) {
    int pending = 0;
    int accepted = 0;
    int rejected = 0;
    int cancelled = 0;
    for (final BookingModel b in list) {
      switch (b.status) {
        case BookingStatus.pending:
          pending++;
        case BookingStatus.accepted:
          accepted++;
        case BookingStatus.rejected:
          rejected++;
        case BookingStatus.cancelled:
          cancelled++;
      }
    }
    return BookingCounts(
      total: list.length,
      pending: pending,
      accepted: accepted,
      rejected: rejected,
      cancelled: cancelled,
    );
  }

  void reset() {
    _activeUserId = null;
    _myBookings = <BookingModel>[];
    _ownerBookings = <BookingModel>[];
    _ownerCounts = const BookingCounts();
    _isLoadingMyBookings = false;
    _isLoadingOwnerBookings = false;
    _isSubmitting = false;
    _updatingBookingId = null;
    _myBookingsError = null;
    _ownerBookingsError = null;
    _actionError = null;
    notifyListeners();
  }
}
