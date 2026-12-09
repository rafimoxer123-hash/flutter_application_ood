import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Platform non-web: pegangan "malas". Tidak ada yang dibuka sampai
/// [navigate] dipanggil, jadi tidak ada pop-up yang bisa diblokir.
class PaymentWindow {
  PaymentWindow._();

  /// Menyiapkan pegangan jendela pembayaran (di luar web belum membuka apa
  /// pun). Aman dipanggil di handler ketukan seperti di web.
  static PaymentWindow open() => PaymentWindow._();

  bool _closed = false;

  /// true sampai [close] dipanggil.
  bool get opened => !_closed;

  /// Membuka [url] di browser dalam aplikasi (Custom Tabs/SFSafariViewController),
  /// atau di browser biasa bila tidak bisa. false bila keduanya gagal.
  Future<bool> navigate(String url) async {
    if (_closed) return false;
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      return false;
    }
    try {
      if (await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) return true;
    } catch (error) {
      debugPrint('PaymentWindow: browser dalam aplikasi gagal: $error');
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('PaymentWindow: halaman pembayaran gagal dibuka: $error');
      return false;
    }
  }

  /// Selesai dipakai. Di luar web belum ada jendela yang perlu ditutup.
  void close() {
    _closed = true;
  }
}
