import 'package:flutter/material.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/features/auth/views/akun_page.dart';
import 'package:flutter_application_ood/features/auth/views/email_verification_page.dart';
import 'package:flutter_application_ood/features/auth/views/login_page.dart';
import 'package:flutter_application_ood/features/auth/views/lupa_sandi_page.dart';
import 'package:flutter_application_ood/features/auth/views/pusat_bantuan_page.dart';
import 'package:flutter_application_ood/features/auth/views/register_page.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/cart/views/order_detail_page.dart';
import 'package:flutter_application_ood/features/cart/views/order_history_page.dart';
import 'package:flutter_application_ood/features/cart/views/pilih_pembayaran_page.dart';
import 'package:flutter_application_ood/features/cart/views/shopping_cart_page.dart';
import 'package:flutter_application_ood/features/cart/views/validasi_transaksi_page.dart';
import 'package:flutter_application_ood/features/home/views/home_page.dart';
import 'package:flutter_application_ood/features/home/views/kategori_kuliner_page.dart';
import 'package:flutter_application_ood/features/home/views/main_tab_controller.dart';
import 'package:flutter_application_ood/features/home/views/notifikasi_page.dart';
import 'package:flutter_application_ood/features/market/views/market_page.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';
import 'package:flutter_application_ood/features/warung/views/detail_produk_page.dart';
import 'package:flutter_application_ood/features/warung/views/detail_warung_page.dart';
import 'package:flutter_application_ood/features/warung/views/warung_list_page.dart';

/// Nama halaman yang dipakai [RememberPage] dan [PageRegistry].
/// Terpisah dari nama rute MaterialApp agar tidak saling memengaruhi.
abstract final class PageNames {
  static const login = 'login';
  static const register = 'register';
  static const emailVerification = 'verifikasi-email';
  static const lupaSandi = 'lupa-sandi';
  static const home = 'home';
  static const akun = 'akun';
  static const keranjang = 'keranjang';
  static const warungList = 'daftar-warung';
  static const pusatBantuan = 'pusat-bantuan';
  static const notifikasi = 'notifikasi';
  static const riwayatPesanan = 'riwayat-pesanan';
  static const detailPesanan = 'detail-pesanan';
  static const pilihPembayaran = 'pilih-pembayaran';
  static const validasiTransaksi = 'validasi-transaksi';
  static const kategoriKuliner = 'kategori-kuliner';
  static const detailWarung = 'detail-warung';
  static const detailProduk = 'detail-produk';
  static const market = 'pasar';
}

/// ============================================================================
/// PageRegistry: membangun kembali halaman dari [SavedPage].
/// Setiap halaman yang memakai [RememberPage] harus punya entri di sini dengan
/// nama dan kunci args yang sama. Data yang tidak valid/sudah tidak ada
/// (mis. warung dihapus) membuat halaman dilewati, bukan error.
/// ============================================================================
abstract final class PageRegistry {
  static String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;
  static int? _int(Object? v) => v is num ? v.toInt() : null;

