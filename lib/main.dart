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
import 'package:flutter_application_ood/core/services/local_app_storage.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/cart_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/order_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/review_manager.dart';
import 'package:flutter_application_ood/features/warung/viewmodels/favorite_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalAppStorage.initialize();
  await Future.wait([
    UserProfileManager.instance.loadFromStorage(),
    CartManager.instance.loadFromStorage(),
    OrderManager.instance.loadFromStorage(),
    FavoriteManager.instance.loadFromStorage(),
    ReviewManager.instance.loadFromStorage(),
  ]);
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
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginPage(),
        '/register': (context) => const RegisterPage(),
        '/home': (context) => const HomePage(initialIndex: 0),
        '/warung': (context) => const HomePage(initialIndex: 1),
        '/cart': (context) => const HomePage(initialIndex: 2),
        '/akun': (context) => const HomePage(initialIndex: 3),
        '/detail-warung': (context) => const DetailWarungPage(),
        '/detail-produk': (context) => const DetailProdukPage(),
        '/pilih-pembayaran': (context) => const PilihPembayaranPage(),
        '/validasi-transaksi': (context) => const ValidasiTransaksiPage(),
        '/notifikasi': (context) => const NotifikasiPage(),
        '/pusat-bantuan': (context) => const PusatBantuanPage(),
        '/kategori-kuliner': (context) => const KategoriKulinerPage(),
      },
    );
  }
}
