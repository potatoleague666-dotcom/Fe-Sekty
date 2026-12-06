import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:project/services/api_config.dart';

/// Result of an auth call. [error] == null means success.
class AuthResult {
  final String? error;
  final Map<String, dynamic>? data;

  const AuthResult.ok([this.data]) : error = null;
  const AuthResult.fail(this.error) : data = null;

  bool get isSuccess => error == null;
}

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';
  static const _kExpiresAt = 'expires_at';

  final _storage = const FlutterSecureStorage();

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      headers: {'Accept-Language': 'en'},
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );

  // ---------------------------------------------------------------- ping
  Future<AuthResult> ping() async {
    try {
      final r = await _dio.get(ApiConfig.pingPath);
      return AuthResult.ok(Map<String, dynamic>.from(r.data));
    } on DioException catch (e) {
      return AuthResult.fail(_apiError(e));
    }
  }

  // ------------------------------------------------------------ register
  /// The app has no separate username field, so the e-mail is used as the
  /// username. That also makes a duplicate e-mail fail with "already taken".
  Future<AuthResult> register({
    required String firstName,
    required String lastName,
    required String phone,
    required String email,
    required String password,
  }) async {
    try {
      final r = await _dio.post(
        '/api/v1/auth/register',
        data: {
          'fullName': '$firstName $lastName'.trim(),
          'email': email.trim().toLowerCase(),
          'phone': phone.trim(),
          'password': password,
        },
      );
      final response = Map<String, dynamic>.from(r.data as Map);
      final data = response['data'];
      return AuthResult.ok(
        data is Map
            ? Map<String, dynamic>.from(data)
            : response,
      );
    } on DioException catch (e) {
      return AuthResult.fail(_apiError(e));
    }
  }

  // ------------------------------------------------------- password reset

  Future<AuthResult> checkPasswordResetEmail(String email) async {
    try {
      final r = await _dio.post(
        '/api/v1/auth/password/check-email',
        data: {'email': email.trim()},
      );
      return AuthResult.ok(_unwrapResponse(r.data));
    } on DioException catch (e) {
      return AuthResult.fail(_apiError(e));
    }
  }

  Future<AuthResult> sendPasswordResetCode(String email) async {
    try {
      final r = await _dio.post(
        '/api/v1/auth/password/send-code',
        data: {'email': email.trim()},
      );
      return AuthResult.ok(_unwrapResponse(r.data));
    } on DioException catch (e) {
      return AuthResult.fail(_apiError(e));
    }
  }

  Future<AuthResult> verifyPasswordResetCode({
    required String email,
    required String code,
  }) async {
    try {
      final r = await _dio.post(
        '/api/v1/auth/password/verify-code',
        data: {'email': email.trim(), 'code': code.trim()},
      );
      return AuthResult.ok(_unwrapResponse(r.data));
    } on DioException catch (e) {
      return AuthResult.fail(_apiError(e));
    }
  }

  Future<AuthResult> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    try {
      final r = await _dio.post(
        '/api/v1/auth/password/reset',
        data: {'resetToken': resetToken, 'newPassword': newPassword},
      );
      return AuthResult.ok(_unwrapResponse(r.data));
    } on DioException catch (e) {
      return AuthResult.fail(_apiError(e));
    }
  }

  Map<String, dynamic>? _unwrapResponse(dynamic value) {
    if (value is! Map) return null;
    final data = value['data'];
    if (data is Map) return Map<String, dynamic>.from(data);
    return Map<String, dynamic>.from(value);
  }

  // --------------------------------------------------------------- login
  Future<AuthResult> login(String userNameOrEmail, String password) async {
    try {
      final r = await _dio.post(
        ApiConfig.tokenPath,
        data: {
          'grant_type': 'password',
          'client_id': ApiConfig.clientId,
          'username': userNameOrEmail,
          'password': password,
          'scope': ApiConfig.scope,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      await _saveTokens(Map<String, dynamic>.from(r.data));
      return const AuthResult.ok();
    } on DioException catch (e) {
      return AuthResult.fail(_oauthError(e));
    }
  }

  // ------------------------------------------------------------- refresh
  /// Returns true if a new token pair was obtained and stored.
  Future<bool> refresh() async {
    final refreshToken = await _storage.read(key: _kRefresh);
    if (refreshToken == null) return false;
    try {
      final r = await _dio.post(
        ApiConfig.tokenPath,
        data: {
          'grant_type': 'refresh_token',
          'client_id': ApiConfig.clientId,
          'refresh_token': refreshToken,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      // The server rotates the refresh token: always store the new one.
      await _saveTokens(Map<String, dynamic>.from(r.data));
      return true;
    } on DioException {
      await logout();
      return false;
    }
  }

  // ------------------------------------------------------------------ me
  /// Current user. On 401 it refreshes once and retries once.
  Future<AuthResult> me() async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await _storage.read(key: _kAccess);
      if (token == null) return const AuthResult.fail('Not logged in');
      try {
        final r = await _dio.get(
          ApiConfig.mePath,
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        return AuthResult.ok(Map<String, dynamic>.from(r.data));
      } on DioException catch (e) {
        if (e.response?.statusCode == 401 && attempt == 0 && await refresh()) {
          continue;
        }
        return AuthResult.fail(_apiError(e));
      }
    }
    return const AuthResult.fail('Session expired');
  }

  Future<bool> hasSession() async =>
      (await _storage.read(key: _kRefresh)) != null;

  Future<void> logout() => _storage.deleteAll();

  // ------------------------------------------------------------- helpers
  Future<void> _saveTokens(Map<String, dynamic> d) async {
    await _storage.write(key: _kAccess, value: d['access_token'] as String);
    final refresh = d['refresh_token'] as String?;
    if (refresh != null) await _storage.write(key: _kRefresh, value: refresh);
    final expiresIn = (d['expires_in'] as num?)?.toInt() ?? 3600;
    await _storage.write(
      key: _kExpiresAt,
      value: DateTime.now().add(Duration(seconds: expiresIn)).toIso8601String(),
    );
  }

  /// Errors of /api/mobile/* : {"error":{"message":..,"validationErrors":[..]}}
  String _apiError(DioException e) {
    final net = _networkError(e);
    if (net != null) return net;
    final data = e.response?.data;
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      final msg = err['message']?.toString() ?? 'Request failed';
      final details = err['validationErrors'];
      if (details is List && details.isNotEmpty) {
        final fields = details
            .map((v) => (v is Map ? v['message'] : null)?.toString())
            .whereType<String>()
            .join('\n');
        if (fields.isNotEmpty) return fields;
      }
      return msg;
    }
    if (e.response?.statusCode == 401) return 'Unauthorized';
    return 'Server error (${e.response?.statusCode ?? 'unknown'})';
  }

  /// Errors of /connect/token : {"error":"invalid_grant","error_description":..}
  String _oauthError(DioException e) {
    final net = _networkError(e);
    if (net != null) return net;
    final data = e.response?.data;
    if (data is Map && data['error_description'] != null) {
      return data['error_description'].toString();
    }
    if (data is Map && data['error'] != null) return data['error'].toString();
    return 'Server error (${e.response?.statusCode ?? 'unknown'})';
  }

  String? _networkError(DioException e) {
    if (e.response != null) return null;
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'Connection timed out. Is the backend running?';
      case DioExceptionType.connectionError:
        return 'Cannot reach the server at ${ApiConfig.baseUrl}';
      default:
        return 'Network error: ${e.message}';
    }
  }
}