  /// Widget untuk halaman tersimpan, atau null bila tidak bisa dipulihkan.
  static Widget? build(SavedPage page) {
    final a = page.args;
    switch (page.name) {
      case PageNames.login:
        // 'kembali': dibuka dari checkout, setelah masuk kembali ke sana
        return LoginPage(returnAfterLogin: a['kembali'] == true);
      case PageNames.register:
        return const RegisterPage();
      case PageNames.emailVerification:
        final email = _str(a['email']);
        if (email == null) return null;
        return EmailVerificationPage(
          email: email,
          initialMode: _str(a['mode']) ?? 'email',
          name: _str(a['name']) ?? '',
          phone: _str(a['phone']) ?? '',
          expiryMinutes: _int(a['expiryMinutes']) ?? 10,
          // Kode sudah dikirim sebelum refresh; jangan kunci tombol kirim ulang lagi
          initialResendCooldownSeconds: 0,
        );
      case PageNames.lupaSandi:
        return LupaSandiPage(emailAwal: _str(a['email']) ?? '');
      case PageNames.home:
        // Indeks logis tab 0..4 (4 = Pasar), lihat MainTabController
        final tab = _int(a['tab']) ?? 0;
        return HomePage(
          initialIndex: tab.clamp(0, MainTabController.tabCount - 1),
        );
      case PageNames.akun:
        return const AkunPage();
      case PageNames.keranjang:
        return const ShoppingCartPage();
      case PageNames.warungList:
        return const WarungListPage();
      case PageNames.pusatBantuan:
        return const PusatBantuanPage();
      case PageNames.notifikasi:
        return const NotifikasiPage();
      case PageNames.riwayatPesanan:
        return const OrderHistoryPage();
      case PageNames.detailPesanan:
        final order = a['order'];
        if (order is! Map) return null;
        final model = OrderItemModel.fromJson(Map<String, dynamic>.from(order));
        if (model.orderId.isEmpty) return null;
        return OrderDetailPage(order: model);
      case PageNames.pilihPembayaran:
        return PilihPembayaranPage(
          totalAmount: _int(a['totalAmount']),
          initialMethod:
              _str(a['initialMethod']) ?? 'QRIS (GoPay, OVO, ShopeePay, Dana)',
        );
      case PageNames.validasiTransaksi:
        // Pesanan backend: cukup kode pesanan (data dan status bayar diambil
        // dari server; tautan pembayaran diminta ulang saat "Bayar sekarang")
        final serverCode = _str(a['serverOrderCode']);
        if (serverCode != null) {
          return ValidasiTransaksiPage(serverOrderCode: serverCode);
        }
        return ValidasiTransaksiPage(
          orderNumber: _str(a['orderNumber']),
          estimatedTime: _str(a['estimatedTime']) ?? '25–35 menit',
          deliveryAddress: _str(a['deliveryAddress']),
          totalPayment: _int(a['totalPayment']),
          paymentMethod: _str(a['paymentMethod']),
        );
      case PageNames.kategoriKuliner:
        return KategoriKulinerPage(
          initialCategory: _str(a['category']) ?? 'Jajanan Manis',
        );
      case PageNames.detailWarung:
        final repo = WarungRepository.instance;
        final id = _int(a['id']);
        final name = _str(a['name']);
        final warung =
            (id != null
                ? repo.getAllWarungs().where((w) => w.id == id).firstOrNull
                : null) ??
            (name != null ? repo.getWarungByName(name) : null);
        if (warung == null) return null;
        return DetailWarungPage(warung: warung);
      case PageNames.detailProduk:
        return const DetailProdukPage();
      case PageNames.market:
        // Warung yang ditonjolkan boleh kosong/sudah tidak ada: denah tetap tampil
        return MarketPage(highlightWarungId: _int(a['highlight']));
    }
    return null;
  }

  /// Rute awal saat aplikasi dimuat: tumpukan halaman tersimpan bila ada,
  /// selain itu [fallback] (perilaku lama).
  static List<Route<dynamic>> initialRoutes(
    String initialRouteName,
    List<Route<dynamic>> Function(String) fallback,
  ) {
    final saved = PageMemory.instance.readSaved();
    final routes = <Route<dynamic>>[];
    var skipped = false;
    for (final page in saved) {
      // Data tersimpan bisa usang/rusak (mis. model berubah antar versi):
      // halaman yang gagal dibangun dilewati, bukan membuat aplikasi error.
      Widget? widget;
      try {
        widget = build(page);
      } catch (error) {
        debugPrint('PageRegistry: gagal memulihkan ${page.name}: $error');
        widget = null;
      }
      if (widget == null) {
        skipped = true;
        continue;
      }
      final index = routes.length;
      final restored = widget;
      routes.add(
        MaterialPageRoute<dynamic>(
          // Rute hasil pemulihan sengaja TIDAK diberi nama dari tabel rute
          // MaterialApp: nama rute dilaporkan ke address bar browser, dan
          // URL seperti #/validasi-transaksi yang dibuka di tab baru akan
          // membuka halaman itu tanpa data. "/" tidak ada di tabel rute,
          // jadi tab baru dengan URL ini jatuh ke halaman login.
          settings: RouteSettings(
            name: index == 0 ? '/' : null,
            arguments: {PageMemory.restoreIndexKey: index},
          ),
          builder: (_) => restored,
        ),
      );
    }
    // Tumpukan yang tidak bisa dipulihkan utuh tidak dipakai lagi
    if (skipped && routes.isEmpty) PageMemory.instance.clear();
    return routes.isNotEmpty ? routes : fallback(initialRouteName);
  }
}
