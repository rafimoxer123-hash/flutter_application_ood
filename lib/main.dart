import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_ood/features/auth/views/login_page.dart';
import 'package:flutter_application_ood/features/auth/views/register_page.dart';
import 'package:flutter_application_ood/features/home/views/home_page.dart';
import 'package:flutter_application_ood/features/warung/views/detail_warung_page.dart';
import 'package:flutter_application_ood/features/warung/views/detail_produk_page.dart';
import 'package:flutter_application_ood/features/cart/views/pilih_pembayaran_page.dart';
import 'package:flutter_application_ood/features/cart/views/validasi_transaksi_page.dart';
import 'package:flutter_application_ood/features/home/views/notifikasi_page.dart';
import 'package:flutter_application_ood/features/auth/views/pusat_bantuan_page.dart';
import 'package:flutter_application_ood/features/home/views/kategori_kuliner_page.dart';
import 'package:flutter_application_ood/core/navigation/app_route_observer.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/core/services/local_app_storage.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/cart_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/order_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/review_manager.dart';
import 'package:flutter_application_ood/features/warung/viewmodels/favorite_manager.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalAppStorage.initialize();
  await Future.wait([
    UserProfileManager.instance.loadFromStorage(),
    CartManager.instance.loadFromStorage(),
    OrderManager.instance.loadFromStorage(),
    FavoriteManager.instance.loadFromStorage(),
    ReviewManager.instance.loadFromStorage(),
    // Tunggu data toko maksimal 4 detik agar layar tidak putih lama bila
    // backend lambat; bila belum selesai, pemuatan tetap berjalan dan
    // Beranda/daftar warung ikut ter-update saat data datang.
    WarungRepository.instance.loadFromApi().timeout(
      const Duration(seconds: 4),
      onTimeout: () {},
    ),
  ]);
  // Web: sesi login tab ini tetap ada setelah browser di-refresh
  AuthSession.instance.restore();
  // Profil disimpan di localStorage (dipakai bersama semua tab), token di
  // sessionStorage (per tab). Bila tab lain sudah login dengan akun berbeda,
  // jangan pulihkan sesi tab ini: kembali ke halaman login.
  final sessionEmail = AuthSession.instance.email?.toLowerCase();
  if (sessionEmail != null &&
      sessionEmail != UserProfileManager.instance.email.toLowerCase()) {
    AuthSession.instance.clear();
    PageMemory.instance.clear();
  }
  // Sesi yang dipulihkan: pesanan akun dimuat dari backend di latar belakang
  // (login berikutnya memicu pemuatan lewat listener AuthSession)
  if (AuthSession.instance.isAuthenticated) {
    unawaited(OrderManager.instance.refreshFromServer());
  }
  // Mengatur warna status bar sistem agar serasi dengan header hijau gelap
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static const String _defaultRoute = '/login';

  static final Map<String, WidgetBuilder> _routes = {
    '/login': (context) => const LoginPage(),
    '/register': (context) => const RegisterPage(),
    '/home': (context) => const HomePage(initialIndex: 0),
    '/warung': (context) => const HomePage(initialIndex: 1),
    '/cart': (context) => const HomePage(initialIndex: 2),
    '/akun': (context) => const HomePage(initialIndex: 3),
    // Tab "Pasar" (tentang Pasar Oro-Oro Dowo), indeks logis 4
    '/pasar': (context) => const HomePage(initialIndex: 4),
    '/detail-warung': (context) => const DetailWarungPage(),
    '/detail-produk': (context) => const DetailProdukPage(),
    '/pilih-pembayaran': (context) => const PilihPembayaranPage(),
    '/validasi-transaksi': (context) => const ValidasiTransaksiPage(),
    '/notifikasi': (context) => const NotifikasiPage(),
    '/pusat-bantuan': (context) => const PusatBantuanPage(),
    '/kategori-kuliner': (context) => const KategoriKulinerPage(),
  };

  /// Perilaku lama: buka rute sesuai URL awal, atau halaman login.
  static List<Route<dynamic>> _defaultInitialRoutes(String name) {
    final routeName = _routes.containsKey(name) ? name : _defaultRoute;
    return [
      MaterialPageRoute<dynamic>(
        settings: RouteSettings(name: routeName),
        builder: _routes[routeName]!,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pasar Oro-Oro Dowo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF9F8F3),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF16392A),
          primary: const Color(0xFF16392A),
        ),
      ),
      // Rute awal dimulai dari LoginPage
      initialRoute: _defaultRoute,
      routes: _routes,
      // Halaman pemantau pesanan tahu kapan tertutup/tampil lagi (RouteAware)
      navigatorObservers: [appRouteObserver],
      // Web: setelah refresh, buka kembali tumpukan halaman terakhir
      // (lihat PageMemory/RememberPage); selain itu perilaku lama.
      onGenerateInitialRoutes: (initialRouteName) =>
          PageRegistry.initialRoutes(initialRouteName, _defaultInitialRoutes),
    );
  }
}
