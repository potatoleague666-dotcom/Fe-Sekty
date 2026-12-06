import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:project/services/api_config.dart';
import 'package:project/services/auth_service.dart';

/// Typed access to the authenticated Fe Sekty mobile business API.
///
/// The backend remains the source of truth. This service does not keep trip,
/// booking, student-profile, or notification data in local storage.
class TripService {
  TripService._();

  static final TripService instance = TripService._();

  static const String _accessTokenKey = 'access_token';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 20),
      headers: const {'Accept-Language': 'en'},
    ),
  );

  Future<Map<String, String>> _headers() async {
    final token = await _storage.read(key: _accessTokenKey);
    if (token == null || token.isEmpty) {
      throw const TripApiException(
        'NOT_AUTHENTICATED',
        'Please sign in before using this feature.',
        401,
      );
    }
    return {'Authorization': 'Bearer $token'};
  }

  Future<T> _withRefresh<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 &&
          await AuthService.instance.refresh()) {
        try {
          return await request();
        } on DioException catch (retryError) {
          throw _toTripException(retryError);
        }
      }
      throw _toTripException(error);
    }
  }

  TripApiException _toTripException(DioException error) {
    final status = error.response?.statusCode;
    final body = error.response?.data;
    String? code;
    String? message;

    if (body is Map) {
      final apiError = body['error'];
      if (apiError is Map) {
        code = apiError['code']?.toString();
        message = apiError['message']?.toString();
      } else {
        code = body['code']?.toString();
        message = body['message']?.toString();
      }
    }

    if (error.response == null) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return const TripApiException(
          'TIMEOUT',
          'The server did not respond in time. Please try again.',
          0,
        );
      }
      if (error.type == DioExceptionType.connectionError) {
        return TripApiException(
          'NETWORK_ERROR',
          'Cannot connect to the server at ${ApiConfig.baseUrl}.',
          0,
        );
      }
    }

    return TripApiException(
      code ?? 'REQUEST_FAILED',
      message ?? 'The request could not be completed. Please try again.',
      status ?? 0,
    );
  }

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    return _withRefresh(() async {
      final response = await _dio.get(
        path,
        queryParameters: query,
        options: Options(headers: await _headers()),
      );
      return _asMap(response.data);
    });
  }

  Future<Map<String, dynamic>> _post(
    String path, {
    Object? data,
  }) async {
    return _withRefresh(() async {
      final response = await _dio.post(
        path,
        data: data,
        options: Options(headers: await _headers()),
      );
      return _asMap(response.data);
    });
  }

  Future<Map<String, dynamic>> _put(
    String path, {
    Object? data,
  }) async {
    return _withRefresh(() async {
      final response = await _dio.put(
        path,
        data: data,
        options: Options(headers: await _headers()),
      );
      return _asMap(response.data);
    });
  }

  Future<Map<String, dynamic>> _upload(
    String path,
    File file, {
    String fieldName = 'file',
  }) async {
    return _withRefresh(() async {
      final form = FormData.fromMap({
        fieldName: await MultipartFile.fromFile(
          file.path,
          filename: file.uri.pathSegments.isNotEmpty
              ? file.uri.pathSegments.last
              : 'upload',
        ),
      });
      final response = await _dio.post(
        path,
        data: form,
        options: Options(
          headers: await _headers(),
          contentType: Headers.multipartFormDataContentType,
        ),
      );
      return _asMap(response.data);
    });
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is! Map) return <String, dynamic>{};
    final map = value is Map<String, dynamic>
        ? value
        : value.map((key, item) => MapEntry(key.toString(), item));
    final payload = map['data'];
    if (map['success'] == true && payload is Map) {
      return payload is Map<String, dynamic>
          ? payload
          : payload.map((key, item) => MapEntry(key.toString(), item));
    }
    return map;
  }

  List<Map<String, dynamic>> _asList(dynamic value) {
    final raw = value is Map ? value['data'] : value;
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw.map((item) => _asMap(item)).toList();
  }

  // -----------------------------------------------------------------------
  // Student profile and verification

  Future<Map<String, dynamic>> getMyProfile() =>
      _get('/api/mobile/v1/profile/details');

  Future<Map<String, dynamic>> updateMyProfile({
    required String university,
    required String studentId,
  }) =>
      _put(
        '/api/mobile/v1/profile/details',
        data: {
          'university': university.trim(),
          'studentId': studentId.trim(),
        },
      );

  Future<Map<String, dynamic>> uploadProfilePhoto(File imageFile) =>
      _upload('/api/mobile/v1/profile/photo', imageFile);

  // -----------------------------------------------------------------------
  // Driver application

  Future<Map<String, dynamic>> submitDriverApplication({
    required String licenseNumber,
    required String vehicleMakeModel,
    required String vehiclePlateNumber,
    required int seats,
  }) =>
      _post(
        '/api/mobile/v1/driver-applications',
        data: {
          'licenseNumber': licenseNumber.trim(),
          'vehicleMakeModel': vehicleMakeModel.trim(),
          'vehiclePlateNumber': vehiclePlateNumber.trim(),
          'seats': seats,
        },
      );

  Future<Map<String, dynamic>> getMyDriverApplication() =>
      _get('/api/mobile/v1/driver-applications/mine');

  // -----------------------------------------------------------------------
  // Trips

  Future<List<Map<String, dynamic>>> searchTrips({
    String? query,
    DateTime? date,
    int seats = 1,
    int page = 1,
    int pageSize = 20,
  }) async {
    final response = await _get(
      '/api/mobile/v1/trips',
      query: {
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        if (date != null) 'date': date.toUtc().toIso8601String(),
        'seats': seats,
        'page': page,
        'pageSize': pageSize,
      },
    );
    return _asList(response);
  }

  Future<Map<String, dynamic>> getTrip(String tripId) =>
      _get('/api/mobile/v1/trips/$tripId');

  Future<Map<String, dynamic>> createTrip({
    String? routeId,
    required String origin,
    required String destination,
    String? pickupNotes,
    String? notes,
    required DateTime departureAt,
    required int seats,
    required num pricePerSeat,
  }) =>
      _post(
        '/api/mobile/v1/trips',
        data: {
          if (routeId != null && routeId.isNotEmpty) 'routeId': routeId,
          'origin': origin.trim(),
          'destination': destination.trim(),
          if (pickupNotes != null && pickupNotes.trim().isNotEmpty)
            'pickupNotes': pickupNotes.trim(),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          'departureAtUtc': departureAt.toUtc().toIso8601String(),
          'seats': seats,
          'pricePerSeat': pricePerSeat,
        },
      );

  Future<List<Map<String, dynamic>>> getMyTrips() async =>
      _asList(await _get('/api/mobile/v1/trips/mine'));

  Future<Map<String, dynamic>> startTrip(String tripId) =>
      _post('/api/mobile/v1/trips/$tripId/start');

  Future<Map<String, dynamic>> updateTripLocation({
    required String tripId,
    required double latitude,
    required double longitude,
  }) =>
      _post(
        '/api/mobile/v1/trips/$tripId/location',
        data: {'latitude': latitude, 'longitude': longitude},
      );

  Future<Map<String, dynamic>> completeTrip(String tripId) =>
      _post('/api/mobile/v1/trips/$tripId/complete');

  Future<Map<String, dynamic>> cancelMyTrip(String tripId) =>
      _post('/api/mobile/v1/trips/$tripId/cancel');

  // -----------------------------------------------------------------------
  // Booking and driver responses

  Future<Map<String, dynamic>> createBooking({
    required String tripId,
    int seats = 1,
    required String pickupLocation,
    String? dropoffLocation,
  }) =>
      _post(
        '/api/mobile/v1/bookings',
        data: {
          'tripId': tripId,
          'seats': seats,
          'pickupLocation': pickupLocation.trim(),
          if (dropoffLocation != null && dropoffLocation.trim().isNotEmpty)
            'dropoffLocation': dropoffLocation.trim(),
        },
      );

  Future<List<Map<String, dynamic>>> getMyBookings() async =>
      _asList(await _get('/api/mobile/v1/bookings/mine'));

  Future<List<Map<String, dynamic>>> getTripRequests(String tripId) async =>
      _asList(await _get('/api/mobile/v1/trips/$tripId/requests'));

  Future<Map<String, dynamic>> respondToBooking({
    required String bookingId,
    required bool accept,
    String? reason,
  }) =>
      _post(
        '/api/mobile/v1/bookings/$bookingId/respond',
        data: {
          'decision': accept ? 'accept' : 'reject',
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );

  Future<Map<String, dynamic>> cancelBooking(String bookingId) =>
      _post('/api/mobile/v1/bookings/$bookingId/cancel');

  // -----------------------------------------------------------------------
  // Notifications, complaints, reviews and safety

  Future<List<Map<String, dynamic>>> getMyNotifications({int limit = 50}) async =>
      _asList(await _get(
        '/api/mobile/v1/notifications',
        query: {'limit': limit},
      ));

  Future<Map<String, dynamic>> markNotificationRead(String notificationId) =>
      _post('/api/mobile/v1/notifications/$notificationId/read');

  Future<Map<String, dynamic>> createComplaint({
    required String subject,
    required String description,
    String? againstUserId,
    String? tripId,
    String? bookingId,
  }) =>
      _post(
        '/api/mobile/v1/complaints',
        data: {
          'subject': subject.trim(),
          'description': description.trim(),
          if (againstUserId != null) 'againstUserId': againstUserId,
          if (tripId != null) 'tripId': tripId,
          if (bookingId != null) 'bookingId': bookingId,
        },
      );

  Future<Map<String, dynamic>> createReview({
    required String tripId,
    required int rating,
    required String comment,
    String? targetUserId,
  }) =>
      _post(
        '/api/mobile/v1/reviews',
        data: {
          'tripId': tripId,
          'rating': rating,
          'comment': comment.trim(),
          if (targetUserId != null && targetUserId.isNotEmpty)
            'targetUserId': targetUserId,
        },
      );

  Future<Map<String, dynamic>> requestEmergencyHelp({
    String? tripId,
    required double latitude,
    required double longitude,
    String? message,
  }) =>
      _post(
        '/api/mobile/v1/emergency',
        data: {
          if (tripId != null) 'tripId': tripId,
          'latitude': latitude,
          'longitude': longitude,
          if (message != null && message.trim().isNotEmpty)
            'message': message.trim(),
        },
      );
}

class TripApiException implements Exception {
  final String code;
  final String message;
  final int statusCode;

  const TripApiException(this.code, this.message, this.statusCode);

  @override
  String toString() => message;
}
