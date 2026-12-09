import 'package:flutter/widgets.dart';

/// Pengamat rute aplikasi, didaftarkan di `MaterialApp.navigatorObservers`
/// (main.dart).
///
/// Halaman yang memantau status pesanan (Validasi Transaksi, Detail Pesanan)
/// berlangganan lewat [RouteAware]: selama tertutup halaman lain, pengecekan
/// otomatisnya dilewati, lalu dikirim sekali saat halaman itu tampil lagi
/// ([RouteAware.didPopNext]). Hanya [PageRoute] yang diamati, jadi dialog dan
/// bottom sheet tidak memicu pengecekan tambahan.
final RouteObserver<PageRoute<dynamic>> appRouteObserver =
    RouteObserver<PageRoute<dynamic>>();
