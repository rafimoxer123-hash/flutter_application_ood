import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flutter_application_ood/features/cart/views/payment_widgets.dart';

Widget _app(Widget child) =>
    MaterialApp(home: Scaffold(body: Center(child: child)));

/// Hitung mundur batas bayar: onExpired dipanggil tepat sekali per keadaan
/// habis, termasuk bila sudah habis saat widget dibuat (halaman lalu meminta
/// server mengecek SEKALI, tidak berulang).
void main() {
  // Font tidak diunduh selama pengujian; teks tetap tampil dengan font cadangan
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('sudah habis saat dibuat: onExpired dipanggil sekali', (
    tester,
  ) async {
    var calls = 0;
    final past = DateTime.now().subtract(const Duration(minutes: 1));
    await tester.pumpWidget(
      _app(PaymentCountdown(deadline: past, onExpired: () => calls++)),
    );
    expect(calls, 1);
    expect(find.textContaining('Batas waktu pembayaran habis'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(calls, 1);

    // Respons berikutnya membawa batas baru yang juga sudah lewat (mis.
    // sisaDetik 0): tidak memicu pengecekan lagi
    await tester.pumpWidget(
      _app(
        PaymentCountdown(
          deadline: past.add(const Duration(seconds: 30)),
          onExpired: () => calls++,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(calls, 1);
  });

  testWidgets('batas yang bergeser < 2 detik diabaikan (angka tidak melompat)', (
    tester,
  ) async {
    var calls = 0;
    final first = DateTime.now().subtract(const Duration(milliseconds: 300));
    await tester.pumpWidget(
      _app(PaymentCountdown(deadline: first, onExpired: () => calls++)),
    );
    expect(calls, 1);

    // Respons berikutnya: batasnya bergeser +1,3 detik karena pembulatan
    // sisaDetik. Tetap dianggap batas yang sama (sudah habis).
    await tester.pumpWidget(
      _app(
        PaymentCountdown(
          deadline: first.add(const Duration(milliseconds: 1300)),
          onExpired: () => calls++,
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Batas waktu pembayaran habis'), findsOneWidget);
    expect(calls, 1);
  });

  testWidgets('batas di masa depan: belum dipanggil; sekali saat habis', (
    tester,
  ) async {
    var calls = 0;
    final future = DateTime.now().add(const Duration(hours: 1));
    await tester.pumpWidget(
      _app(
        PaymentCountdown(
          deadline: future,
          shownDeadline: DateTime.utc(2026, 12, 1, 4, 15),
          onExpired: () => calls++,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(calls, 0);
    expect(find.textContaining('Bayar dalam'), findsOneWidget);
    expect(find.textContaining('sebelum'), findsOneWidget);

    // Batasnya diperbarui dan ternyata sudah lewat: dipanggil sekali
    await tester.pumpWidget(
      _app(
        PaymentCountdown(
          deadline: DateTime.now().subtract(const Duration(seconds: 1)),
          onExpired: () => calls++,
        ),
      ),
    );
    expect(calls, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(calls, 1);
  });

  // Sisa waktu kurang dari 2 menit tanpa halaman pembayaran: halaman
  // menyebut pesanan tidak bisa dibayar lagi, jadi hitung mundurnya tidak
  // boleh mengajak membayar
  testWidgets('tidak bisa dibayar lagi: "Dibatalkan otomatis dalam"', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        PaymentCountdown(
          deadline: DateTime.now().add(const Duration(seconds: 90)),
          shownDeadline: DateTime.utc(2026, 12, 1, 4, 15),
          payable: false,
        ),
      ),
    );
    expect(find.textContaining('Dibatalkan otomatis dalam'), findsOneWidget);
    expect(find.textContaining('Bayar dalam'), findsNothing);
    expect(find.textContaining('sebelum'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('Dibatalkan otomatis dalam'), findsOneWidget);
  });

  // Tombol bayar bergantung pada waktu (sisa < 2 menit): RebuildAt membangun
  // ulang tampilannya tepat saat batas itu tiba, tanpa menunggu data baru
  testWidgets('RebuildAt membangun ulang sekali saat waktunya tiba', (
    tester,
  ) async {
    var builds = 0;
    Widget rebuildAt(DateTime? at) => _app(
      RebuildAt(
        times: [?at],
        builder: (context) {
          builds++;
          return const Text('isi');
        },
      ),
    );

    final at = DateTime.now().add(const Duration(seconds: 5));
    await tester.pumpWidget(rebuildAt(at));
    expect(builds, 1);
    await tester.pump(const Duration(seconds: 4));
    expect(builds, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(builds, 2);
    // Tidak berulang
    await tester.pump(const Duration(seconds: 30));
    expect(builds, 2);

    // Waktu yang sudah lewat atau null: tidak menjadwalkan apa pun
    builds = 0;
    await tester.pumpWidget(
      rebuildAt(DateTime.now().subtract(const Duration(minutes: 1))),
    );
    await tester.pumpWidget(rebuildAt(null));
    expect(builds, 2);
    await tester.pump(const Duration(minutes: 5));
    expect(builds, 2);

    // Waktu baru dijadwalkan ulang
    await tester.pumpWidget(
      rebuildAt(DateTime.now().add(const Duration(seconds: 3))),
    );
    expect(builds, 3);
    await tester.pump(const Duration(seconds: 4));
    expect(builds, 4);
  });

  // Batas 2 menit lalu hitung mundur nol: dua waktu, masing-masing sekali
  testWidgets('RebuildAt dengan beberapa waktu: sekali untuk tiap waktu', (
    tester,
  ) async {
    var builds = 0;
    final now = DateTime.now();
    await tester.pumpWidget(
      _app(
        RebuildAt(
          times: [
            now.add(const Duration(seconds: 5)),
            now.add(const Duration(seconds: 2)),
          ],
          builder: (context) {
            builds++;
            return const Text('isi');
          },
        ),
      ),
    );
    expect(builds, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(builds, 2);
    // Jam pengujian (DateTime.now) tidak ikut maju bersama timer palsu, jadi
    // waktu kedua baru terjadwal sekitar 5 detik setelah yang pertama
    await tester.pump(const Duration(seconds: 6));
    expect(builds, 3);
    await tester.pump(const Duration(minutes: 1));
    expect(builds, 3);
  });

  // Timer bisa terlambat selama perangkat tidur atau tab tersembunyi: saat
  // aplikasi aktif lagi tampilannya dihitung ulang dengan jam sekarang
  testWidgets('RebuildAt membangun ulang saat aplikasi aktif lagi', (
    tester,
  ) async {
    var builds = 0;
    await tester.pumpWidget(
      _app(
        RebuildAt(
          times: [DateTime.now().add(const Duration(minutes: 10))],
          builder: (context) {
            builds++;
            return const Text('isi');
          },
        ),
      ),
    );
    expect(builds, 1);
    await _setLifecycle(AppLifecycleState.paused);
    await tester.pump();
    expect(builds, 1);
    await _setLifecycle(AppLifecycleState.resumed);
    await tester.pump();
    expect(builds, 2);
  });
}

// Pesan siklus hidup dari platform (seperti saat aplikasi ke latar belakang
// lalu dibuka lagi); binding membuat transisi di antaranya
Future<void> _setLifecycle(AppLifecycleState state) async {
  final message = const StringCodec().encodeMessage(state.toString());
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage('flutter/lifecycle', message, (_) {});
}
