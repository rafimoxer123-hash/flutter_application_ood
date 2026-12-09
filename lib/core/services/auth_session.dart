import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/navigation/browser_session_storage.dart';

/// Buyer session. On native platforms it lives only in memory; tokens are
/// intentionally not stored in plain SharedPreferences (add secure storage
/// when the app's release auth flow is configured).
///
/// On the web it is also kept in window.sessionStorage so a browser refresh
/// does not log the buyer out. sessionStorage is per tab and is normally
/// dropped when the tab is closed, BUT browsers restore it when a closed tab
/// is reopened (Ctrl+Shift+T) or a crashed session is restored — on shared
/// computers buyers should still use "Keluar". Expired tokens are not
/// restored, and the session is cleared when the backend answers 401.
///
/// Listeners are notified when a session starts (login) or ends (logout or a
/// 401 from the backend), e.g. so OrderManager can load or drop server orders.
/// [restore] does not notify; callers start what they need after it.
class AuthSession extends ChangeNotifier {
  AuthSession._();

  static final AuthSession instance = AuthSession._();

  static const String _storageKey = 'ood_buyer_session_v1';

  String? _token;
  Map<String, dynamic>? _user;

  String? get token => _token;
  Map<String, dynamic>? get user => _user;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;

  void start({required String token, required Map<String, dynamic> user}) {
    _token = token;
    _user = Map.unmodifiable(user);
    BrowserSessionStorage.write(
      _storageKey,
      jsonEncode({'token': token, 'user': user}),
    );
    notifyListeners();
  }

  void clear() {
    final hadSession = isAuthenticated;
    _token = null;
    _user = null;
    BrowserSessionStorage.remove(_storageKey);
    if (hadSession) notifyListeners();
  }

  /// Restores the session saved in this browser tab (web only). Call once at
  /// startup before runApp.
  void restore() {
    final raw = BrowserSessionStorage.read(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final token = decoded['token'];
      final user = decoded['user'];
      if (token is! String || token.isEmpty || _isExpired(token)) {
        BrowserSessionStorage.remove(_storageKey);
        return;
      }
      _token = token;
      _user = Map.unmodifiable(
        user is Map ? Map<String, dynamic>.from(user) : <String, dynamic>{},
      );
    } catch (_) {
      BrowserSessionStorage.remove(_storageKey);
    }
  }

  /// Email of the account that owns the token (from the login response).
  String? get email {
    final value = _user?['email'];
    return value is String && value.isNotEmpty ? value : null;
  }

  /// true when the JWT's `exp` claim is in the past. Tokens that cannot be
  /// decoded are left for the backend to judge (treated as not expired).
  static bool _isExpired(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final exp = payload is Map ? payload['exp'] : null;
      if (exp is! num) return false;
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(
        exp.toInt() * 1000,
        isUtc: true,
      );
      return DateTime.now().toUtc().isAfter(expiresAt);
    } catch (_) {
      return false;
    }
  }
}
