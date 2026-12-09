import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/api_config.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

/// ============================================================================
/// GoogleAuthService: masuk dengan akun Google (google_sign_in 7.x).
///
/// Client ID diambil dari backend (GET /api/public/auth-config) agar cukup
/// diatur sekali di backend/.env (GOOGLE_CLIENT_ID, client jenis "Web").
/// - Web: tombol resmi Google (GIS renderButton) — lihat GoogleSignInButton.
/// - Android/iOS: [signInNative] membuka pemilih akun Google.
/// Setelah pengguna memilih akun, ID token dikirim lewat [idTokens]; halaman
/// login menukarnya ke backend (POST /api/buyer/google) menjadi sesi pembeli.
/// ============================================================================
class GoogleAuthService {
  GoogleAuthService._();

  static final GoogleAuthService instance = GoogleAuthService._();

  Future<bool>? _ready;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _subscription;

  /// Alasan login Google tidak tersedia (null bila tersedia / belum dicek).
  String? unavailableReason;

  final StreamController<String> _idTokens =
      StreamController<String>.broadcast();
  final StreamController<String> _errors = StreamController<String>.broadcast();

  /// ID token Google setiap kali pengguna berhasil memilih akun.
  Stream<String> get idTokens => _idTokens.stream;

  /// Pesan galat yang layak ditampilkan (pembatalan oleh pengguna tidak dikirim).
  Stream<String> get errors => _errors.stream;

  /// Menyiapkan Google Sign-In sekali. true bila siap dipakai.
  Future<bool> ensureInitialized() {
    final ready = _ready ??= _initialize();
    // Gagal karena jaringan/konfigurasi: izinkan dicoba lagi lain kali
    return ready.then((ok) {
      if (!ok) _ready = null;
      return ok;
    });
  }

  Future<bool> _initialize() async {
    final String? clientId;
    try {
      clientId = await _fetchClientId();
    } catch (_) {
      unavailableReason =
          'Server tidak dapat dihubungi untuk masuk dengan Google.';
      return false;
    }
    if (clientId == null || clientId.isEmpty) {
      unavailableReason = 'Masuk dengan Google belum dikonfigurasi di server.';
      return false;
    }

    try {
      final signIn = GoogleSignIn.instance;
      // Web memakai client ID langsung; Android/iOS memakainya sebagai
      // serverClientId agar ID token ditujukan ke client yang dicek backend.
      await signIn.initialize(
        clientId: kIsWeb ? clientId : null,
        serverClientId: kIsWeb ? null : clientId,
      );
      _subscription ??= signIn.authenticationEvents.listen(
        _onEvent,
        onError: _onError,
      );
      unavailableReason = null;
      return true;
    } on UnimplementedError catch (error) {
      // Plugin belum terdaftar: biasanya paket baru ditambahkan saat
      // `flutter run` sudah berjalan (hot restart tidak mendaftarkan plugin).
      debugPrint('Inisialisasi Google Sign-In gagal: $error');
      unavailableReason = kDebugMode
          ? 'Plugin Google Sign-In belum termuat. Hentikan (q) lalu jalankan ulang flutter run.'
          : 'Masuk dengan Google tidak tersedia di perangkat ini.';
      return false;
    } catch (error) {
      debugPrint('Inisialisasi Google Sign-In gagal: $error');
      unavailableReason =
          'Masuk dengan Google tidak tersedia di perangkat ini.';
      return false;
    }
  }

  Future<String?> _fetchClientId() async {
    final response = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}/api/public/auth-config'),
          headers: const {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    final data = decoded is Map ? decoded['data'] : null;
    final id = data is Map ? data['googleClientId'] : null;
    return id is String ? id : null;
  }

  void _onEvent(GoogleSignInAuthenticationEvent event) {
    if (event is! GoogleSignInAuthenticationEventSignIn) return;
    final idToken = event.user.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      _errors.add('Google tidak mengirim token masuk. Coba lagi.');
      return;
    }
    _idTokens.add(idToken);
  }

  void _onError(Object error) {
    final message = _messageFor(error);
    if (message != null) _errors.add(message);
  }

  /// Android/iOS: membuka pemilih akun. Hasilnya datang lewat [idTokens].
  Future<void> signInNative() async {
    if (!await ensureInitialized()) {
      _errors.add(unavailableReason ?? 'Masuk dengan Google tidak tersedia.');
      return;
    }
    if (!GoogleSignIn.instance.supportsAuthenticate()) return;
    try {
      await GoogleSignIn.instance.authenticate();
    } catch (error) {
      final message = _messageFor(error);
      if (message != null) _errors.add(message);
    }
  }

  /// Memutus sesi Google di aplikasi (dipanggil saat pengguna keluar), agar
  /// login berikutnya bisa memilih akun Google lain.
  Future<void> signOut() async {
    if (_ready == null) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  static String? _messageFor(Object error) {
    if (error is GoogleSignInException) {
      switch (error.code) {
        case GoogleSignInExceptionCode.canceled:
        case GoogleSignInExceptionCode.interrupted:
          return null; // pengguna menutup pemilih akun: bukan galat
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          return 'Konfigurasi Google Sign-In belum benar. Hubungi pengelola aplikasi.';
        default:
          return 'Masuk dengan Google gagal. Coba lagi.';
      }
    }
    debugPrint('Google Sign-In error: $error');
    return 'Masuk dengan Google gagal. Coba lagi.';
  }
}
