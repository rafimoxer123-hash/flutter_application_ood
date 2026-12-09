import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/core/services/google_auth_service.dart';
import 'package:flutter_application_ood/features/auth/views/pusat_bantuan_page.dart';
import 'package:flutter_application_ood/features/auth/views/login_page.dart';
import 'package:flutter_application_ood/features/home/views/notifikasi_page.dart';
import 'package:flutter_application_ood/features/home/views/main_tab_controller.dart';
import 'package:flutter_application_ood/features/home/views/widgets/app_bottom_nav.dart';
import 'package:flutter_application_ood/features/warung/views/detail_warung_page.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/order_manager.dart';
import 'package:flutter_application_ood/features/cart/views/address_modal.dart';
import 'package:flutter_application_ood/features/cart/views/order_detail_page.dart';
import 'package:flutter_application_ood/features/cart/views/order_history_page.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';
import 'package:flutter_application_ood/features/warung/viewmodels/favorite_manager.dart';

class AkunPage extends StatefulWidget {
  final bool isEmbedded;
  const AkunPage({super.key, this.isEmbedded = false});

  @override
  State<AkunPage> createState() => _AkunPageState();
}

class _AkunPageState extends State<AkunPage> {
  // Tab aktif pada Bottom Navigation Bar (Index 3: Akun)
  final int _currentNavIndex = 3;

  // Skema warna konsisten Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _bodyBackground = Color(0xFFF7F5EC);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE5E2D9);
  static const Color _bannerBgColor = Color(0xFFF2ECE1);
  static const Color _accentOrange = Color(0xFFC05621);

