import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/api_config.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:http/http.dart' as http;

/// Alamat tersimpan milik pembeli (tabel alamat_pembeli di backend).
@immutable
class SavedAddress {
  final int id;
  final String label;
  final String alamat;
  final String? detail;
  final double? lat;
  final double? lng;
  final bool utama;

  const SavedAddress({
    required this.id,
    required this.label,
    required this.alamat,
    this.detail,
    this.lat,
    this.lng,
    this.utama = false,
  });

  /// true bila alamat ini memiliki titik koordinat.
  bool get hasLocation => lat != null && lng != null;

  factory SavedAddress.fromJson(Map<String, dynamic> json) {
    double? number(Object? value) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value.trim());
      return null;
    }

    String text(Object? value) => value is String ? value.trim() : '';

    final id = json['id'];
    final detail = text(json['detail']);
    final lat = number(json['lat']);
    final lng = number(json['lng']);
    final utama = json['utama'];
    return SavedAddress(
      id: id is num ? id.toInt() : int.tryParse('$id') ?? 0,
      label: text(json['label']),
      alamat: text(json['alamat']),
      detail: detail.isEmpty ? null : detail,
      // Koordinat hanya dipakai bila lengkap berpasangan
      lat: lat != null && lng != null ? lat : null,
      lng: lat != null && lng != null ? lng : null,
      utama: utama == true || utama == 1 || utama == '1',
    );
  }
}

/// ============================================================================
/// AddressApiService: alamat tersimpan pembeli (wajib login).
///   GET    /api/buyer/addresses
///   POST   /api/buyer/addresses              {label, alamat, detail?, lat?, lng?, utama?}
///   PATCH  /api/buyer/addresses/:id/primary
///   DELETE /api/buyer/addresses/:id
/// Teks dibersihkan dulu agar lolos validasi backend (huruf, angka, spasi,
/// dan . , ' & ( ) / # : + -), mis. alamat dari Google yang memuat tanda
/// lain. Sesi dihapus bila backend menjawab 401.
/// ============================================================================
class AddressApiService {
  AddressApiService._();

  static final AddressApiService instance = AddressApiService._();

  static const int maxLabelLength = 40;
  static const int maxAlamatLength = 200;
  static const int maxDetailLength = 160;

  final http.Client _client = http.Client();

  /// Semua alamat tersimpan (alamat utama lebih dulu).
  Future<List<SavedAddress>> list() async =>
      _parseList(await _send('GET', '/api/buyer/addresses'));

  /// Menyimpan alamat baru. Alamat pertama otomatis menjadi alamat utama.
  Future<SavedAddress> add({
    required String label,
    required String alamat,
    String? detail,
    double? lat,
    double? lng,
    bool utama = false,
  }) async {
    final cleanLabel = sanitizeText(label, maxLength: maxLabelLength);
    final cleanAlamat = sanitizeText(alamat, maxLength: maxAlamatLength);
    final cleanDetail = sanitizeText(detail ?? '', maxLength: maxDetailLength);

    if (cleanLabel.length < 2) {
      throw const ApiException(
        statusCode: 400,
        message: 'Nama alamat 2 sampai 40 karakter (mis. Rumah, Kantor).',
      );
    }
    if (cleanAlamat.length < 5) {
      throw const ApiException(
        statusCode: 400,
        message: 'Alamat terlalu pendek (minimal 5 karakter).',
      );
    }

    final body = <String, dynamic>{
      'label': cleanLabel,
      'alamat': cleanAlamat,
      if (cleanDetail.isNotEmpty) 'detail': cleanDetail,
      'utama': utama,
    };
    if (_validPoint(lat, lng)) {
      body['lat'] = _round6(lat!);
      body['lng'] = _round6(lng!);
    }

    final data = await _send('POST', '/api/buyer/addresses', body: body);
    if (data is! Map) {
      throw const ApiException(
        statusCode: 0,
        message: 'Respons simpan alamat tidak valid.',
      );
    }
    return SavedAddress.fromJson(Map<String, dynamic>.from(data));
  }

  /// Menjadikan alamat [id] sebagai alamat utama; mengembalikan daftar terbaru.
  Future<List<SavedAddress>> setPrimary(int id) async =>
      _parseList(await _send('PATCH', '/api/buyer/addresses/$id/primary'));

  /// Menghapus alamat [id]; mengembalikan daftar terbaru.
  Future<List<SavedAddress>> delete(int id) async =>
      _parseList(await _send('DELETE', '/api/buyer/addresses/$id'));

  // Pembersihan teks -----------------------------------------------------------

