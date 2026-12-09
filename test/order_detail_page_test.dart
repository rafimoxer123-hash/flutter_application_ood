import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:flutter_application_ood/features/cart/views/order_detail_page.dart';

/// Tampilan Detail Pesanan untuk pesanan backend (tanpa login, jadi tanpa
/// permintaan ke server): penanda langkah pertama timeline, teks pembatalan
/// yang mengikuti alasan pengembalian dana, dan pemberitahuan "hampir habis".
Map<String, dynamic> _orderJson({
  String status = 'Baru',
  String metode = 'BCA VA',
  bool lunas = false,
  String? payStatus = 'menunggu',
  bool? bisaDibayar,
  int? sisaDetik,
  bool perluRefund = false,
  String? alasanRefund,
  String? kodeBayar,
}) => {
  'kode': 'ORD-2001',
  'toko': {'id': 1, 'nama': 'Rawon Bu Sri'},
  'status': status,
  'metode': metode,
  'lunas': lunas,
  'total': 20000,
  'ongkir': 5000,
  'totalBayar': 25000,
  'alamat': 'Jl. Kawi No. 5, Malang',
  'dibuatPada': '2026-12-01T03:15:00.000Z',
  'items': [
    {'nama': 'Rawon daging', 'qty': 1, 'harga': 20000},
  ],
  'pembayaran': payStatus == null
      ? null
      : {
          'metode': metode,
          'jumlah': 25000,
          'status': payStatus,
          'penyedia': 'midtrans',
          'kodeBayar': kodeBayar,
          'kedaluwarsaPada': sisaDetik == null
              ? null
              : DateTime.now()
                    .toUtc()
                    .add(Duration(seconds: sisaDetik))
                    .toIso8601String(),
          'sisaDetik': sisaDetik,
          'bisaDibayar': bisaDibayar,
          'perluRefund': perluRefund,
          'alasanRefund': alasanRefund,
        },
  'bisaDibatalkan': false,
  'pengiriman': null,
};

