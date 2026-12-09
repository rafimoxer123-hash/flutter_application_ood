import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/services/local_app_storage.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/cart_manager.dart';

/// Membungkus [child] dalam aplikasi kecil; [reduceMotion] meniru pengaturan
/// "kurangi animasi" di perangkat.
Widget _app(Widget child, {bool reduceMotion = false}) {
  return MaterialApp(
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

/// Kotak berwarna yang bisa disentuh (kotak kosong tidak menerima sentuhan).
class _Kotak extends StatelessWidget {
  const _Kotak();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Colors.green,
    child: SizedBox(width: 80, height: 40),
  );
}

double _scaleOf(WidgetTester tester, Type owner) {
  final transition = tester.widget<ScaleTransition>(
    find
        .descendant(of: find.byType(owner), matching: find.byType(ScaleTransition))
        .first,
  );
  return transition.scale.value;
}

void main() {
  group('PressableScale', () {
    testWidgets('mengecil saat ditahan dan kembali saat dilepas', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const PressableScale(child: _Kotak()),
        ),
      );
      expect(_scaleOf(tester, PressableScale), 1.0);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PressableScale)),
      );
      // Belum mengecil sebelum batas waktu tekan (sama seperti riak InkWell)
      await tester.pump(const Duration(milliseconds: 50));
      expect(_scaleOf(tester, PressableScale), 1.0);

      await tester.pump(kPressTimeout);
      await tester.pump(const Duration(milliseconds: 150));
      expect(_scaleOf(tester, PressableScale), closeTo(0.94, 0.001));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(_scaleOf(tester, PressableScale), 1.0);
    });

    testWidgets('ketukan cepat tetap terlihat mengecil lalu kembali', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          TapSurface(
            onTap: () => taps++,
            color: Colors.green,
            child: const SizedBox(width: 40, height: 40),
          ),
        ),
      );

      await tester.tap(find.byType(TapSurface));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(_scaleOf(tester, TapSurface), lessThan(1.0));

      await tester.pumpAndSettle();
      expect(_scaleOf(tester, TapSurface), 1.0);
      expect(taps, 1);
    });

    testWidgets('gerakan menggulir tidak membuat tombol mengecil', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const PressableScale(child: _Kotak()),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PressableScale)),
      );
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_scaleOf(tester, PressableScale), 1.0);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('diam bila animasi dikurangi atau tombol nonaktif', (
      tester,
    ) async {
      for (final widget in [
        _app(
          const PressableScale(child: _Kotak()),
          reduceMotion: true,
        ),
        _app(
          const PressableScale(enabled: false, child: _Kotak()),
        ),
      ]) {
        await tester.pumpWidget(widget);
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(PressableScale)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(_scaleOf(tester, PressableScale), 1.0);
        await gesture.up();
        await tester.pumpAndSettle();
      }
    });
  });

  group('PressableScale bersarang', () {
    testWidgets('menekan tombol di dalam kartu tidak membuat kartu mengecil', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const PressableScale(
            key: ValueKey('kartu'),
            pressedScale: 0.98,
            child: ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(20),
                child: PressableScale(
                  key: ValueKey('tombol'),
                  pressedScale: 0.9,
                  child: _Kotak(),
                ),
              ),
            ),
          ),
        ),
      );

      double scaleOf(String key) => tester
          .widget<ScaleTransition>(
            find
                .descendant(
                  of: find.byKey(ValueKey(key)),
                  matching: find.byType(ScaleTransition),
                )
                .first,
          )
          .scale
          .value;

      // Tekan tombol di dalam: hanya tombol yang mengecil
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('tombol'))),
      );
      await tester.pump(kPressTimeout);
      await tester.pump(const Duration(milliseconds: 150));
      expect(scaleOf('tombol'), closeTo(0.9, 0.001));
      expect(scaleOf('kartu'), 1.0);
      await gesture.up();
      await tester.pumpAndSettle();

      // Tekan bagian kartu di luar tombol: kartu mengecil
      final cardGesture = await tester.startGesture(
        tester.getTopLeft(find.byKey(const ValueKey('kartu'))) +
            const Offset(5, 5),
      );
      await tester.pump(kPressTimeout);
      await tester.pump(const Duration(milliseconds: 150));
      expect(scaleOf('kartu'), closeTo(0.98, 0.001));
      await cardGesture.up();
      await tester.pumpAndSettle();
      expect(scaleOf('kartu'), 1.0);
    });
  });

  group('RollingNumber', () {
    testWidgets('menampilkan teks lama dan baru saat bergulir', (tester) async {
      String rupiah(num value) => 'Rp${value.toInt()}';

      await tester.pumpWidget(_app(RollingNumber(value: 1, format: rupiah)));
      expect(find.text('Rp1'), findsOneWidget);

      await tester.pumpWidget(_app(RollingNumber(value: 2, format: rupiah)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Rp1'), findsOneWidget);
      expect(find.text('Rp2'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('Rp1'), findsNothing);
      expect(find.text('Rp2'), findsOneWidget);
    });

    testWidgets('langsung berganti bila animasi dikurangi', (tester) async {
      await tester.pumpWidget(
        _app(const RollingNumber(value: 3), reduceMotion: true),
      );
      await tester.pumpWidget(
        _app(const RollingNumber(value: 4), reduceMotion: true),
      );
      await tester.pump();
      expect(find.text('3'), findsNothing);
      expect(find.text('4'), findsOneWidget);
    });
  });

  group('Animasi sekali putar', () {
    double opacityOf(WidgetTester tester) => tester
        .widget<Opacity>(
          find.descendant(
            of: find.byType(FadeSlideIn),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;

    testWidgets('FadeSlideIn muncul setelah jedanya', (tester) async {
      await tester.pumpWidget(
        _app(
          const FadeSlideIn(
            delay: Duration(milliseconds: 200),
            child: Text('baris'),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(opacityOf(tester), 0.0);

      await tester.pumpAndSettle();
      expect(opacityOf(tester), 1.0);
    });

    testWidgets('FadeSlideIn langsung tampil bila animasi dikurangi', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const FadeSlideIn(
            delay: Duration(milliseconds: 500),
            child: Text('baris'),
          ),
          reduceMotion: true,
        ),
      );
      expect(opacityOf(tester), 1.0);
    });

    testWidgets('SuccessCheck dan HopOnce selesai tanpa sisa animasi', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SuccessCheck(size: 60),
              HopOnce(child: Icon(Icons.home)),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(_scaleOf(tester, SuccessCheck), 1.0);
      expect(tester.takeException(), isNull);
    });
  });

  group('Keranjang', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await LocalAppStorage.initialize();
      CartManager.instance.clearCart();
      CartFly.inFlight.value = 0;
    });

    bool addMenu() =>
        CartManager.instance.addItem(name: 'Menu uji', price: 15000);

    testWidgets('badge menampilkan jumlah porsi saat keranjang terisi', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CartBadgeIcon(icon: Icons.shopping_basket)),
      );
      expect(find.text('1'), findsNothing);

      expect(addMenu(), isTrue);
      await tester.pump();
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
      await tester.pumpAndSettle();

      CartManager.instance.clearCart();
      await tester.pump();
      expect(find.text('1'), findsNothing);
    });

    testWidgets('angka badge baru berubah saat foto mendarat', (tester) async {
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(
                builder: (buttonContext) => TapSurface(
                  onTap: () {
                    if (addMenu()) CartFly.run(buttonContext);
                  },
                  color: Colors.green,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ),
              const SizedBox(height: 200),
              const CartBadgeIcon(icon: Icons.shopping_basket),
            ],
          ),
        ),
      );

      await tester.tap(find.byType(TapSurface));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      // Foto masih terbang: keranjang sudah berisi, badge belum berubah
      expect(CartManager.instance.totalItems, 1);
      expect(CartFly.inFlight.value, 1);
      expect(find.text('1'), findsNothing);

      await tester.pumpAndSettle();
      expect(CartFly.inFlight.value, 0);
      expect(find.text('1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tanpa tempat mendarat, tidak ada yang terbang', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (buttonContext) => TapSurface(
              onTap: () {
                if (addMenu()) CartFly.run(buttonContext);
              },
              color: Colors.green,
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(TapSurface));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(CartFly.inFlight.value, 0);
      expect(CartManager.instance.totalItems, 1);
    });

    testWidgets('tombol tujuan (CartFlyTarget) menerima foto', (tester) async {
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(
                builder: (buttonContext) => TapSurface(
                  onTap: () {
                    if (addMenu()) CartFly.run(buttonContext);
                  },
                  color: Colors.green,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ),
              const SizedBox(height: 200),
              const CartFlyTarget(child: Text('Keranjang')),
            ],
          ),
        ),
      );

      await tester.tap(find.byType(TapSurface));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(CartFly.inFlight.value, 1);

      await tester.pumpAndSettle();
      expect(CartFly.inFlight.value, 0);
      expect(tester.takeException(), isNull);
    });
  });
}