  static final RegExp _lineBreaks = RegExp(r'[\r\n\t]+');
  static final RegExp _singleQuotes = RegExp('[‘’‚‛`´]');
  static final RegExp _doubleQuotes = RegExp('[“”„"]');
  static final RegExp _dashes = RegExp('[‐-―−]');
  static final RegExp _separators = RegExp(r'[;|]');
  static final RegExp _combiningMarks = RegExp(r'\p{M}', unicode: true);
  static final RegExp _notAllowed = RegExp(
    r"[^\p{L}\p{N} .,'&()/#:+-]",
    unicode: true,
  );
  static final RegExp _spaces = RegExp(r' {2,}');
  static final RegExp _spaceBeforePunct = RegExp(r' ([,.])');
  static final RegExp _repeatedCommas = RegExp(r',(\s*,)+');
  static final RegExp _leadingJunk = RegExp(r'^[\s,.:/+-]+');
  static final RegExp _trailingJunk = RegExp(r'[\s,:/+&-]+$');

  /// Membersihkan [value] agar hanya memuat karakter yang diterima backend
  /// (huruf, angka, spasi, dan . , ' & ( ) / # : + -) dan paling panjang
  /// [maxLength] karakter. Tanda lain diganti padanan terdekat atau spasi.
  static String sanitizeText(String value, {int maxLength = maxAlamatLength}) {
    var text = value
        .replaceAll(_lineBreaks, ', ')
        .replaceAll(_singleQuotes, "'")
        .replaceAll(_doubleQuotes, "'")
        .replaceAll(_dashes, '-')
        .replaceAll(_separators, ',')
        .replaceAll('[', '(')
        .replaceAll(']', ')')
        .replaceAll(_combiningMarks, '')
        .replaceAll(_notAllowed, ' ')
        .replaceAll(_spaces, ' ')
        .replaceAllMapped(_spaceBeforePunct, (m) => m[1]!)
        .replaceAll(_repeatedCommas, ',');
    text = _tidyEnds(text);
    if (text.length <= maxLength) return text;

    // Potong tanpa memecah pasangan surrogate, sebisa mungkin di batas kata
    var end = maxLength;
    final last = text.codeUnitAt(end - 1);
    if (last >= 0xD800 && last <= 0xDBFF) end--;
    var cut = text.substring(0, end);
    final boundary = cut.lastIndexOf(RegExp(r'[ ,]'));
    if (boundary >= (maxLength * 0.6).floor()) cut = cut.substring(0, boundary);
    return _tidyEnds(cut);
  }

  static String _tidyEnds(String text) => text
      .trim()
      .replaceFirst(_leadingJunk, '')
      .replaceFirst(_trailingJunk, '')
      .trim();

  // HTTP -----------------------------------------------------------------------

  Map<String, String> get _headers {
    final token = AuthSession.instance.token;
    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Masuk ke akun dulu untuk memakai alamat tersimpan.',
      );
    }
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final headers = _headers;
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final http.Response response;
    try {
      final Future<http.Response> request = switch (method) {
        'POST' => _client.post(uri, headers: headers, body: jsonEncode(body)),
        'PATCH' => _client.patch(uri, headers: headers),
        'DELETE' => _client.delete(uri, headers: headers),
        _ => _client.get(uri, headers: headers),
      };
      response = await request.timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        message: 'Server terlalu lama merespons. Coba lagi.',
      );
    } catch (error) {
      debugPrint('AddressApiService: $method $path gagal: $error');
      throw const ApiException(
        statusCode: 0,
        message: 'Koneksi ke backend gagal. Periksa alamat API dan jaringan.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      final parsed = jsonDecode(response.body);
      decoded = parsed is Map<String, dynamic> ? parsed : const {};
    } catch (_) {
      decoded = const {};
    }

    if (response.statusCode == 401) {
      // Token ditolak (kedaluwarsa/dicabut): hapus sesi agar tidak dipulihkan
      AuthSession.instance.clear();
      throw ApiException(
        statusCode: 401,
        message: 'Sesi berakhir. Silakan masuk lagi.',
        responseBody: decoded,
      );
    }
    final message = decoded['message'];
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        statusCode: response.statusCode,
        message: message is String && message.trim().isNotEmpty
            ? message.trim()
            : 'Permintaan alamat gagal (${response.statusCode}).',
        responseBody: decoded,
      );
    }
    if (decoded['status'] == 'error') {
      throw ApiException(
        statusCode: response.statusCode,
        message: message is String && message.trim().isNotEmpty
            ? message.trim()
            : 'Permintaan alamat tidak berhasil.',
        responseBody: decoded,
      );
    }
    return decoded['data'];
  }

  static List<SavedAddress> _parseList(Object? data) {
    if (data is! List) return const [];
    return [
      for (final item in data)
        if (item is Map) SavedAddress.fromJson(Map<String, dynamic>.from(item)),
    ];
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

  static double _round6(double value) => (value * 1e6).roundToDouble() / 1e6;
}
