/// API address for local development.
/// Override for a physical phone or another machine with:
/// --dart-define=API_BASE_URL=http://192.168.x.x:5000
class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000',
  );
}
