import 'dart:async';
import 'dart:convert';

import 'package:flutter_application_ood/core/services/api_config.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:http/http.dart' as http;

/// Rating milik pembeli untuk satu toko
class MyStoreRating {
  final int rating;
  final String comment;

  const MyStoreRating({required this.rating, required this.comment});
}

/// Hasil setelah rating disimpan: rata-rata dan jumlah ulasan toko terbaru
class StoreRatingSummary {
  final double average;
  final int count;

  const StoreRatingSummary({required this.average, required this.count});
}

/// Satu ulasan pembeli (nama sudah disamarkan oleh backend, mis. "Albar A.")
class StoreReview {
  final int id;
  final String buyerName;
  final int rating;
  final String comment;
  final DateTime updatedAt;

  const StoreReview({
    required this.id,
    required this.buyerName,
    required this.rating,
    required this.comment,
    required this.updatedAt,
  });
}

/// Ulasan publik satu toko beserta ringkasannya
class StoreReviews {
  final double? average;
  final int count;
  final List<StoreReview> reviews;

  const StoreReviews({
    required this.average,
    required this.count,
    required this.reviews,
  });
}

/// Rating toko oleh pembeli: GET/PUT /api/buyer/stores/:id/rating (wajib login),
/// dan daftar ulasan publik: GET /api/public/stores/:id/reviews.
class StoreRatingService {
  StoreRatingService._();

  static final StoreRatingService instance = StoreRatingService._();
  final http.Client _client = http.Client();

  Map<String, String> get _headers {
    final token = AuthSession.instance.token;
    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Masuk ke akun dulu untuk memberi rating.',
      );
    }
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  /// Ulasan terbaru toko (tanpa login).
  Future<StoreReviews> getReviews(int storeId) async {
    final data = await _send(
      () => _client.get(
        Uri.parse('${ApiConfig.baseUrl}/api/public/stores/$storeId/reviews'),
        headers: const {'Accept': 'application/json'},
      ),
    );
    final map = data as Map<String, dynamic>;
    final summary = map['ringkasan'] as Map<String, dynamic>;
    final list = (map['ulasan'] as List<dynamic>).cast<Map<String, dynamic>>();
    return StoreReviews(
      average: (summary['rating'] as num?)?.toDouble(),
      count: (summary['jumlah'] as num?)?.toInt() ?? list.length,
      reviews: list
          .map(
            (r) => StoreReview(
              id: (r['id'] as num).toInt(),
              buyerName: r['pembeli'] as String? ?? 'Pembeli',
              rating: (r['rating'] as num).toInt(),
              comment: r['komentar'] as String? ?? '',
              updatedAt:
                  DateTime.tryParse(r['diubahPada'] as String? ?? '')
                      ?.toLocal() ??
                  DateTime.now(),
            ),
          )
          .toList(),
    );
  }

  /// Rating yang pernah diberikan pembeli ini, atau null bila belum pernah.
  Future<MyStoreRating?> getMyRating(int storeId) async {
    final data = await _send(
      () => _client.get(
        Uri.parse('${ApiConfig.baseUrl}/api/buyer/stores/$storeId/rating'),
        headers: _headers,
      ),
    );
    if (data is! Map<String, dynamic>) return null;
    return MyStoreRating(
      rating: (data['rating'] as num).toInt(),
      comment: data['komentar'] as String? ?? '',
    );
  }

  /// Menyimpan atau mengganti rating pembeli untuk toko ini.
  Future<StoreRatingSummary> submit({
    required int storeId,
    required int rating,
    String comment = '',
  }) async {
    final data = await _send(
      () => _client.put(
        Uri.parse('${ApiConfig.baseUrl}/api/buyer/stores/$storeId/rating'),
        headers: _headers,
        body: jsonEncode({'rating': rating, 'komentar': comment.trim()}),
      ),
    );
    final map = data as Map<String, dynamic>;
    return StoreRatingSummary(
      average: (map['rating'] as num?)?.toDouble() ?? rating.toDouble(),
      count: (map['jumlahUlasan'] as num?)?.toInt() ?? 1,
    );
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      response = await request().timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        message: 'Server terlalu lama merespons. Coba lagi.',
      );
    } on http.ClientException {
      throw const ApiException(
        statusCode: 0,
        message: 'Koneksi ke backend gagal. Periksa alamat API dan jaringan.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      decoded = const {};
    }
    if (response.statusCode == 401) {
      // Token ditolak (kedaluwarsa/dicabut): hapus sesi agar tidak dipulihkan lagi
      AuthSession.instance.clear();
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi berakhir. Silakan masuk lagi untuk memberi rating.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            decoded['message'] as String? ??
            'Permintaan gagal (${response.statusCode}).',
        responseBody: decoded,
      );
    }
    return decoded['data'];
  }
}
