import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/api_config.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/features/cart/models/checkout_rules.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:http/http.dart' as http;

/// Galat dari API pesanan. [statusCode] 0 berarti jaringan/server tidak
/// terjangkau; [fieldErrors] berisi pesan per kolom dari validasi backend
/// (respons 400 `errors`).
class OrderApiException extends ApiException {
  final Map<String, String> fieldErrors;

  const OrderApiException({
    required super.statusCode,
    required super.message,
    super.responseBody,
    this.fieldErrors = const {},
  });

  /// Sesi login ditolak (token kedaluwarsa/dicabut); sesi sudah dihapus.
  bool get isUnauthorized => statusCode == 401;

  /// Gagal menjangkau server (timeout, offline, alamat API salah).
  bool get isNetworkError => statusCode == 0;
}

/// Respons pembuatan transaksi Midtrans Core API (QRIS / GoPay / VA) dari
/// `POST /api/buyer/orders/:kode/payment/midtrans/core`.
class MidtransCoreSession {
  final String kodePesanan;
  final String orderId;
  final String metode;
  final int grossAmount;
  final String? expiryTime;
  final String? qrString;
  final String? qrUrl;
  final String? deeplinkUrl;
  final String? bank;
  final String? vaNumber;
  final String? billerCode;
  final String? billKey;
  final ServerOrder? pesanan;

  const MidtransCoreSession({
    required this.kodePesanan,
    required this.orderId,
    required this.metode,
    required this.grossAmount,
    this.expiryTime,
    this.qrString,
    this.qrUrl,
    this.deeplinkUrl,
    this.bank,
    this.vaNumber,
    this.billerCode,
    this.billKey,
    this.pesanan,
  });

  static String? _text(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static int _parseAmount(Object? value) {
    if (value is num) return value.round();
    if (value is String) return double.tryParse(value.trim())?.round() ?? 0;
    return 0;
  }

  static MidtransCoreSession? fromJson(
    Object? raw, {
    required String kodePesanan,
    String fallbackMetode = '',
    int fallbackAmount = 0,
  }) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);

    final orderId = _text(json['orderId'] ?? json['order_id']);
    if (orderId == null) return null;

    final parsedAmount = _parseAmount(
      json['grossAmount'] ?? json['gross_amount'] ?? json['jumlah'],
    );

    final pesananRaw = json['pesanan'];
    final pesanan = pesananRaw != null
        ? ServerOrder.fromJson(pesananRaw)
        : null;

    return MidtransCoreSession(
      kodePesanan: kodePesanan,
      orderId: orderId,
      metode: _text(json['metode'] ?? json['payment_type']) ?? fallbackMetode,
      grossAmount: parsedAmount > 0 ? parsedAmount : fallbackAmount,
      expiryTime: _text(
        json['kedaluwarsaPada'] ?? json['expiryTime'] ?? json['expiry_time'],
      ),
      qrString: _text(json['qrString'] ?? json['qr_string']),
      qrUrl: _text(json['qrUrl'] ?? json['qr_url']),
      deeplinkUrl: _text(json['deeplinkUrl'] ?? json['deeplink_url']),
      bank: _text(json['bank']),
      vaNumber: _text(json['vaNumber'] ?? json['va_number']),
      billerCode: _text(json['billerCode'] ?? json['biller_code']),
      billKey: _text(json['billKey'] ?? json['bill_key']),
      pesanan: pesanan,
    );
  }
}

/// ============================================================================
/// OrderApiService: pesanan pembeli (wajib login).
///   POST /api/buyer/orders                            {items, metode, alamat, catatan?, lat?, lng?}
///   GET  /api/buyer/orders
///   GET  /api/buyer/orders/:kode                      (termasuk `pengiriman`)
///   POST /api/buyer/orders/:kode/payment/midtrans       -> {redirectUrl, token, kedaluwarsaPada, pesanan}
///   POST /api/buyer/orders/:kode/payment/midtrans/core  -> MidtransCoreSession (QRIS / GoPay / VA in-app)
///   POST /api/buyer/orders/:kode/payment/midtrans/sync  -> pesanan (status bayar terbaru dari Midtrans)
///   POST /api/buyer/orders/:kode/cancel                 -> pesanan yang dibatalkan
/// Harga, ongkir, dan total dihitung server. Sesi dihapus bila backend
/// menjawab 401 (sama seperti AddressApiService).
/// ============================================================================
class OrderApiService {
  OrderApiService._();

  static final OrderApiService instance = OrderApiService._();

  static const Duration _readTimeout = Duration(seconds: 12);
  static const Duration _writeTimeout = Duration(seconds: 15);

  /// Permintaan yang ikut menunggu jawaban Midtrans di server.
  static const Duration _paymentTimeout = Duration(seconds: 25);

  /// Kode pesanan yang valid menurut backend (validateKodePesanan).
  static final RegExp _kodePattern = RegExp(r'^[A-Za-z0-9-]{1,30}$');

