import 'package:flutter/foundation.dart';

/// ============================================================================
/// VIEWMODEL / UI CONTROLLER: MainTabController
/// Pengendali Tab Utama Aplikasi untuk Navigasi Antar Tab (Beranda, Warung, Keranjang, Akun, Pasar)
/// Menggunakan ValueNotifier agar dapat diakses dari halaman/widget manapun secara global
///
/// Indeks tab bersifat LOGIS dan tetap: 0 Beranda, 1 Warung, 2 Keranjang,
/// 3 Akun, 4 Pasar (urutan anak IndexedStack di HomePage). Urutan TAMPIL di
/// bar navigasi bawah bisa berbeda (Pasar tepat di samping Beranda), lihat
/// tabel tab di AppBottomNav.
/// ============================================================================
class MainTabController {
  // Indeks logis tiap tab
  static const int berandaTab = 0;
  static const int warungTab = 1;
  static const int keranjangTab = 2;
  static const int akunTab = 3;
  static const int pasarTab = 4;

  /// Jumlah tab utama (indeks logis yang valid: 0 sampai tabCount - 1)
  static const int tabCount = 5;

  static final ValueNotifier<int> currentTab = ValueNotifier<int>(0);

  /// Apakah [index] adalah indeks logis tab yang valid
  static bool isValidTab(int index) => index >= 0 && index < tabCount;

  /// Berpindah tab secara instan tanpa mereset status halaman (IndexedStack)
  static void switchTab(int index) {
    if (isValidTab(index)) {
      currentTab.value = index;
    }
  }
}
