import 'package:flutter/foundation.dart';

/// API address for local development.
///
/// Override for a physical phone or another machine with:
/// --dart-define=API_BASE_URL=http://192.168.x.x:5000
///
/// Without an override:
/// - Web (flutter run -d chrome): the backend on the same host that serves
///   the app, port 5000 — e.g. http://localhost:5000 when the app is opened at
///   `http://localhost:<any port>`.
/// - Android emulator: http://10.0.2.2:5000 (the emulator's alias for the
///   development computer).
class ApiConfig {
  ApiConfig._();

  static const String _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    if (kIsWeb) {
      final host = Uri.base.host.isEmpty ? 'localhost' : Uri.base.host;
      return 'http://$host:5000';
    }
    return 'http://10.0.2.2:5000';
  }
}