  final http.Client _client = http.Client();

  /// Membuat pesanan sungguhan. Mengembalikan pesanan dari server (201).
  Future<ServerOrder> create({
    required List<OrderLineRequest> items,
    required String metode,
    required String alamat,
    String? catatan,
    double? lat,
    double? lng,
  }) async {
    final body = buildOrderRequestBody(
      items: items,
      metode: metode,
      alamat: alamat,
      catatan: catatan,
      lat: lat,
      lng: lng,
    );
    if ((body['items'] as List).isEmpty) {
      throw const OrderApiException(
        statusCode: 400,
        message: 'Keranjang kosong. Pilih menu terlebih dahulu.',
      );
    }
    if (!kBackendPaymentMethods.contains(metode)) {
      throw const OrderApiException(
        statusCode: 400,
        message: 'Metode pembayaran ini belum didukung.',
      );
    }
    if ((body['alamat'] as String).length < kOrderAddressMinLength) {
      throw const OrderApiException(
        statusCode: 400,
        message:
            'Alamat pengiriman terlalu pendek. Atur alamat pengiriman dulu.',
      );
    }

    final data = await _send(
      'POST',
      '/api/buyer/orders',
      body: body,
      timeout: _writeTimeout,
      fallbackMessage: 'Pesanan belum berhasil dibuat',
    );
    return _parseOrder(data, 'Respons pembuatan pesanan tidak valid.');
  }

  /// Semua pesanan milik pembeli (terbaru lebih dulu, tanpa info kurir).
  Future<List<ServerOrder>> list() async {
    final data = await _send(
      'GET',
      '/api/buyer/orders',
      timeout: _readTimeout,
      fallbackMessage: 'Daftar pesanan belum bisa dimuat',
    );
    if (data is! List) return const [];
    return data
        .map(ServerOrder.fromJson)
        .whereType<ServerOrder>()
        .toList(growable: false);
  }

  /// Satu pesanan beserta kurir terbarunya (`pengiriman`, bisa null).
  Future<ServerOrder> detail(String kode) async {
    final data = await _send(
      'GET',
      '/api/buyer/orders/${_checkedKode(kode)}',
      timeout: _readTimeout,
      fallbackMessage: 'Detail pesanan belum bisa dimuat',
    );
    return _parseOrder(data, 'Respons detail pesanan tidak valid.');
  }

  /// Membuat (atau memakai ulang) sesi pembayaran Midtrans Snap untuk pesanan
  /// non-COD. Aman dipanggil berulang: selama sesi lama masih berlaku, server
  /// mengembalikan tautan yang sama.
  Future<MidtransPaymentSession> startMidtransPayment(String kode) async {
    final data = await _sendPayment(
      '/api/buyer/orders/${_checkedKode(kode)}/payment/midtrans',
      fallbackMessage: 'Halaman pembayaran belum bisa dibuka',
    );
    final session = MidtransPaymentSession.fromJson(data);
    if (session == null) {
      throw const OrderApiException(
        statusCode: 0,
        message: 'Server tidak mengirim tautan pembayaran yang valid.',
      );
    }
    return session;
  }

  /// Membuat transaksi Midtrans Core API untuk ditampilkan langsung di dalam
  /// aplikasi Flutter (QRIS, GoPay, BCA/BRI/Mandiri VA) tanpa redirect Snap.
  Future<MidtransCoreSession> startMidtransCorePayment(
    String kode, {
    String fallbackMetode = '',
    int fallbackAmount = 0,
  }) async {
    final data = await _sendPayment(
      '/api/buyer/orders/${_checkedKode(kode)}/payment/midtrans/core',
      fallbackMessage: 'Data pembayaran belum bisa dibuat',
    );
    final session = MidtransCoreSession.fromJson(
      data,
      kodePesanan: kode.trim(),
      fallbackMetode: fallbackMetode,
      fallbackAmount: fallbackAmount,
    );
    if (session == null) {
      throw const OrderApiException(
        statusCode: 0,
        message: 'Server tidak mengirim instruksi pembayaran yang valid.',
      );
    }
    return session;
  }

  /// Meminta server mencocokkan status pembayaran ke Midtrans sekarang (juga
  /// membatalkan pesanan yang batas bayarnya sudah lewat). Mengembalikan
  /// pesanan terbaru.
  Future<ServerOrder> syncMidtransPayment(String kode) async {
    final data = await _sendPayment(
      '/api/buyer/orders/${_checkedKode(kode)}/payment/midtrans/sync',
      fallbackMessage: 'Status pembayaran belum bisa dicek',
    );
    return _parseOrder(data, 'Respons status pembayaran tidak valid.');
  }

