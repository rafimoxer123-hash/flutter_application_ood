import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_ood/core/services/payment_window.dart';

/// Uji asap ringan: kerangka aplikasi bisa dibangun, dan PaymentWindow versi
/// non-web (yang dipakai saat pengujian) berperilaku sebagai pegangan "malas".
void main() {
  testWidgets('kerangka aplikasi bisa dibangun', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Pasar Oro-Oro Dowo'))),
    );
    expect(find.text('Pasar Oro-Oro Dowo'), findsOneWidget);
  });

  test('PaymentWindow non-web: siap sampai ditutup, lalu menolak navigasi',
      () async {
    final window = PaymentWindow.open();
    expect(window.opened, isTrue);
    // Tautan bukan http(s) ditolak tanpa membuka apa pun
    expect(await window.navigate('javascript:alert(1)'), isFalse);
    window.close();
    expect(window.opened, isFalse);
    expect(
      await window.navigate('https://app.sandbox.midtrans.com/snap/v4/x'),
      isFalse,
    );
  });
}
