import 'package:flutter/widgets.dart';

/// ============================================================================
/// AppMotion: spesifikasi gerak bersama untuk seluruh aplikasi.
///
/// Semua animasi memakai durasi dan kurva dari sini supaya terasa seragam.
/// Bila pengguna menyalakan "kurangi animasi" di perangkat atau browser
/// ([reduced] bernilai true), animasi dekoratif dilewati.
/// ============================================================================
abstract final class AppMotion {
  /// Tombol mengecil saat ditekan
  static const Duration press = Duration(milliseconds: 100);

  /// Tombol kembali ke ukuran semula saat dilepas
  static const Duration release = Duration(milliseconds: 160);

  /// Umpan balik kecil: badge meletup, ikon tab meloncat
  static const Duration fast = Duration(milliseconds: 200);

  /// Perubahan isi: angka bergulir, baris yang muncul
  static const Duration medium = Duration(milliseconds: 280);

  /// Perpindahan besar
  static const Duration slow = Duration(milliseconds: 450);

  /// Foto menu terbang ke keranjang
  static const Duration fly = Duration(milliseconds: 550);

  /// Jeda antarbaris pada kemunculan berurutan
  static const Duration staggerStep = Duration(milliseconds: 80);

  /// Kurva untuk elemen yang muncul
  static const Curve enter = Curves.easeOutCubic;

  /// Kurva untuk elemen yang hilang
  static const Curve exit = Curves.easeInCubic;

  /// Kurva untuk elemen yang berpindah tempat
  static const Curve move = Curves.easeInOutCubic;

  /// Kurva "membal" ringan (badge, ikon, centang)
  static const Curve pop = Curves.easeOutBack;

  /// true bila pengguna meminta animasi dikurangi (pengaturan aksesibilitas).
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}