  /// Sama seperti [syncMidtransPayment], namun juga mengembalikan flag [isPaid]
  /// langsung dari respons server agar dialog pembayaran tahu pasti apakah
  /// transaksi sudah lunas.
  Future<({ServerOrder order, bool isPaid})> syncMidtransPaymentWithStatus(
    String kode,
  ) async {
    final data = await _sendPayment(
      '/api/buyer/orders/${_checkedKode(kode)}/payment/midtrans/sync',
      fallbackMessage: 'Status pembayaran belum bisa dicek',
    );
    final order = _parseOrder(data, 'Respons status pembayaran tidak valid.');
    return (order: order, isPaid: _isPaidJson(data));
  }

  /// Membatalkan pesanan milik pembeli (hanya selama status Baru dan belum
  /// dibayar). Transaksi Midtrans yang masih menunggu ikut dibatalkan.
  Future<ServerOrder> cancelOrder(String kode) async {
    final data = await _sendPayment(
      '/api/buyer/orders/${_checkedKode(kode)}/cancel',
      fallbackMessage: 'Pesanan belum bisa dibatalkan',
    );
    return _parseOrder(data, 'Respons pembatalan pesanan tidak valid.');
  }

  /// POST yang melibatkan Midtrans di server, dengan pesan galat yang ramah
  /// untuk 502 (Midtrans galat/timeout) dan 503 (belum dikonfigurasi).
  Future<Object?> _sendPayment(
    String path, {
    required String fallbackMessage,
  }) async {
    try {
      return await _send(
        'POST',
        path,
        timeout: _paymentTimeout,
        fallbackMessage: fallbackMessage,
      );
    } on OrderApiException catch (error) {
      final friendly = switch (error.statusCode) {
        502 => 'Layanan pembayaran sedang sibuk. Coba lagi sebentar lagi.',
        503 =>
          'Pembayaran online belum tersedia di server. Pesananmu tetap '
              'tersimpan; coba lagi nanti atau hubungi pengelola pasar.',
        _ => null,
      };
      if (friendly == null) rethrow;
      throw OrderApiException(
        statusCode: error.statusCode,
        message: friendly,
        responseBody: error.responseBody,
      );
    }
  }

  // HTTP -----------------------------------------------------------------------

  static String _checkedKode(String kode) {
    final trimmed = kode.trim();
    if (!_kodePattern.hasMatch(trimmed)) {
      throw const OrderApiException(
        statusCode: 400,
        message: 'Kode pesanan tidak valid.',
      );
    }
    return Uri.encodeComponent(trimmed);
  }

  static ServerOrder _parseOrder(Object? data, String invalidMessage) {
    final order = ServerOrder.fromJson(data);
    if (order == null) {
      throw OrderApiException(statusCode: 0, message: invalidMessage);
    }
    return order;
  }

  static bool _isPaidJson(Object? data) {
    if (data is! Map) return false;
    if (data['lunas'] == true) return true;
    final pembayaran = data['pembayaran'];
    if (pembayaran is Map && pembayaran['status'] == 'berhasil') {
      return true;
    }
    return false;
  }

  Map<String, String> get _headers {
    final token = AuthSession.instance.token;
    if (token == null || token.isEmpty) {
      throw const OrderApiException(
        statusCode: 401,
        message: 'Masuk ke akun dulu untuk memesan dan melihat pesanan.',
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
    required Duration timeout,
    required String fallbackMessage,
  }) async {
    final headers = _headers;
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final http.Response response;
    try {
      final Future<http.Response> request = method == 'POST'
          ? _client.post(
              uri,
              headers: headers,
              body: body == null ? null : jsonEncode(body),
            )
          : _client.get(uri, headers: headers);
      response = await request.timeout(timeout);
    } on TimeoutException {
      throw const OrderApiException(
        statusCode: 0,
        message:
            'Server terlalu lama merespons. Periksa koneksi, lalu coba lagi.',
      );
    } catch (error) {
      debugPrint('OrderApiService: $method $path gagal: $error');
      throw const OrderApiException(
        statusCode: 0,
        message: 'Koneksi ke server gagal. Periksa jaringan, lalu coba lagi.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      final parsed = jsonDecode(utf8.decode(response.bodyBytes));
      decoded = parsed is Map<String, dynamic> ? parsed : const {};
    } catch (_) {
      decoded = const {};
    }

    if (response.statusCode == 401) {
      AuthSession.instance.clear();
      throw OrderApiException(
        statusCode: 401,
        message: 'Sesi berakhir. Silakan masuk lagi.',
        responseBody: decoded,
      );
    }

    final message = decoded['message'];
    final serverMessage = message is String && message.trim().isNotEmpty
        ? message.trim()
        : null;
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['status'] == 'error') {
      throw OrderApiException(
        statusCode: response.statusCode,
        message:
            serverMessage ?? '$fallbackMessage (kode ${response.statusCode}).',
        responseBody: decoded,
        fieldErrors: _fieldErrors(decoded['errors']),
      );
    }
    return decoded['data'];
  }

  static Map<String, String> _fieldErrors(Object? value) {
    if (value is! Map) return const {};
    return {
      for (final entry in value.entries)
        if (entry.value is String) '${entry.key}': entry.value as String,
    };
  }
}
