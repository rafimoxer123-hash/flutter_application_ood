/// ============================================================================
/// Aturan murni checkout (tanpa jaringan): pemetaan metode pembayaran ke
/// METODE_BAYAR backend, penggolongan isi keranjang (menu asli vs contoh),
/// penyusunan alamat, dan isi permintaan POST /api/buyer/orders.
/// Diuji di test/order_api_mapping_test.dart.
/// ============================================================================
library;

import 'package:flutter_application_ood/core/services/address_api_service.dart';
import 'package:flutter_application_ood/features/cart/models/cart_item.dart';

/// Nilai METODE_BAYAR yang diterima backend (backend/src/config.ts).
const List<String> kBackendPaymentMethods = [
  'QRIS',
  'GoPay',
  'BCA VA',
  'Mandiri VA',
  'BRI VA',
  'COD',
];

/// Pilihan metode di halaman Pilih Pembayaran -> nilai METODE_BAYAR backend.
/// "GoPay Auto-deduct" adalah nama lama pilihan GoPay (mis. masih tersimpan
/// di halaman yang dipulihkan setelah refresh).
const Map<String, String> _appToBackendMethod = {
  'QRIS (GoPay, OVO, ShopeePay, Dana)': 'QRIS',
  'QRIS': 'QRIS',
  'GoPay': 'GoPay',
  'GoPay Auto-deduct': 'GoPay',
  'BCA Virtual Account': 'BCA VA',
  'Mandiri Virtual Account': 'Mandiri VA',
  'BRI Virtual Account': 'BRI VA',
  'Bayar di Tempat (COD)': 'COD',
};

/// Memetakan metode pilihan aplikasi ke METODE_BAYAR backend. Nilai backend
/// yang sudah benar dikembalikan apa adanya. null bila tidak dikenal.
String? backendPaymentMethod(String appMethod) {
  final trimmed = appMethod.trim();
  final mapped = _appToBackendMethod[trimmed];
  if (mapped != null) return mapped;
  return kBackendPaymentMethods.contains(trimmed) ? trimmed : null;
}

/// Jenis isi keranjang untuk menentukan alur checkout.
enum CartCheckoutKind {
  /// Keranjang kosong
  empty,

  /// Semua menu berasal dari backend: pesanan dikirim ke warung
  server,

  /// Semua menu contoh lokal: pesanan simulasi di perangkat (seperti dulu)
  demo,

  /// Campuran menu asli dan contoh: harus dipisahkan dulu
  mixed,
}

class CartClassification {
  final CartCheckoutKind kind;

  /// Nama menu contoh (tanpa ID produk backend) di keranjang, tanpa duplikat.
  final List<String> demoItemNames;

  const CartClassification(this.kind, [this.demoItemNames = const []]);
}

/// Menggolongkan isi keranjang: semua menu asli, semua contoh, atau campuran.
CartClassification classifyCart(List<CartItem> items) {
  if (items.isEmpty) return const CartClassification(CartCheckoutKind.empty);
  final demoNames = <String>[];
  var hasServerItem = false;
  for (final item in items) {
    if (item.productId != null) {
      hasServerItem = true;
    } else if (!demoNames.contains(item.name)) {
      demoNames.add(item.name);
    }
  }
  if (demoNames.isEmpty) {
    return const CartClassification(CartCheckoutKind.server);
  }
  return CartClassification(
    hasServerItem ? CartCheckoutKind.mixed : CartCheckoutKind.demo,
    List.unmodifiable(demoNames),
  );
}

/// Panjang alamat yang diterima backend (validatePesananBaru).
const int kOrderAddressMinLength = 5;
const int kOrderAddressMaxLength = 200;
const int kOrderNoteMaxLength = 200;

/// Alamat pengiriman untuk pesanan: alamat profil, ditambah patokan bila ada
/// dan masih muat dalam 200 karakter. Teks dibersihkan agar hanya memuat
/// karakter yang diterima backend.
String composeOrderAddress(String address, String? detail) {
  final cleanAddress = AddressApiService.sanitizeText(
    address,
    maxLength: kOrderAddressMaxLength,
  );
  final cleanDetail = AddressApiService.sanitizeText(
    detail ?? '',
    maxLength: kOrderAddressMaxLength,
  );
  if (cleanDetail.isEmpty || cleanAddress.isEmpty) return cleanAddress;
  final combined = '$cleanAddress (Patokan: $cleanDetail)';
  return combined.length <= kOrderAddressMaxLength ? combined : cleanAddress;
}

/// Satu baris permintaan pesanan: produk backend dan jumlahnya.
class OrderLineRequest {
  final int productId;
  final int quantity;

  const OrderLineRequest({required this.productId, required this.quantity});
}

/// Isi JSON POST /api/buyer/orders. Produk yang sama digabung, alamat dan
/// catatan dibersihkan, koordinat hanya dikirim bila keduanya valid
/// (dibulatkan 6 desimal, seperti backend).
Map<String, dynamic> buildOrderRequestBody({
  required List<OrderLineRequest> items,
  required String metode,
  required String alamat,
  String? catatan,
  double? lat,
  double? lng,
}) {
  final merged = <int, int>{};
  for (final line in items) {
    if (line.quantity <= 0) continue;
    merged[line.productId] = (merged[line.productId] ?? 0) + line.quantity;
  }
  final cleanNote = AddressApiService.sanitizeText(
    catatan ?? '',
    maxLength: kOrderNoteMaxLength,
  );
  final body = <String, dynamic>{
    'items': [
      for (final entry in merged.entries)
        {'produkId': entry.key, 'qty': entry.value},
    ],
    'metode': metode,
    'alamat': AddressApiService.sanitizeText(
      alamat,
      maxLength: kOrderAddressMaxLength,
    ),
    if (cleanNote.isNotEmpty) 'catatan': cleanNote,
  };
  if (isValidPoint(lat, lng)) {
    body['lat'] = _round6(lat!);
    body['lng'] = _round6(lng!);
  }
  return body;
}

/// true bila [lat]/[lng] lengkap berpasangan dan berada dalam rentang.
bool isValidPoint(double? lat, double? lng) =>
    lat != null &&
    lng != null &&
    lat.isFinite &&
    lng.isFinite &&
    lat >= -90 &&
    lat <= 90 &&
    lng >= -180 &&
    lng <= 180;

double _round6(double value) => (value * 1e6).roundToDouble() / 1e6;
