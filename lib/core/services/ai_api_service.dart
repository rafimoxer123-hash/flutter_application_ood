import 'dart:async';
import 'dart:convert';

import 'package:flutter_application_ood/core/services/api_config.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:http/http.dart' as http;

/// Item rekomendasi menu yang dikembalikan oleh endpoint AI backend.
class AiMenuRecommendationDto {
  final int? warungId;
  final int? productId;
  final String? name;
  final String? warungName;
  final int? price;
  final String? imageUrl;
  final String aiReason;

  const AiMenuRecommendationDto({
    this.warungId,
    this.productId,
    this.name,
    this.warungName,
    this.price,
    this.imageUrl,
    required this.aiReason,
  });

  factory AiMenuRecommendationDto.fromJson(Map<String, dynamic> json) {
    return AiMenuRecommendationDto(
      warungId: (json['warungId'] as num?)?.toInt(),
      productId: (json['productId'] as num?)?.toInt(),
      name: json['name'] as String? ?? json['nama'] as String?,
      warungName: json['warung'] as String? ?? json['warungName'] as String?,
      price: (json['price'] as num?)?.toInt() ?? (json['harga'] as num?)?.toInt(),
      imageUrl: json['imageUrl'] as String? ?? json['foto'] as String?,
      aiReason:
          (json['aiReason'] as String?)?.trim().isNotEmpty == true
              ? (json['aiReason'] as String).trim()
              : 'Direkomendasikan sesuai anggaran dan seleramu.',
    );
  }
}

/// Respons lengkap dari `POST /api/public/ai/recommend`.
class AiRecommendResponse {
  final String source;
  final String? summary;
  final List<AiMenuRecommendationDto> recommendations;

  const AiRecommendResponse({
    required this.source,
    this.summary,
    required this.recommendations,
  });
}

/// Respons lengkap dari `POST /api/public/ai/search`.
class AiSearchApiResponse {
  final List<int> warungIds;
  final String aiBadgeText;
  final String aiExplanation;

  const AiSearchApiResponse({
    required this.warungIds,
    required this.aiBadgeText,
    required this.aiExplanation,
  });
}

/// ============================================================================
/// SERVICE LAYER: AiApiService
/// Menjembatani aplikasi Flutter ke endpoint AI pada backend (`ApiConfig.baseUrl`)
/// agar API Key Gemini Flash tersimpan aman di server, bukan di sisi klien.
///
/// Kontrak endpoint backend:
/// 1. POST /api/public/ai/recommend
///    Body: { "budget": "< Rp20.000", "taste": "Gurih & Kenyang", "note": "..." }
///    Resp: { "status": "ok", "data": { "source": "gemini-2.5-flash", "summary": "...", "recommendations": [ { "warungId": 1, "productId": 10, "aiReason": "..." } ] } }
///
/// 2. POST /api/public/ai/search
///    Body: { "query": "sarapan hangat di bawah 20rb" }
///    Resp: { "status": "ok", "data": { "warungIds": [1, 3], "aiBadgeText": "...", "aiExplanation": "..." } }
/// ============================================================================
class AiApiService {
  AiApiService._();

  static final AiApiService instance = AiApiService._();
  final http.Client _client = http.Client();

  static const Duration _timeout = Duration(seconds: 15);

  Map<String, String> _headers() {
    final token = AuthSession.instance.token;
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  /// Meminta rekomendasi menu kuliner dari Gemini Flash melalui backend.
  Future<AiRecommendResponse> recommendMenus({
    required String budget,
    required String taste,
    String note = '',
  }) async {
    final decoded = await _post('/api/public/ai/recommend', {
      'budget': budget,
      'taste': taste,
      if (note.trim().isNotEmpty) 'note': note.trim(),
    });

    final rawData = decoded['data'];
    final Map<String, dynamic> data =
        rawData is Map ? Map<String, dynamic>.from(rawData) : decoded;

    final rawList = data['recommendations'] as List<dynamic>? ?? const [];
    final recommendations = rawList
        .whereType<Map>()
        .map(
          (item) => AiMenuRecommendationDto.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();

    return AiRecommendResponse(
      source: (data['source'] as String?)?.trim().isNotEmpty == true
          ? (data['source'] as String).trim()
          : 'Gemini AI',
      summary: (data['summary'] as String?)?.trim(),
      recommendations: recommendations,
    );
  }

  /// Meminta backend memfilter dan meranking warung dengan Natural Language Search.
  Future<AiSearchApiResponse> searchWarungs({
    required String query,
  }) async {
    final decoded = await _post('/api/public/ai/search', {
      'query': query.trim(),
    });

    final rawData = decoded['data'];
    final Map<String, dynamic> data =
        rawData is Map ? Map<String, dynamic>.from(rawData) : decoded;

    final rawIds = data['warungIds'] as List<dynamic>? ?? const [];
    final warungIds = rawIds
        .whereType<num>()
        .map((id) => id.toInt())
        .toList();

    return AiSearchApiResponse(
      warungIds: warungIds,
      aiBadgeText: (data['aiBadgeText'] as String?)?.trim().isNotEmpty == true
          ? (data['aiBadgeText'] as String).trim()
          : 'Pencarian AI: "${query.trim()}"',
      aiExplanation:
          (data['aiExplanation'] as String?)?.trim().isNotEmpty == true
              ? (data['aiExplanation'] as String).trim()
              : 'Menampilkan hasil analisis AI untuk pencarianmu.',
    );
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    try {
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode(body),
          )
          .timeout(_timeout);

      final decoded = _decode(response.body);
      final message = decoded['message'] as String?;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          statusCode: response.statusCode,
          message: message ?? 'Layanan AI gagal merespons (${response.statusCode}).',
          responseBody: decoded,
        );
      }
      if (decoded['status'] == 'error') {
        throw ApiException(
          statusCode: response.statusCode,
          message: message ?? 'Permintaan AI tidak berhasil.',
          responseBody: decoded,
        );
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        message: 'Layanan AI terlalu lama merespons.',
      );
    } catch (_) {
      throw const ApiException(
        statusCode: 0,
        message: 'Tidak dapat terhubung ke layanan AI backend.',
      );
    }
  }

  Map<String, dynamic> _decode(String raw) {
    if (raw.trim().isEmpty) return const {};
    try {
      final parsed = jsonDecode(raw);
      return parsed is Map ? Map<String, dynamic>.from(parsed) : const {};
    } catch (_) {
      return const {};
    }
  }
}
