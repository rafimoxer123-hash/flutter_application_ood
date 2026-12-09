import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_ood/core/maps/maps_script_loader.dart';
import 'package:flutter_application_ood/core/services/api_config.dart';
import 'package:http/http.dart' as http;

/// Lokasi Pasar Oro-Oro Dowo (titik tujuan rute & penanda di peta).
@immutable
class MarketInfo {
  final String name;
  final String address;
  final double lat;
  final double lng;

  const MarketInfo({
    required this.name,
    required this.address,
    required this.lat,
    required this.lng,
  });

  /// Data terverifikasi dari OpenStreetMap; dipakai sampai konfigurasi
  /// backend termuat (atau bila backend tidak dapat dihubungi).
  static const fallback = MarketInfo(
    name: 'Pasar Oro-Oro Dowo',
    address: 'Jl. Guntur No. 20, Oro-Oro Dowo, Klojen, Kota Malang, Jawa Timur 65112',
    lat: -7.9687463,
    lng: 112.6282917,
  );

  /// Membuka titik pasar di Google Maps (aplikasi atau browser).
  Uri get googleMapsUri =>
      Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');

  /// Membuka petunjuk arah menuju pasar di Google Maps.
  Uri get directionsUri =>
      Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');

  /// Membaca `market` dari /api/public/maps-config; kolom yang kosong atau
  /// tidak valid memakai nilai [fallback].
  static MarketInfo fromJson(Object? json) {
    if (json is! Map) return fallback;
    String text(Object? value, String orElse) =>
        value is String && value.trim().isNotEmpty ? value.trim() : orElse;
    double? number(Object? value) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value.trim());
      return null;
    }

    final lat = number(json['lat']);
    final lng = number(json['lng']);
    final validPoint =
        lat != null &&
        lng != null &&
        lat.isFinite &&
        lng.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;
    return MarketInfo(
      name: text(json['nama'], fallback.name),
      address: text(json['alamat'], fallback.address),
      lat: validPoint ? lat : fallback.lat,
      lng: validPoint ? lng : fallback.lng,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MarketInfo &&
      other.name == name &&
      other.address == address &&
      other.lat == lat &&
      other.lng == lng;

  @override
  int get hashCode => Object.hash(name, address, lat, lng);
}

/// ============================================================================
/// MapsConfig: kesiapan Google Maps di aplikasi.
///
/// - Konfigurasi (kunci browser + lokasi pasar) diambil sekali dari
///   GET /api/public/maps-config; bila gagal boleh dicoba lagi.
/// - Web: script Maps JavaScript API disisipkan sekali memakai kunci browser.
/// - Android: kunci dibaca SDK dari AndroidManifest (MAPS_API_KEY di
///   android/local.properties). MainActivity (kanal "ood/maps") melaporkan
///   apakah kunci itu terisi; bila kosong peta tidak dibuat dan
///   [unavailableReason] menjelaskannya.
/// - Platform lain: peta tidak tersedia ([unavailableReason] berisi alasannya).
///
/// Aman dipanggil dari banyak widget sekaligus: permintaan yang sedang
/// berjalan dipakai bersama. Pendengar diberi tahu bila status/lokasi berubah
/// (mis. Google menolak kunci setelah script termuat).
/// ============================================================================
class MapsConfig extends ChangeNotifier {
  MapsConfig._();

  static final MapsConfig instance = MapsConfig._();

  static const Duration _requestTimeout = Duration(seconds: 10);
  static const Duration _scriptTimeout = Duration(seconds: 15);

  /// Jeda minimum sebelum konfigurasi diambil ulang di latar belakang.
  static const Duration _refreshDelay = Duration(seconds: 15);

  /// Kanal ke MainActivity.kt untuk memeriksa kunci Google Maps Android.
  static const MethodChannel _androidChannel = MethodChannel('ood/maps');

  /// Hasil pemeriksaan kunci Android. Disimpan karena kunci hanya berubah
  /// lewat build ulang aplikasi.
  bool? _androidKeyPresent;

