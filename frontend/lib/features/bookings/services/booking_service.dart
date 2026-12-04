import 'package:dio/dio.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../models/booking_model.dart';

/// REST API client wrapper for PG booking & enquiry requests.
class BookingService {
  BookingService(this._apiClient);

  final ApiClient _apiClient;

  Future<BookingModel> createBooking({
    required String pgId,
    required DateTime moveInDate,
    required String duration,
    String message = '',
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.bookings,
      data: <String, dynamic>{
        'pgId': pgId,
        'moveInDate': moveInDate.toIso8601String().split('T').first,
        'duration': duration.trim(),
        'message': message.trim(),
      },
    );

    final Map<String, dynamic> data = _extractData(response.data);
    final dynamic rawBooking = data['booking'];
    if (rawBooking is Map<String, dynamic>) {
      return BookingModel.fromJson(rawBooking);
    }
    throw const ApiException(message: 'Unexpected booking response format');
  }

  Future<List<BookingModel>> getMyBookings({BookingStatus? status}) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.myBookings,
      queryParameters: status != null
          ? <String, dynamic>{'status': status.apiValue}
          : null,
    );

    final Map<String, dynamic> data = _extractData(response.data);
    final dynamic rawList = data['bookings'];
    if (rawList is! List) return <BookingModel>[];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(BookingModel.fromJson)
        .toList();
  }

  Future<OwnerBookingsResult> getOwnerBookings({
    BookingStatus? status,
    String? pgId,
  }) async {
    final Map<String, dynamic> query = <String, dynamic>{
      if (status != null) 'status': status.apiValue,
      if (pgId != null && pgId.isNotEmpty) 'pgId': pgId,
    };

    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.ownerBookings,
      queryParameters: query.isEmpty ? null : query,
    );

    final Map<String, dynamic> data = _extractData(response.data);
    final dynamic rawList = data['bookings'];
    final List<BookingModel> bookings = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(BookingModel.fromJson)
            .toList()
        : <BookingModel>[];

    final BookingCounts counts = BookingCounts.fromJson(
      data['counts'] is Map<String, dynamic>
          ? data['counts'] as Map<String, dynamic>
          : null,
    );

    return OwnerBookingsResult(bookings: bookings, counts: counts);
  }

  Future<BookingModel> updateBookingStatus({
    required String bookingId,
    required BookingStatus status,
    String? ownerResponseNote,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.patch<Map<String, dynamic>>(
      ApiEndpoints.bookingStatus(bookingId),
      data: <String, dynamic>{
        'status': status.apiValue,
        if (ownerResponseNote != null && ownerResponseNote.trim().isNotEmpty)
          'ownerResponseNote': ownerResponseNote.trim(),
      },
    );

    final Map<String, dynamic> data = _extractData(response.data);
    final dynamic rawBooking = data['booking'];
    if (rawBooking is Map<String, dynamic>) {
      return BookingModel.fromJson(rawBooking);
    }
    throw const ApiException(message: 'Unexpected booking update response');
  }

  Map<String, dynamic> _extractData(Map<String, dynamic>? body) {
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw const ApiException(message: 'Unexpected response format from server');
  }
}
