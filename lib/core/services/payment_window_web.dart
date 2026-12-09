import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// Web: tab baru yang dibuka sinkron saat pembeli mengetuk tombol bayar,
/// lalu diarahkan ke halaman Snap setelah sesi pembayaran dibuat.
class PaymentWindow {
  PaymentWindow._(this._window);

  web.Window? _window;

  /// Membuka tab kosong SEKARANG. Harus dipanggil langsung dari handler
  /// ketukan (sebelum await) agar tidak diblokir browser.
  ///
  /// Tanpa "noopener" (dengan noopener, window.open mengembalikan null dan
  /// tab tidak bisa diarahkan/ditutup lagi). Sebagai gantinya `opener` tab
  /// baru langsung dikosongkan: halaman yang nanti dimuat di sana (Snap,
  /// halaman bank/simulator) tidak bisa mengarahkan tab toko ini ke alamat
  /// lain (reverse tabnabbing). Pegangan [_window] milik aplikasi tetap
  /// dipakai untuk mengarahkan dan menutup tab selama masih kosong, dan
  /// halaman selesai bayar tetap bisa menutup dirinya sendiri (tab dibuka
  /// oleh skrip).
  static PaymentWindow open() {
    web.Window? window;
    try {
      window = web.window.open('', '_blank');
    } catch (error) {
      debugPrint('PaymentWindow: tab pembayaran tidak bisa dibuka: $error');
    }
    if (window != null) {
      _disownOpener(window);
      _showPreparing(window);
    }
    return PaymentWindow._(window);
  }

  // window.opener = null pada tab baru (masih about:blank, jadi masih
  // satu origin dengan toko dan boleh diubah dari sini).
  static void _disownOpener(web.Window window) {
    try {
      window.opener = null;
    } catch (error) {
      debugPrint('PaymentWindow: opener tab tidak bisa dikosongkan: $error');
    }
  }

  /// false bila browser memblokir tab baru, atau tab sudah ditutup.
  bool get opened {
    final window = _window;
    if (window == null) return false;
    try {
      return !window.closed;
    } catch (_) {
      return false;
    }
  }

  /// Mengarahkan tab ke halaman pembayaran [url]. false bila tab tidak ada
  /// (diblokir/ditutup) atau tautannya bukan http(s).
  Future<bool> navigate(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      return false;
    }
    final window = _window;
    if (window == null || !opened) return false;
    try {
      window.location.href = uri.toString();
      return true;
    } catch (error) {
      debugPrint('PaymentWindow: tab pembayaran gagal diarahkan: $error');
      return false;
    }
  }

  /// Menutup tab (mis. pesanan/sesi pembayaran gagal dibuat).
  void close() {
    final window = _window;
    _window = null;
    if (window == null) return;
    try {
      if (!window.closed) window.close();
    } catch (_) {}
  }

  // Pesan singkat di tab kosong selama server membuat sesi pembayaran.
  static void _showPreparing(web.Window window) {
    try {
      final doc = window.document;
      doc.title = 'Menyiapkan pembayaran…';
      final viewport = doc.createElement('meta')
        ..setAttribute('name', 'viewport')
        ..setAttribute('content', 'width=device-width, initial-scale=1');
      doc.head?.appendChild(viewport);
      final body = doc.body;
      if (body == null) return;
      body.style.cssText =
          'margin:0;min-height:100vh;display:flex;align-items:center;'
          'justify-content:center;padding:24px;box-sizing:border-box;'
          'background:#F9F8F3;color:#16392A;text-align:center;'
          'font:600 16px/1.5 system-ui,-apple-system,"Segoe UI",Roboto,'
          'sans-serif;';
      body.textContent = 'Menyiapkan halaman pembayaran…';
    } catch (_) {
      // Isi tab kosong hanya penanda; abaikan bila tidak bisa ditulis
    }
  }
}
