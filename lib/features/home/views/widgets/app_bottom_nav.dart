import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/features/home/views/main_tab_controller.dart';

/// Satu entri tab pada bar navigasi bawah utama.
class AppNavTab {
  const AppNavTab({
    required this.logicalIndex,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  /// Indeks LOGIS tab (lihat [MainTabController]): posisi di IndexedStack
  /// HomePage dan nilai untuk MainTabController.switchTab.
  final int logicalIndex;

  /// Teks label di bawah ikon
  final String label;

  /// Ikon saat tab tidak aktif
  final IconData icon;

  /// Ikon saat tab aktif
  final IconData activeIcon;
}

/// ============================================================================
/// AppBottomNav: bar navigasi bawah bersama untuk semua halaman utama.
///
/// Urutan TAMPIL: Beranda, Pasar, Warung, Keranjang, Akun.
/// Indeks yang diterima ([currentIndex]) dan dikirim ([onTap]) selalu indeks
/// LOGIS (0 Beranda, 1 Warung, 2 Keranjang, 3 Akun, 4 Pasar), sehingga semua
/// pemanggilan MainTabController.switchTab(n) yang sudah ada tetap berlaku.
/// Halaman pemakai cukup menentukan tab aktif dan aksi saat tab diketuk.
///
/// Animasi: ikon tab yang baru dipilih meloncat kecil, dan ikon Keranjang
/// menampilkan bulatan jumlah porsi yang meletup saat isinya bertambah (ikon
/// itu juga menjadi tujuan animasi "terbang ke keranjang").
/// ============================================================================
class AppBottomNav extends StatefulWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  /// Indeks LOGIS tab yang sedang aktif
  final int currentIndex;

  /// Dipanggil dengan indeks LOGIS tab yang diketuk
  final ValueChanged<int> onTap;

  /// Tabel tab sesuai urutan tampil di bar
  /// (posisi di daftar = posisi visual, [AppNavTab.logicalIndex] = indeks logis).
  static const List<AppNavTab> tabs = [
    AppNavTab(
      logicalIndex: MainTabController.berandaTab,
      label: 'Beranda',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_filled,
    ),
    // Ikon gedung bersejarah: halaman tentang sejarah & profil pasar
    AppNavTab(
      logicalIndex: MainTabController.pasarTab,
      label: 'Pasar',
      icon: Icons.account_balance_outlined,
      activeIcon: Icons.account_balance,
    ),
    AppNavTab(
      logicalIndex: MainTabController.warungTab,
      label: 'Warung',
      icon: Icons.storefront_outlined,
      activeIcon: Icons.storefront_rounded,
    ),
    AppNavTab(
      logicalIndex: MainTabController.keranjangTab,
      label: 'Keranjang',
      icon: Icons.shopping_basket_outlined,
      activeIcon: Icons.shopping_basket,
    ),
    AppNavTab(
      logicalIndex: MainTabController.akunTab,
      label: 'Akun',
      icon: Icons.person_outline,
      activeIcon: Icons.person,
    ),
  ];

  /// Posisi visual di bar untuk [logicalIndex]; -1 bila tidak dikenal.
  static int visualIndexOf(int logicalIndex) =>
      tabs.indexWhere((tab) => tab.logicalIndex == logicalIndex);

  /// Indeks logis untuk posisi visual [visualIndex] di bar.
  static int logicalIndexAt(int visualIndex) => tabs[visualIndex].logicalIndex;

  // Skema warna bar (sama seperti bar navigasi sebelumnya di tiap halaman)
  static const Color _selectedColor = Color(0xFF16392A);
  static const Color _unselectedColor = Color(0xFF9CA3AF);
  static const Color _borderColor = Color(0xFFE5E2D9);

  @override
  State<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends State<AppBottomNav> {
  // Bertambah setiap kali tab aktif berganti. Dipakai sebagai kunci ikon aktif
  // supaya ikon itu dipasang ulang dan meloncat. Nilai 0 = bar baru tampil,
  // ikon aktif diam.
  int _hopSerial = 0;

  @override
  void didUpdateWidget(AppBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) _hopSerial++;
  }

  /// Ikon satu tab. Tab Keranjang memakai ikon berbadge jumlah porsi.
  Widget _buildIcon(AppNavTab tab, {required bool active}) {
    final iconData = active ? tab.activeIcon : tab.icon;
    if (tab.logicalIndex != MainTabController.keranjangTab) {
      return Icon(iconData);
    }
    return CartBadgeIcon(
      icon: iconData,
      labelStyle: GoogleFonts.plusJakartaSans(
        fontSize: 10,
        height: 1.1,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF1E232A),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Indeks logis tak dikenal: bar tetap tampil dengan Beranda sebagai tab aktif
    final visualIndex = AppBottomNav.visualIndexOf(widget.currentIndex);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: AppBottomNav._borderColor, width: 1),
        ),
      ),
      child: BottomNavigationBar(
        currentIndex: visualIndex < 0 ? 0 : visualIndex,
        // Posisi visual yang diketuk diterjemahkan kembali ke indeks logis
        onTap: (index) => widget.onTap(AppBottomNav.logicalIndexAt(index)),
        backgroundColor: Colors.white,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppBottomNav._selectedColor,
        unselectedItemColor: AppBottomNav._unselectedColor,
        selectedLabelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
        unselectedLabelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
        items: [
          for (final tab in AppBottomNav.tabs)
            BottomNavigationBarItem(
              icon: _buildIcon(tab, active: false),
              // Ikon aktif meloncat sekali setiap kali tabnya baru dipilih
              activeIcon: HopOnce(
                key: ValueKey('hop-${tab.logicalIndex}-$_hopSerial'),
                play: _hopSerial > 0,
                child: _buildIcon(tab, active: true),
              ),
              label: tab.label,
            ),
        ],
      ),
    );
  }
}
