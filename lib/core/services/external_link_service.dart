import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// ============================================================================
/// ExternalLinkService: membuka tautan lacak kurir dan panggilan telepon ke
/// driver.
///
/// Halaman pembayaran Midtrans TIDAK dibuka dari sini, melainkan lewat
/// PaymentWindow (core/services/payment_window.dart): di web tab-nya harus
/// dibuka sinkron saat tombol diketuk agar tidak diblokir browser, dan
/// tautannya selalu diminta ulang dari server (sesi lama bisa sudah tidak
/// berlaku).
/// ============================================================================
abstract final class ExternalLinkService {
  /// Membuka tautan http(s) di luar aplikasi. false bila gagal.
  static Future<bool> openWebLink(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      return false;
    }
    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
    } catch (error) {
      debugPrint('ExternalLinkService: gagal membuka $uri: $error');
      return false;
    }
  }

  /// Membuka aplikasi telepon untuk nomor [phone]. false bila gagal.
  static Future<bool> call(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.isEmpty) return false;
    try {
      return await launchUrl(Uri(scheme: 'tel', path: digits));
    } catch (error) {
      debugPrint('ExternalLinkService: gagal menelepon: $error');
      return false;
    }
  }
}
