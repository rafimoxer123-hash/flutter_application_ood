import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_application_ood/core/services/api_config.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final Map<String, dynamic> responseBody;

  const ApiException({
    required this.statusCode,
    required this.message,
    this.responseBody = const {},
  });

  @override
  String toString() => message;
}

/// Buyer auth endpoints from backend/src/routes/buyer.ts.
class AuthApiService {
  AuthApiService._();

  static final AuthApiService instance = AuthApiService._();
  final http.Client _client = http.Client();

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) => _post('/api/buyer/register', {
    'nama': name.trim(),
    'email': email.trim().toLowerCase(),
    'telepon': phone.trim(),
    'password': password,
  });

  Future<Map<String, dynamic>> verifyEmail({
    required String email,
    required String code,
  }) => _post('/api/buyer/verify', {
    'email': email.trim().toLowerCase(),
    'kode': code.trim(),
  });

  /// Tukar ID token Google dengan sesi pembeli (akun dibuat/ditautkan otomatis
  /// oleh backend berdasarkan email Google yang terverifikasi).
  Future<Map<String, dynamic>> loginWithGoogle(String idToken) =>
      _post('/api/buyer/google', {'idToken': idToken});

  /// Meminta kode atur ulang kata sandi lewat email (jeda kirim ulang 60 detik).
  Future<Map<String, dynamic>> forgotPassword(String email) =>
      _post('/api/buyer/forgot', {'email': email.trim().toLowerCase()});

  /// Mengganti kata sandi memakai kode 6 angka dari email.
  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String code,
    required String password,
  }) => _post('/api/buyer/reset', {
    'email': email.trim().toLowerCase(),
    'kode': code.trim(),
    'password': password,
  });

  Future<Map<String, dynamic>> resendVerification(String email) =>
      _post('/api/buyer/resend', {'email': email.trim().toLowerCase()});

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) => _post('/api/buyer/login', {
    'email': email.trim().toLowerCase(),
    'password': password,
  });

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    try {
      final response = await _client
          .post(
            uri,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      final decoded = _decode(response.body);
      final message = decoded['message'] as String?;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          statusCode: response.statusCode,
          message: message ?? 'Permintaan gagal (${response.statusCode}).',
          responseBody: decoded,
        );
      }
      if (decoded['status'] == 'error') {
        throw ApiException(
          statusCode: response.statusCode,
          message: message ?? 'Permintaan tidak berhasil.',
          responseBody: decoded,
        );
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        message: 'Server terlalu lama merespons. Coba lagi.',
      );
    } on SocketException {
      throw const ApiException(
        statusCode: 0,
        message: 'Backend tidak dapat dijangkau. Periksa alamat API dan koneksi jaringan.',
      );
    } on http.ClientException {
      throw const ApiException(
        statusCode: 0,
        message: 'Koneksi ke backend gagal. Periksa alamat API dan pengaturan jaringan.',
      );
    } on FormatException {
      throw const ApiException(
        statusCode: 0,
        message: 'Respons backend tidak berbentuk JSON yang valid.',
      );
    }
  }

  Map<String, dynamic> _decode(String body) {
    if (body.trim().isEmpty) return const {};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected a JSON object.');
  }

  void saveSession(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is! Map) {
      throw const ApiException(
        statusCode: 0,
        message: 'Respons login tidak menyertakan data akun.',
      );
    }
    final token = data['token'];
    final user = data['user'];
    if (token is! String || token.isEmpty || user is! Map) {
      throw const ApiException(
        statusCode: 0,
        message: 'Token atau profil akun tidak valid.',
      );
    }
    AuthSession.instance.start(
      token: token,
      user: Map<String, dynamic>.from(user),
    );
  }
}
