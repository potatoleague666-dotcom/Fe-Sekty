import 'dart:io' show Platform;

/// Backend connection settings (development).
///
/// Override at run time without touching the code:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:5000
/// (use that for a real phone: the PC's LAN IP, backend started with
///  --urls http://0.0.0.0:5000 and the firewall port opened).
abstract final class ApiConfig {
  static const String _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    // Android emulator reaches the PC through 10.0.2.2, iOS simulator via localhost.
    return Platform.isAndroid ? 'http://10.0.2.2:5000' : 'http://localhost:5000';
  }

  static const String clientId = 'FeSekty_Mobile';
  static const String scope =
      'openid profile email roles offline_access FeSekty';

  static const String pingPath = '/api/mobile/v1/system/ping';
  static const String registerPath = '/api/mobile/v1/auth/register';
  static const String tokenPath = '/connect/token';
  static const String mePath = '/api/mobile/v1/profile/me';
}
