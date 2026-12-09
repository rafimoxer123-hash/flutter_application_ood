import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Web: menyisipkan <script> Maps JavaScript API sekali, lalu menunggu
/// callback global dari Google. Dipakai oleh MapsConfig.ensureReady().
class MapsScriptLoader {
  MapsScriptLoader._();

  static const String _callbackName = '__oodGoogleMapsReady';
  static const String _scriptId = 'ood-google-maps-js';

  static Completer<void>? _scriptDone;
  static web.HTMLScriptElement? _script;
  static bool _authHookInstalled = false;
  static bool _authFailed = false;
  static void Function()? _onAuthFailure;

  /// true bila google.maps.Map sudah tersedia di halaman.
  static bool get isLoaded => _mapsNamespace()?.has('Map') ?? false;

  /// true bila Google menolak kunci (gm_authFailure): kunci salah, domain
  /// tidak diizinkan, API belum diaktifkan, atau penagihan belum aktif.
  static bool get authFailed => _authFailed;

  /// Memuat script Google Maps (sekali). Melempar [TimeoutException] bila
  /// terlalu lama, atau [StateError] bila script gagal dimuat.
  static Future<void> load(
    String apiKey, {
    Duration timeout = const Duration(seconds: 15),
    void Function()? onAuthFailure,
  }) async {
    _onAuthFailure = onAuthFailure;
    _installAuthFailureHook();

    if (!isLoaded) {
      // Panggilan bersamaan / percobaan ulang setelah timeout menunggu
      // script yang sama agar API tidak dimuat dua kali.
      final done = _scriptDone ?? _inject(apiKey);
      await done.future.timeout(timeout);
    }

    // Dengan loading=async, pastikan pustaka yang dipakai plugin peta siap
    await _importLibraries();
    if (!isLoaded) {
      throw StateError('Google Maps termuat tanpa kelas peta.');
    }
  }

  static Completer<void> _inject(String apiKey) {
    // Sisa percobaan sebelumnya (jika ada) dibuang dulu
    web.document.getElementById(_scriptId)?.remove();

    final completer = Completer<void>();
    // Tandai galat sebagai tertangani walau tidak ada yang menunggu lagi
    unawaited(completer.future.then<void>((_) {}, onError: (Object _) {}));
    _scriptDone = completer;

    globalContext[_callbackName] = (() {
      if (!completer.isCompleted) completer.complete();
    }).toJS;

    final script = web.HTMLScriptElement()
      ..id = _scriptId
      ..async = true
      ..src = Uri.https('maps.googleapis.com', '/maps/api/js', {
        'key': apiKey,
        'loading': 'async',
        'callback': _callbackName,
        'libraries': 'marker',
        'language': 'id',
        'region': 'ID',
      }).toString();

    script.addEventListener(
      'error',
      ((web.Event _) {
        // Script gagal diunduh (offline/diblokir): izinkan dicoba lagi nanti
        if (identical(_scriptDone, completer)) {
          _scriptDone = null;
          _script?.remove();
          _script = null;
        }
        if (!completer.isCompleted) {
          completer.completeError(
            StateError('Script Google Maps gagal dimuat.'),
          );
        }
      }).toJS,
    );

    _script = script;
    final parent = web.document.head ?? web.document.body;
    if (parent == null) {
      _scriptDone = null;
      _script = null;
      completer.completeError(StateError('Dokumen belum siap.'));
    } else {
      parent.appendChild(script);
    }
    return completer;
  }

  /// Memanggil google.maps.importLibrary untuk pustaka inti (bila tersedia).
  /// Galat diabaikan: kelas inti biasanya sudah ada setelah callback.
  static Future<void> _importLibraries() async {
    final maps = _mapsNamespace();
    if (maps == null || !maps.has('importLibrary')) return;
    for (final name in const ['maps', 'marker']) {
      try {
        final promise = maps.callMethod<JSPromise<JSAny?>>(
          'importLibrary'.toJS,
          name.toJS,
        );
        await promise.toDart.timeout(const Duration(seconds: 10));
      } catch (_) {}
    }
  }

  static void _installAuthFailureHook() {
    if (_authHookInstalled) return;
    _authHookInstalled = true;
    // Dipanggil Google bila kunci ditolak (lihat dokumentasi gm_authFailure)
    globalContext['gm_authFailure'] = (() {
      _authFailed = true;
      _onAuthFailure?.call();
    }).toJS;
  }

  static JSObject? _mapsNamespace() {
    final google = globalContext['google'];
    if (google == null || !google.isA<JSObject>()) return null;
    final maps = (google as JSObject)['maps'];
    if (maps == null || !maps.isA<JSObject>()) return null;
    return maps as JSObject;
  }
}