  MarketInfo _market = MarketInfo.fallback;
  String? _browserKey;
  bool _configLoaded = false;
  DateTime? _lastConfigAttempt;
  Future<String?>? _configFuture;

  bool _mapsReady = false;
  String? _unavailableReason;
  Future<bool>? _pending;

  /// Lokasi pasar (nilai cadangan sampai konfigurasi termuat).
  MarketInfo get market => _market;

  /// Alasan (bahasa Indonesia) peta tidak dapat ditampilkan; null bila siap
  /// atau belum dicek.
  String? get unavailableReason => _unavailableReason;

  /// true setelah [ensureReady] berhasil dan peta boleh ditampilkan.
  bool get mapsReady => _mapsReady;

  /// Menyiapkan peta. true bila widget GoogleMap boleh ditampilkan; false
  /// beserta [unavailableReason] bila belum bisa.
  Future<bool> ensureReady() {
    if (_mapsReady && _configLoaded) return Future<bool>.value(true);
    final pending = _pending;
    if (pending != null) return pending;
    final future = _prepare();
    _pending = future;
    unawaited(
      future.whenComplete(() {
        if (identical(_pending, future)) _pending = null;
      }),
    );
    return future;
  }

  Future<bool> _prepare() async {
    // Tunda satu microtask agar notifyListeners tidak terjadi di tengah build
    await Future<void>.value();
    try {
      if (kIsWeb) return await _prepareWeb();
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _prepareAndroid();
      }
      // iOS/desktop belum memiliki kunci peta: lokasi pasar tetap dimuat
      if (!_configLoaded) await _loadConfig();
      _setUnavailable('Peta belum tersedia di perangkat ini.');
      return false;
    } catch (error) {
      debugPrint('MapsConfig: persiapan peta gagal: $error');
      _setUnavailable('Peta tidak dapat dimuat. Coba lagi nanti.');
      return false;
    }
  }

  Future<bool> _prepareWeb() async {
    if (MapsScriptLoader.authFailed) {
      _setUnavailable(_authFailedMessage);
      return false;
    }

    if (!_configLoaded) {
      final error = await _loadConfig();
      if (error != null) {
        _setUnavailable(error);
        return false;
      }
    } else if (_browserKey == null && _canRefresh) {
      // Kunci mungkin baru ditambahkan di server: cek lagi sesekali
      await _loadConfig();
    }

    final key = _browserKey;
    if (key == null) {
      // Script mungkin sudah dipasang manual di web/index.html
      if (MapsScriptLoader.isLoaded) {
        _setReady();
        return true;
      }
      _setUnavailable('Peta Google Maps belum dikonfigurasi di server.');
      return false;
    }

    try {
      await MapsScriptLoader.load(
        key,
        timeout: _scriptTimeout,
        onAuthFailure: _handleAuthFailure,
      );
    } on TimeoutException {
      _setUnavailable(
        'Google Maps terlalu lama dimuat. Periksa koneksi internet lalu coba lagi.',
      );
      return false;
    } catch (error) {
      debugPrint('MapsConfig: script Google Maps gagal: $error');
      _setUnavailable(
        'Google Maps gagal dimuat. Periksa koneksi internet lalu coba lagi.',
      );
      return false;
    }

    if (MapsScriptLoader.authFailed) {
      _setUnavailable(_authFailedMessage);
      return false;
    }
    _setReady();
    return true;
  }

  Future<bool> _prepareAndroid() async {
    final keyProblem = await _androidKeyProblem();
    // Lokasi pasar tetap dimuat: kartu tanpa peta & tautan Google Maps
    // juga memakainya
    if (!_configLoaded) {
      if (_lastConfigAttempt == null) {
        // Pertama kali: tunggu agar penanda pasar langsung tepat
        await _loadConfig();
      } else if (_canRefresh) {
        // Sebelumnya gagal: segarkan di latar belakang, peta tidak ditunda
        unawaited(_loadConfig());
      }
    }
    if (keyProblem != null) {
      // GoogleMap dengan kunci kosong hanya tampil abu-abu (atau membuat
      // SDK Maps gagal), jadi peta tidak dibuat sama sekali
      _setUnavailable(keyProblem);
      return false;
    }
    _setReady();
    return true;
  }

  /// null bila kunci Google Maps Android terisi; selain itu alasan peta
  /// tidak dapat ditampilkan.
  Future<String?> _androidKeyProblem() async {
    var present = _androidKeyPresent;
    if (present == null) {
      try {
        present =
            await _androidChannel.invokeMethod<bool>('hasApiKey') ?? false;
      } catch (error) {
        // Tidak disimpan: dicoba lagi pada pemanggilan berikutnya
        debugPrint(
          'MapsConfig: kunci Maps Android tidak dapat diperiksa: $error',
        );
        return 'Kunci Google Maps Android tidak dapat diperiksa. Pastikan '
            'MAPS_API_KEY di android/local.properties sudah diisi, lalu build '
            'ulang aplikasi.';
      }
      _androidKeyPresent = present;
      if (!present) {
        debugPrint(
          'MapsConfig: MAPS_API_KEY Android kosong; peta tidak ditampilkan.',
        );
      }
    }
    if (present) return null;
    return 'Kunci Google Maps Android belum diatur (MAPS_API_KEY di '
        'android/local.properties).';
  }

  bool get _canRefresh {
    final last = _lastConfigAttempt;
    return last == null || DateTime.now().difference(last) >= _refreshDelay;
  }

  /// null bila berhasil; selain itu pesan galat untuk pengguna.
  Future<String?> _loadConfig() {
    final running = _configFuture;
    if (running != null) return running;
    final future = _fetchConfig();
    _configFuture = future;
    unawaited(
      future.whenComplete(() {
        if (identical(_configFuture, future)) _configFuture = null;
      }),
    );
    return future;
  }

  Future<String?> _fetchConfig() async {
    _lastConfigAttempt = DateTime.now();
    try {
      final response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/api/public/maps-config'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_requestTimeout);
      if (response.statusCode != 200) {
        debugPrint('MapsConfig: maps-config HTTP ${response.statusCode}');
        return 'Konfigurasi peta belum tersedia di server (${response.statusCode}).';
      }
      final decoded = jsonDecode(response.body);
      final data = decoded is Map ? decoded['data'] : null;
      if (data is! Map) return 'Respons konfigurasi peta tidak valid.';

      final key = data['mapsBrowserKey'];
      _browserKey = key is String && key.trim().isNotEmpty ? key.trim() : null;
      _configLoaded = true;

      final market = MarketInfo.fromJson(data['market']);
      if (market != _market) {
        _market = market;
        notifyListeners();
      }
      return null;
    } on TimeoutException {
      return 'Server terlalu lama merespons. Peta belum bisa dimuat.';
    } catch (error) {
      debugPrint('MapsConfig: gagal memuat maps-config: $error');
      return 'Server tidak dapat dihubungi untuk memuat peta.';
    }
  }

  static const String _authFailedMessage =
      'Google Maps menolak kunci API (kunci, domain, atau penagihan belum '
      'aktif). Muat ulang halaman setelah diperbaiki.';

  void _handleAuthFailure() {
    debugPrint(
      'MapsConfig: gm_authFailure: periksa kunci browser, pembatasan '
      'referrer, Maps JavaScript API, dan billing di Google Cloud.',
    );
    _setUnavailable(_authFailedMessage);
  }

  void _setReady() {
    if (_mapsReady && _unavailableReason == null) return;
    _mapsReady = true;
    _unavailableReason = null;
    notifyListeners();
  }

  void _setUnavailable(String reason) {
    if (!_mapsReady && _unavailableReason == reason) return;
    _mapsReady = false;
    _unavailableReason = reason;
    notifyListeners();
  }
}