Future<void> _showOrder(WidgetTester tester, Map<String, dynamic> json) async {
  // Layar tinggi: ListView hanya membangun bagian yang terlihat, padahal
  // kartu Pembayaran ada di bawah
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final order = ServerOrder.fromJson(json)!;
  await tester.pumpWidget(
    MaterialApp(
      home: OrderDetailPage(order: OrderItemModel.fromServer(order)),
    ),
  );
  // Animasi timeline selesai
  await tester.pump(const Duration(seconds: 2));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('timeline: langkah pertama pesanan online yang belum dibayar', () {
    testWidgets('menunggu pembayaran: jam pasir, tanpa centang hijau', (
      tester,
    ) async {
      await _showOrder(tester, _orderJson());
      expect(find.byIcon(Icons.hourglass_top_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);
      // Label status, langkah pertama timeline, dan lencana pembayaran
      expect(find.text('Menunggu pembayaran'), findsNWidgets(3));
      expect(find.text('Menunggu toko'), findsNothing);
    });

    testWidgets('pembayaran gagal: ikon galat, tanpa centang hijau', (
      tester,
    ) async {
      await _showOrder(tester, _orderJson(payStatus: 'gagal'));
      expect(find.byIcon(Icons.check_circle), findsNothing);
      expect(find.byIcon(Icons.hourglass_top_rounded), findsNothing);
      expect(find.byIcon(Icons.error_outline_rounded), findsWidgets);
      expect(find.text('Pembayaran gagal'), findsNWidgets(3));
    });

    testWidgets('COD dan pesanan lunas: centang hijau "Menunggu toko"', (
      tester,
    ) async {
      for (final json in [
        _orderJson(metode: 'COD', payStatus: null),
        _orderJson(lunas: true, payStatus: 'berhasil'),
      ]) {
        await _showOrder(tester, json);
        expect(find.byIcon(Icons.check_circle), findsOneWidget);
        expect(find.byIcon(Icons.hourglass_top_rounded), findsNothing);
        expect(find.text('Menunggu toko'), findsOneWidget);
      }
    });
  });

  group('teks pembatalan mengikuti alasan pengembalian dana', () {
    testWidgets('uang masuk setelah pesanan dibatalkan', (tester) async {
      await _showOrder(
        tester,
        _orderJson(
          status: 'Dibatalkan',
          lunas: true,
          payStatus: 'berhasil',
          perluRefund: true,
          alasanRefund: 'setelah_batal',
        ),
      );
      expect(
        find.textContaining('sudah dibatalkan saat pembayaranmu masuk'),
        findsOneWidget,
      );
      expect(
        find.textContaining('pembayaranmu masuk setelah pesanan dibatalkan'),
        findsOneWidget,
      );
      // Tidak lagi bertentangan dengan kartu Pembayaran
      expect(
        find.textContaining('dibatalkan setelah pembayaranmu diterima'),
        findsNothing,
      );
    });

    testWidgets('server lama tanpa alasanRefund: aturan cadangan', (
      tester,
    ) async {
      await _showOrder(
        tester,
        _orderJson(
          status: 'Dibatalkan',
          lunas: true,
          payStatus: 'berhasil',
          perluRefund: true,
        ),
      );
      expect(
        find.textContaining('sudah dibatalkan saat pembayaranmu masuk'),
        findsOneWidget,
      );
    });

    testWidgets('sudah lunas lalu dibatalkan, tanpa pengembalian tercatat', (
      tester,
    ) async {
      await _showOrder(
        tester,
        _orderJson(status: 'Dibatalkan', lunas: true, payStatus: 'berhasil'),
      );
      expect(
        find.textContaining('dibatalkan setelah pembayaranmu diterima'),
        findsOneWidget,
      );
    });
  });

  testWidgets('sisa < 2 menit tanpa halaman pembayaran: "hampir habis"', (
    tester,
  ) async {
    // Server sekarang menolak (bisaDibayar false); server lama masih
    // mengizinkan, padahal sesi baru pasti ditolak 409
    for (final bisaDibayar in [false, true]) {
      await _showOrder(
        tester,
        _orderJson(payStatus: 'gagal', bisaDibayar: bisaDibayar, sisaDetik: 90),
      );
      expect(find.textContaining('hampir habis'), findsOneWidget);
      expect(find.text('Bayar ulang'), findsNothing);
      expect(find.textContaining('Tekan "Bayar ulang"'), findsNothing);
      // Hitung mundur masih berjalan, tetapi tanpa ajakan membayar
      expect(find.textContaining('Dibatalkan otomatis dalam'), findsOneWidget);
      expect(find.textContaining('Bayar dalam'), findsNothing);
      expect(find.textContaining('sebelum'), findsNothing);
    }
  });

  testWidgets('halaman pembayaran yang tidak lagi diizinkan server', (
    tester,
  ) async {
    // kodeBayar masih terkirim, tetapi server menolak membukanya lagi dan
    // sisa waktunya kurang dari 2 menit: tetap dijelaskan "hampir habis"
    await _showOrder(
      tester,
      _orderJson(
        bisaDibayar: false,
        sisaDetik: 50,
        kodeBayar: 'https://app.sandbox.midtrans.com/snap/v4/redirection/x',
      ),
    );
    expect(find.textContaining('hampir habis'), findsOneWidget);
    expect(find.textContaining('Dibatalkan otomatis dalam'), findsOneWidget);
  });

  testWidgets('hitung mundur nol dengan halaman pembayaran yang tersimpan', (
    tester,
  ) async {
    // Jawaban terakhir disusun sesaat sebelum batas server (sisaDetik 0,
    // bisaDibayar masih true): halaman Snap sudah berakhir, jadi yang tampil
    // "batas waktu habis, dibatalkan otomatis"
    await _showOrder(
      tester,
      _orderJson(
        bisaDibayar: true,
        sisaDetik: 0,
        kodeBayar: 'https://app.sandbox.midtrans.com/snap/v4/redirection/x',
      ),
    );
    expect(
      find.textContaining('dibatalkan otomatis dalam beberapa saat'),
      findsOneWidget,
    );
    expect(find.text('Bayar sekarang'), findsNothing);
  });

  group('pesanan yang dibatalkan sebelum dibayar', () {
    testWidgets('online: "Tidak dibayar", bukan "Pembayaran gagal"', (
      tester,
    ) async {
      await _showOrder(
        tester,
        _orderJson(status: 'Dibatalkan', payStatus: 'gagal', sisaDetik: 600),
      );
      expect(find.text('Pesanan dibatalkan'), findsOneWidget);
      expect(find.text('Tidak dibayar'), findsOneWidget);
      expect(find.text('Pembayaran gagal'), findsNothing);
    });

    testWidgets('COD: "Tidak ditagih", bukan "Bayar tunai saat pesanan tiba"', (
      tester,
    ) async {
      await _showOrder(
        tester,
        _orderJson(status: 'Dibatalkan', metode: 'COD', payStatus: 'gagal'),
      );
      expect(find.text('Tidak ditagih'), findsOneWidget);
      expect(find.text('Bayar tunai saat pesanan tiba'), findsNothing);
    });
  });
}