  @override
  Widget build(BuildContext context) {
    // Dicatat agar dibuka kembali setelah browser di-refresh. Saat tampil
    // sebagai tab di HomePage tidak dicatat (HomePage yang mencatat tabnya).
    return RememberPage(
      name: PageNames.akun,
      enabled: !widget.isEmbedded,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          OrderManager.instance,
          FavoriteManager.instance,
          UserProfileManager.instance,
        ]),
        builder: (context, _) {
          final profile = UserProfileManager.instance;
          final activeCount = OrderManager.instance.activeOrdersCount;
          final historyCount = OrderManager.instance.historyCount;
          final favCount = FavoriteManager.instance.favoriteCount;

          return Scaffold(
            backgroundColor: _bodyBackground,
            body: SafeArea(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ==========================================
                    // 1. TOP BAR (Brand Logo & 3 Ikon Aksi)
                    // ==========================================
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Logo + Nama Pasar (di layar sempit nama boleh
                        // turun ke baris kedua agar tombol aksi tidak
                        // terdorong keluar layar)
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: _primaryGreen,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Transform.rotate(
                                  angle: -0.2,
                                  child: const Icon(
                                    Icons.eco_rounded,
                                    color: Color(0xFF86EFAC),
                                    size: 20,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  'Pasar Oro-Oro Dowo',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: _textColorDark,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // 3 Tombol Aksi (Notifikasi, Keranjang, Profil)
                        Row(
                          children: [
                            _buildTopSquareButton(
                              icon: Icons.notifications,
                              iconColor: const Color(0xFFD97706),
                              // Navigasi ke Halaman Notifikasi
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const NotifikasiPage(),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                            _buildTopSquareButton(
                              icon: Icons.shopping_basket_rounded,
                              iconColor: const Color(0xFF78553D),
                              // Berpindah ke Halaman Keranjang
                              onTap: () {
                                MainTabController.switchTab(2);
                              },
                            ),
                            const SizedBox(width: 8),
                            // Ikon Profil yang sedang aktif
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _primaryGreen,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.person,
                                color: Color(0xFF86EFAC),
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // ==========================================
                    // 2. KARTU PROFIL PENGGUNA (Dinamis via UserProfileManager)
                    // ==========================================
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              // Avatar Lingkaran (Inisial Otomatis dari Nama)
                              CircleAvatar(
                                radius: 30,
                                backgroundColor: _primaryGreen,
                                child: Text(
                                  profile.initials,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),

                              // Nama & Nomor HP Dinamis
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      profile.name,
                                      style: GoogleFonts.plusJakartaSans(
                                        color: _textColorDark,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      profile.phone,
                                      style: GoogleFonts.plusJakartaSans(
                                        color: _textColorMuted,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Tombol Edit Profil Interaktif
                              PressableScale(
                                pressedScale: 0.96,
                                child: ElevatedButton(
                                  onPressed: () {
                                    _showEditProfileModal(context);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _primaryGreen,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: Text(
                                    'Edit Profil',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          // 3 Badge Statistik Pesanan (Pesanan aktif, Riwayat, Favorit)
                          Text(
                            OrderManager.instance.usesServer
                                ? 'Pesanan dari akunmu di server.'
                                : 'Statistik contoh lokal; belum tersambung ke server.',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorMuted,
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _buildStatBadge(
                                  title: 'Pesanan aktif',
                                  value: '$activeCount',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildStatBadge(
                                  title: 'Riwayat',
                                  value: '$historyCount',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildStatBadge(
                                  title: 'Favorit',
                                  value: '$favCount',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ==========================================
                    // 3. KARTU PESANAN SAYA
                    // ==========================================
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pesanan Saya',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorDark,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Baris 1: Pesanan aktif
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pesanan aktif',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: _textColorDark,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$activeCount pesanan sedang diproses',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: _textColorMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                              TapSurface(
                                // Lihat detail pesanan aktif
                                onTap: () {
                                  if (OrderManager
                                      .instance
                                      .activeOrders
                                      .isNotEmpty) {
                                    _showActiveOrdersSheet(context);
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Tidak ada pesanan yang sedang diproses.',
                                        ),
                                        backgroundColor: _primaryGreen,
                                        duration: Duration(seconds: 1),
                                      ),
                                    );
                                  }
                                },
                                color: _bannerBgColor,
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    'Lihat semua',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: _textColorDark,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // Baris 2: Riwayat pesanan
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Riwayat pesanan',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: _textColorDark,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Lihat semua transaksi',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: _textColorMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                              TapSurface(
                                // Lihat riwayat transaksi
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const OrderHistoryPage(),
                                    ),
                                  );
                                },
                                color: _bannerBgColor,
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    'Lihat',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: _textColorDark,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ==========================================
                    // 4. KARTU ALAMAT TERSIMPAN
                    // ==========================================
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alamat Tersimpan',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorDark,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              // Ikon Pin Lokasi
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: _bannerBgColor,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.location_on,
                                  color: Color(0xFFDC2626),
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Alamat Utama Dinamis
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Alamat utama',
                                      style: GoogleFonts.plusJakartaSans(
                                        color: _textColorDark,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      profile.address,
                                      style: GoogleFonts.plusJakartaSans(
                                        color: _textColorMuted,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Tombol Ubah Alamat Interaktif
                              TapSurface(
                                onTap: () {
                                  showDeliveryAddressModal(
                                    context,
                                    currentAddress: profile.address,
                                    onAddressSelected: (newAddress) {
                                      UserProfileManager.instance.updateAddress(
                                        newAddress,
                                      );
                                    },
                                  );
                                },
                                color: _bannerBgColor,
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    'Ubah',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: _textColorDark,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ==========================================
                    // 5. KARTU WARUNG FAVORIT
                    // ==========================================
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Warung Favorit',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorDark,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (FavoriteManager.instance.warungNames.isEmpty)
                            Text(
                              'Belum ada warung favorit. Tekan ikon simpan di halaman warung.',
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorMuted,
                                fontSize: 12,
                              ),
                            )
                          else
                            SizedBox(
                              height: 142,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount:
                                    FavoriteManager.instance.warungNames.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 12),
                                itemBuilder: (context, index) {
                                  final name = FavoriteManager
                                      .instance
                                      .warungNames[index];
                                  final warung = WarungRepository.instance
                                      .getWarungByName(name);
                                  if (warung == null) {
                                    return const SizedBox.shrink();
                                  }
                                  return SizedBox(
                                    width: 138,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Stack(
                                          children: [
                                            PressableScale(
                                              pressedScale: 0.97,
                                              child: InkWell(
                                                onTap: () => Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        DetailWarungPage(
                                                          warung: warung,
                                                        ),
                                                  ),
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  child: SizedBox(
                                                    height: 82,
                                                    width: 138,
                                                    child: Image.network(
                                                      warung.heroImageUrl,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (_, _, _) =>
                                                          Container(
                                                            color: Colors
                                                                .grey
                                                                .shade200,
                                                            child: const Icon(
                                                              Icons.restaurant,
                                                            ),
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Positioned(
                                              right: 4,
                                              top: 4,
                                              child: IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                style: IconButton.styleFrom(
                                                  backgroundColor: Colors.white,
                                                ),
                                                icon: const Icon(
                                                  Icons.close_rounded,
                                                  size: 16,
                                                ),
                                                onPressed: () => FavoriteManager
                                                    .instance
                                                    .removeFavorite(name),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          warung.name,
                                          style: GoogleFonts.plusJakartaSans(
                                            color: _textColorDark,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          warung.category,
                                          style: GoogleFonts.plusJakartaSans(
                                            color: _textColorMuted,
                                            fontSize: 10.5,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // =========================================================================
                    // 6. KARTU BANTUAN -> NAVIGASI KE PUSAT BANTUAN PAGE
                    // =========================================================================
                    PressableScale(
                      pressedScale: 0.98,
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          // -----------------------------------------------------------------
                          // KHUSUS BAGIAN INI:
                          // Menghubungkan kartu 'Bantuan' ke PusatBantuanPage
                          // -----------------------------------------------------------------
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const PusatBantuanPage(),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Row(
                              children: [
                                // Ikon Bantuan Kuning/Oranye
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.support_agent_rounded,
                                    color: Color(0xFFD97706),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),

                                // Judul & Keterangan
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Bantuan',
                                        style: GoogleFonts.plusJakartaSans(
                                          color: _textColorDark,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'FAQ, bantuan pesanan, dan kontak dukungan',
                                        style: GoogleFonts.plusJakartaSans(
                                          color: _textColorMuted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Panah Kanan (Solid arrow sesuai Frame 6)
                                const Icon(
                                  Icons.arrow_right,
                                  color: Color(0xFF1E232A),
                                  size: 24,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // ==========================================
                    // GARIS PEMISAH SEBELUM TOMBOL KELUAR
                    // ==========================================
                    const Divider(color: _borderColor, thickness: 1, height: 1),

                    const SizedBox(height: 18),

                    // ==========================================
                    // 7. TOMBOL KELUAR (LOGOUT)
                    // ==========================================
                    PressableScale(
                      pressedScale: 0.98,
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton(
                          // Keluar akun dan kembali ke halaman Login
                          onPressed: () {
                            AuthSession.instance.clear();
                            // Lepas juga sesi Google agar login berikutnya bisa pilih akun lain
                            GoogleAuthService.instance.signOut();
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const LoginPage(),
                              ),
                              (route) => false,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: _borderColor),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Keluar',
                            style: GoogleFonts.plusJakartaSans(
                              color: _accentOrange,
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),

            // ==========================================
            // 8. BOTTOM NAVIGATION BAR
            // ==========================================
            bottomNavigationBar: widget.isEmbedded
                ? null
                : AppBottomNav(
                    currentIndex: _currentNavIndex,
                    onTap: (index) {
                      MainTabController.switchTab(index);
                    },
                  ),
          );
        },
      ),
    );
  }

  // Modal Bottom Sheet untuk melihat daftar pesanan aktif.
  // Pesanan akun (server) dimuat ulang saat sheet dibuka dan daftarnya
  // ikut diperbarui begitu data baru datang.
  void _showActiveOrdersSheet(BuildContext context) {
    if (OrderManager.instance.usesServer) {
      unawaited(OrderManager.instance.refreshFromServer());
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => AnimatedBuilder(
        animation: OrderManager.instance,
        builder: (ctx, _) {
        final orders = OrderManager.instance.activeOrders;
        if (orders.isEmpty) {
          // Semua pesanan sudah selesai/dibatalkan sejak sheet dibuka
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              child: Text(
                'Tidak ada pesanan yang sedang diproses.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorMuted,
                  fontSize: 13,
                ),
              ),
            ),
          );
        }
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Daftar Pesanan Aktif',
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(
                        Icons.close,
                        color: _textColorMuted,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...orders.map((o) {
                  final server = o.server;
                  // Status pembayaran di bawah kartu. Pesanan online Baru
                  // yang belum dibayar sudah berstatus "Menunggu
                  // pembayaran"/"Pembayaran gagal" di atas, jadi yang tampil
                  // metode bayarnya agar teksnya tidak dobel.
                  final paymentLabel = server == null
                      ? null
                      : paymentStatusLabel(server);
                  final footnote = paymentLabel == null
                      ? 'Estimasi: ${o.estimatedTime}'
                      : (paymentLabel == o.status
                            ? o.paymentMethod
                            : paymentLabel);
                  // Status yang berupa status pembayaran diberi warna lencana
                  // pembayarannya (kuning menunggu, merah gagal)
                  final badge = server == null
                      ? null
                      : orderPaymentBadge(server);
                  final (Color chipBackground, Color chipColor) =
                      switch (badge != null && badge.label == o.status
                          ? badge.tone
                          : null) {
                        PaymentBadgeTone.pending => (
                          const Color(0xFFFEF3C7),
                          const Color(0xFFB45309),
                        ),
                        PaymentBadgeTone.problem => (
                          const Color(0xFFFEE2E2),
                          const Color(0xFFB91C1C),
                        ),
                        _ => (
                          const Color(0xFFDCFCE7),
                          const Color(0xFF15803D),
                        ),
                      };
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TapSurface(
                      pressedScale: 0.98,
                      color: const Color(0xFFF9F8F3),
                      borderRadius: BorderRadius.circular(12),
                      border: const BorderSide(color: _borderColor),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => OrderDetailPage(order: o),
                          ),
                        );
                      },
                      child: Padding(
                        // 14 + 1: garis tepi 1 px kini digambar di atas isi,
                        // jadi jaraknya ditambahkan agar tata letak tetap sama
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  o.orderId,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: _primaryGreen,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: chipBackground,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      o.status,
                                      textAlign: TextAlign.end,
                                      style: GoogleFonts.plusJakartaSans(
                                        color: chipColor,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              o.warungName,
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorDark,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              o.itemsSummary,
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorMuted,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    footnote,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: _accentOrange,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Rp${o.totalPayment.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: _textColorDark,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
        },
      ),
    );
  }

  // Helper Widget: Kartu Statistik Kecil (Pesanan aktif, Riwayat, Favorit)
  Widget _buildStatBadge({required String title, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: _bannerBgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Helper Widget: Tombol Kotak Sudut Membulat Top Bar
  Widget _buildTopSquareButton({
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return TapSurface(
      onTap: onTap,
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: const BorderSide(color: _borderColor),
      child: SizedBox(
        width: 36,
        height: 36,
        child: Icon(icon, color: iconColor, size: 18),
      ),
    );
  }

  // =========================================================================
  // MODAL BOTTOM SHEET: FORMULIR EDIT PROFIL PENGGUNA
  // =========================================================================
  void _showEditProfileModal(BuildContext context) {
    final currentProfile = UserProfileManager.instance;
    final nameController = TextEditingController(text: currentProfile.name);
    final phoneController = TextEditingController(text: currentProfile.phone);
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: MediaQuery.of(bottomSheetContext).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Garis Handle Atas
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header Modal: Ikon, Judul, dan Tombol Tutup
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.edit_note_rounded,
                              color: _primaryGreen,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Edit Profil Pengguna',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorDark,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(bottomSheetContext),
                        icon: const Icon(
                          Icons.close,
                          color: _textColorMuted,
                          size: 20,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Perbarui nama lengkap dan nomor telepon aktif akun Anda.',
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorMuted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Field 1: Nama Lengkap
                  Text(
                    'Nama Lengkap',
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorDark,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: nameController,
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorDark,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Masukkan nama lengkap',
                      prefixIcon: const Icon(
                        Icons.person_outline_rounded,
                        color: _textColorMuted,
                        size: 20,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF9F8F3),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: _borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: _borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: _primaryGreen,
                          width: 1.5,
                        ),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Nama lengkap tidak boleh kosong';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Field 2: Nomor Telepon
                  Text(
                    'Nomor Telepon',
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorDark,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorDark,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Contoh: +62 812 3456 7890',
                      prefixIcon: const Icon(
                        Icons.phone_outlined,
                        color: _textColorMuted,
                        size: 20,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF9F8F3),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: _borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: _borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: _primaryGreen,
                          width: 1.5,
                        ),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Nomor telepon tidak boleh kosong';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  // Tombol Aksi: Simpan Perubahan
                  PressableScale(
                    pressedScale: 0.98,
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () async {
                          final form = formKey.currentState;
                          if (form == null || !form.validate()) return;

                          try {
                            await UserProfileManager.instance.updateProfile(
                              name: nameController.text.trim(),
                              phone: phoneController.text.trim(),
                            );
                            if (!context.mounted ||
                                !bottomSheetContext.mounted) {
                              return;
                            }
                            Navigator.pop(bottomSheetContext);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Profil berhasil diperbarui!'),
                                backgroundColor: _primaryGreen,
                                duration: Duration(seconds: 2),
                              ),
                            );
                          } catch (error) {
                            if (!bottomSheetContext.mounted) return;
                            ScaffoldMessenger.of(
                              bottomSheetContext,
                            ).showSnackBar(
                              SnackBar(
                                content: Text('Profil gagal disimpan: $error'),
                                backgroundColor: Colors.red.shade700,
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryGreen,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          'Simpan Perubahan',
                          style: GoogleFonts.plusJakartaSans(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ).whenComplete(() {
      nameController.dispose();
      phoneController.dispose();
    });
  }
}
