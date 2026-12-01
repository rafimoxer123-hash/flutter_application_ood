/// In-memory buyer session. Tokens are intentionally not stored in plain
/// SharedPreferences; add secure storage when the app's release auth flow is
/// configured.
class AuthSession {
  AuthSession._();

  static final AuthSession instance = AuthSession._();

  String? _token;
  Map<String, dynamic>? _user;

  String? get token => _token;
  Map<String, dynamic>? get user => _user;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;

  void start({required String token, required Map<String, dynamic> user}) {
    _token = token;
    _user = Map.unmodifiable(user);
  }

  void clear() {
    _token = null;
    _user = null;
  }
}
