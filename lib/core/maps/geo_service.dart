import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/api_config.dart';
import 'package:http/http.dart' as http;

/// Satu saran alamat dari pencarian (Places Autocomplete lewat backend).
@immutable
class PlaceSuggestion {
  final String placeId;
  final String mainText;
  final String secondaryText;

  const PlaceSuggestion({
    required this.placeId,
    required this.mainText,
    required this.secondaryText,
  });
}

/// Alamat beserta titik koordinatnya.
@immutable
class GeoPlace {
  final String address;
  final double lat;
  final double lng;
  final String? name;

  const GeoPlace({
    required this.address,
    required this.lat,
    required this.lng,
    this.name,
  });
}

/// Galat pencarian alamat; [message] siap ditampilkan ke pengguna.
class GeoException implements Exception {
  final String message;

  const GeoException(this.message);

  @override
  String toString() => message;
}

/// ============================================================================
/// GeoService: pencarian alamat lewat backend (/api/geo/*).
///
/// Kunci server Google Maps hanya ada di backend; aplikasi tidak pernah
/// memanggil Google secara langsung untuk fitur ini.
/// - [autocomplete] + [placeDetails] memakai session token yang sama agar
///   ditagih sebagai satu sesi pencarian (buat token baru per sesi).
/// - [reverseGeocode] mengubah titik di peta menjadi teks alamat.
/// ============================================================================
class GeoService {
  GeoService._();

  static final GeoService instance = GeoService._();

  static const Duration _timeout = Duration(seconds: 15);
  static const String _tokenChars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  final http.Client _client = http.Client();
  final Random _random = _createRandom();

  static Random _createRandom() {
    try {
      return Random.secure();
    } catch (_) {
      return Random();
    }
  }

  /// Token sesi pencarian baru: 32 karakter [A-Za-z0-9].
  String newSessionToken() => String.fromCharCodes(
    List<int>.generate(
      32,
      (_) => _tokenChars.codeUnitAt(_random.nextInt(_tokenChars.length)),
    ),
  );

  /// Saran alamat (maks. 5) untuk teks [input]. Hasil diarahkan ke sekitar
  /// [biasLat]/[biasLng] bila ada, selain itu ke sekitar pasar.
  Future<List<PlaceSuggestion>> autocomplete(
    String input, {
    required String sessionToken,
    double? biasLat,
    double? biasLng,
  }) async {
    final query = _limit(input.trim().replaceAll(RegExp(r'\s+'), ' '), 100);
    if (query.isEmpty) return const [];

    final params = <String, String>{'q': query, 'session': sessionToken};
    if (_validPoint(biasLat, biasLng)) {
      params['lat'] = biasLat!.toStringAsFixed(6);
      params['lng'] = biasLng!.toStringAsFixed(6);
    }

    final data = await _get('/api/geo/autocomplete', params);
    if (data is! List) return const [];
    final results = <PlaceSuggestion>[];
    for (final item in data) {
      if (item is! Map) continue;
      final placeId = item['placeId'];
      if (placeId is! String || placeId.isEmpty) continue;
      final main = _text(item['mainText']);
      final secondary = _text(item['secondaryText']);
      results.add(
        PlaceSuggestion(
          placeId: placeId,
          mainText: main.isNotEmpty ? main : secondary,
          secondaryText: main.isNotEmpty ? secondary : '',
        ),
      );
    }
    return results;
  }

  /// Detail tempat (alamat lengkap + koordinat) dari saran yang dipilih.
  Future<GeoPlace> placeDetails(
    String placeId, {
    required String sessionToken,
  }) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,300}$').hasMatch(placeId)) {
      throw const GeoException('Tempat yang dipilih tidak valid.');
    }
    final data = await _get('/api/geo/place/${Uri.encodeComponent(placeId)}', {
      'session': sessionToken,
    });
    final place = _parsePlace(data);
    final name = data is Map ? _text(data['name']) : '';
    return GeoPlace(
      address: place.address,
      lat: place.lat,
      lng: place.lng,
      name: name.isEmpty ? null : name,
    );
  }

  /// Alamat untuk titik [lat], [lng] (mis. titik yang dipilih di peta).
  Future<GeoPlace> reverseGeocode(double lat, double lng) async {
    if (!_validPoint(lat, lng)) {
      throw const GeoException('Koordinat lokasi tidak valid.');
    }
    final data = await _get('/api/geo/reverse', {
      'lat': lat.toStringAsFixed(6),
      'lng': lng.toStringAsFixed(6),
    });
    return _parsePlace(data, fallbackLat: lat, fallbackLng: lng);
  }

  GeoPlace _parsePlace(
    Object? data, {
    double? fallbackLat,
    double? fallbackLng,
  }) {
    if (data is! Map) {
      throw const GeoException('Alamat tidak ditemukan untuk lokasi ini.');
    }
    final address = _text(data['address']);
    final lat = _number(data['lat']) ?? fallbackLat;
    final lng = _number(data['lng']) ?? fallbackLng;
    if (address.isEmpty || !_validPoint(lat, lng)) {
      throw const GeoException('Alamat tidak ditemukan untuk lokasi ini.');
    }
    return GeoPlace(address: address, lat: lat!, lng: lng!);
  }

  Future<Object?> _get(String path, Map<String, String> params) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path')
        .replace(queryParameters: params);
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);
    } on TimeoutException {
      throw const GeoException(
        'Server terlalu lama merespons. Coba lagi sebentar lagi.',
      );
    } catch (error) {
      debugPrint('GeoService: $path gagal: $error');
      throw const GeoException(
        'Server tidak dapat dihubungi. Periksa koneksi internet lalu coba lagi.',
      );
    }

    Object? decoded;
    try {
      decoded = response.body.trim().isEmpty ? null : jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    final message = decoded is Map ? decoded['message'] : null;

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (message is String && message.trim().isNotEmpty) {
        throw GeoException(message.trim());
      }
      throw GeoException(switch (response.statusCode) {
        404 => 'Fitur pencarian alamat belum tersedia di server.',
        429 => 'Terlalu banyak pencarian. Tunggu sebentar lalu coba lagi.',
        503 => 'Pencarian alamat belum dikonfigurasi di server.',
        _ => 'Pencarian alamat gagal (${response.statusCode}). Coba lagi.',
      });
    }
    if (decoded is! Map) {
      throw const GeoException('Respons pencarian alamat tidak valid.');
    }
    return decoded['data'];
  }

  static bool _validPoint(double? lat, double? lng) =>
      lat != null &&
      lng != null &&
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180;

  static double? _number(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static String _text(Object? value) => value is String ? value.trim() : '';

  /// Memotong [value] menjadi paling banyak [max] unit kode tanpa memecah
  /// pasangan surrogate (emoji dsb.).
  static String _limit(String value, int max) {
    if (value.length <= max) return value;
    var end = max;
    final last = value.codeUnitAt(end - 1);
    if (last >= 0xD800 && last <= 0xDBFF) end--;
    return value.substring(0, end).trimRight();
  }
}
