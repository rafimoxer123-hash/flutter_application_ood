import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flutter_application_ood/core/navigation/app_route_observer.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/order_manager.dart';
import 'package:flutter_application_ood/features/cart/views/order_detail_page.dart';
import 'package:flutter_application_ood/features/cart/views/validasi_transaksi_page.dart';

/// Halaman Validasi Transaksi dan Detail Pesanan dengan OrderManager dan
/// OrderApiService yang asli; hanya server yang dipalsukan (HttpOverrides).
/// Menguji pengecekan saat hitung mundur nol, jeda setelah 429, dan teks di
/// sekitar batas 2 menit (server menolak sesi bayar baru: bisaDibayar false).
///
/// Catatan: timer pengujian memakai waktu palsu (tester.pump), sedangkan
/// DateTime.now() tetap jam sungguhan. Batas yang harus benar-benar lewat
/// ditunggu dengan tester.runAsync.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // Tiap pengujian mulai dari server palsu yang bersih, juga bila pengujian
  // sebelumnya gagal di tengah jalan
  setUp(() {
    _server.releaseGate();
    _server.log.clear();
  });

  testWidgets(
    'Validasi: hitung mundur nol -> dicek 2 detik kemudian, diulang sampai '
    'pesanan dibatalkan',
    (tester) async {
      var cancelled = false;
      // Jawaban pertama tiba sesaat sebelum batas server: masih gagal
      Map<String, dynamic> current() => cancelled
          ? _cancelledOrder()
          : _order(payStatus: 'gagal', sisaDetik: 0, bisaDibayar: false);
      _server.handler = _answering(current);
      await _start(
        tester,
        current(),
        const ValidasiTransaksiPage(serverOrderCode: _kode),
      );

      // Sudah nol: tanpa tombol bayar, dengan penjelasan pembatalan otomatis
      expect(find.text('Bayar ulang'), findsNothing);
      expect(
        find.textContaining('dibatalkan otomatis dalam beberapa saat'),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 1900));
      expect(_server.count('/$_kode'), 0);
      await tester.pump(const Duration(milliseconds: 200));
      expect(_server.count('/$_kode'), 1);

      // Belum dibatalkan: dicek lagi dengan jeda pemantauan biasa (5 detik),
      // termasuk pembayaran gagal yang biasanya tidak dipantau
      await _pumpSeconds(tester, 4);
      expect(_server.count('/$_kode'), 1);
      cancelled = true;
      await _pumpSeconds(tester, 2);
      expect(_server.count('/$_kode'), 2);
      expect(find.text('Pesanan dibatalkan'), findsOneWidget);

      // Setelah dibatalkan tidak ada pengecekan lagi
      await _pumpSeconds(tester, 120);
      expect(_server.count('/$_kode'), 2);
      expect(_server.count('/sync'), 0);
      await _stop(tester);
    },
  );

  testWidgets(
    'Validasi: server menolak saat sisa < 2 menit -> "hampir habis", bukan '
    'galat lama atau ajakan membayar',
    (tester) async {
      const checkoutError =
          'Halaman pembayaran belum bisa dibuka. Pesananmu tetap tersimpan; '
          'tekan "Bayar sekarang" untuk mencoba lagi.';
      // Pembayaran gagal, dan pesanan yang halaman pembayarannya belum pernah
      // terbuka (galat saat checkout)
      for (final payStatus in ['gagal', 'menunggu']) {
        Map<String, dynamic> current() =>
            _order(payStatus: payStatus, sisaDetik: 90, bisaDibayar: false);
        _server.handler = _answering(current);
        await _start(
          tester,
          current(),
          const ValidasiTransaksiPage(
            serverOrderCode: _kode,
            paymentError: checkoutError,
          ),
        );
        await tester.pump(const Duration(seconds: 2));
        final reason = 'status $payStatus';
        expect(
          find.textContaining('hampir habis'),
          findsOneWidget,
          reason: reason,
        );
        expect(find.text(checkoutError), findsNothing, reason: reason);
        expect(find.text('Bayar sekarang'), findsNothing, reason: reason);
        expect(find.text('Bayar ulang'), findsNothing, reason: reason);
        expect(
          find.textContaining('Tekan "Bayar sekarang"'),
          findsNothing,
          reason: reason,
        );
        expect(
          find.textContaining('Dibatalkan otomatis dalam'),
          findsOneWidget,
          reason: reason,
        );
        expect(
          find.textContaining('Bayar dalam'),
          findsNothing,
          reason: reason,
        );
        await _stop(tester);
      }
    },
  );

  testWidgets(
    'Validasi: galat "Bayar ulang" tidak tampil lagi setelah server menolak '
    '(sisa < 2 menit)',
    (tester) async {
      // Sisa waktu menurut jawaban server berikutnya
      var sisaDetik = 300;
      Map<String, dynamic> current() => _order(
        payStatus: 'gagal',
        sisaDetik: sisaDetik,
        bisaDibayar: sisaDetik >= kMinNewPaymentSession.inSeconds,
      );
      _server.handler = (method, path) {
        if (path.endsWith('/payment/midtrans')) {
          return (
            502,
            {
              'status': 'error',
              'message':
                  'Layanan pembayaran sedang bermasalah. Coba lagi sebentar.',
            },
          );
        }
        return _answering(current)(method, path);
      };
      await _start(
        tester,
        current(),
        const ValidasiTransaksiPage(serverOrderCode: _kode),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.text('Bayar ulang'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // OrderApiService mengganti pesan 502 dengan pesan aplikasi
      expect(find.textContaining('sedang sibuk'), findsOneWidget);
      expect(find.text('Bayar ulang'), findsOneWidget);
      // Status dimuat ulang setelah galat server (pembayaran gagal tidak
      // dipantau, padahal sesinya bisa saja sudah dibuat)
      expect(_server.count('/$_kode'), 1);

      // Ketukan berikutnya juga 502, dan status terbarunya: sisa 100 detik,
      // server menolak sesi baru. Galat yang mengajak mencoba lagi diganti
      // penjelasan "hampir habis".
      sisaDetik = 100;
      await tester.tap(find.text('Bayar ulang'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_server.count('/$_kode'), 2);
      expect(find.text('Bayar ulang'), findsNothing);
      expect(find.textContaining('sedang sibuk'), findsNothing);
      expect(find.textContaining('Coba lagi'), findsNothing);
      expect(find.textContaining('hampir habis'), findsOneWidget);
      expect(find.textContaining('Dibatalkan otomatis dalam'), findsOneWidget);
      await _stop(tester);
    },
  );

  testWidgets(
    'Detail Pesanan: pembaruan yang berjalan saat nol disusul pengecekan '
    '2 detik setelah selesai',
    (tester) async {
      var cancelled = false;
      // Jawaban terakhir disusun sesaat sebelum batas server: halaman Snap
      // masih tersimpan dan bisaDibayar masih true
      Map<String, dynamic> current() => cancelled
          ? _cancelledOrder()
          : _order(sisaDetik: 0, bisaDibayar: true, kodeBayar: _snapUrl);
      _server.handler = _answering(current);
      // Pembaruan saat halaman dibuka tertahan (dikirim sebelum batas server)
      _server.gatedSuffix = '/sync';
      _server.gate = Completer<void>();
      final initial = current();
      await _start(tester, initial, _detailPage(initial));

      // Hitung mundur sudah nol: halaman Snap sudah berakhir, jadi tanpa
      // "Bayar sekarang"
      expect(find.text('Bayar sekarang'), findsNothing);
      expect(
        find.textContaining('dibatalkan otomatis dalam beberapa saat'),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(_server.count('/sync'), 1);
      _server.releaseGate();
      await tester.pump();

      // Pengecekan susulan 2 detik kemudian, bukan pada pembaruan 10 detik
      cancelled = true;
      await tester.pump(const Duration(milliseconds: 1900));
      expect(_server.count('/sync'), 1);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_server.count('/sync'), 2);
      expect(find.text('Pesanan dibatalkan'), findsOneWidget);
      await _stop(tester);
    },
  );

  testWidgets(
    'Detail Pesanan: hasil cek gagal dengan sisa < 2 menit tanpa ajakan '
    'bayar ulang',
    (tester) async {
      var failed = false;
      Map<String, dynamic> current() => failed
          ? _order(payStatus: 'gagal', sisaDetik: 60, bisaDibayar: false)
          : _order(sisaDetik: 3000, bisaDibayar: true, kodeBayar: _snapUrl);
      _server.handler = _answering(current);
      final initial = current();
      await _start(tester, initial, _detailPage(initial));
      await tester.pump(const Duration(seconds: 2));

      // Mis. VA kedaluwarsa sekitar 1 menit sebelum batas pesanan
      failed = true;
      await tester.tap(find.text('Cek status pembayaran'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('hampir habis'), findsOneWidget);
      expect(find.text('Pembayaran gagal atau dibatalkan.'), findsOneWidget);
      expect(find.textContaining('Kamu bisa bayar ulang'), findsNothing);
      expect(find.text('Bayar ulang'), findsNothing);
      expect(find.textContaining('Dibatalkan otomatis dalam'), findsOneWidget);
      await _stop(tester);
    },
  );

  testWidgets(
    'Detail Pesanan: ajakan bayar ulang hilang saat batas 2 menit lewat',
    (tester) async {
      // Batas server ditentukan tepat sebelum dicek (lihat di bawah); sisa
      // waktunya dihitung dari jam sungguhan saat menjawab
      DateTime? deadline;
      Map<String, dynamic> current() {
        final end = deadline;
        if (end == null) {
          return _order(
            sisaDetik: 3000,
            bisaDibayar: true,
            kodeBayar: _snapUrl,
          );
        }
        final left = end.difference(DateTime.now());
        return _order(
          payStatus: 'gagal',
          sisaDetik: left.inSeconds,
          bisaDibayar: left >= kMinNewPaymentSession,
        );
      }

      _server.handler = _answering(current);
      final initial = current();
      await _start(tester, initial, _detailPage(initial));
      await tester.pump(const Duration(seconds: 2));

      // Pembayaran gagal dengan sisa sekitar 2 menit 6 detik: masih sempat
      // membuat sesi baru
      deadline = DateTime.now().add(const Duration(milliseconds: 126500));
      await tester.tap(find.text('Cek status pembayaran'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Bayar ulang'), findsOneWidget);
      expect(
        find.text('Pembayaran gagal atau dibatalkan. Kamu bisa bayar ulang.'),
        findsOneWidget,
      );

      // Batas 2 menit lewat menurut jam sungguhan, tanpa data baru
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 7500)),
      );
      await tester.pump(const Duration(seconds: 7));
      expect(find.text('Bayar ulang'), findsNothing);
      expect(find.textContaining('hampir habis'), findsOneWidget);
      expect(find.textContaining('Kamu bisa bayar ulang'), findsNothing);
      await _stop(tester);
    },
  );

  testWidgets('Detail Pesanan yang dibuka selama jeda 429 menunggu jedanya', (
    tester,
  ) async {
    var limited = true;
    Map<String, dynamic> current() =>
        _order(sisaDetik: 3000, bisaDibayar: true, kodeBayar: _snapUrl);
    _server.handler = (method, path) {
      if (limited && (path.endsWith('/sync') || path.endsWith('/$_kode'))) {
        return (
          429,
          {
            'status': 'error',
            'code': 'RATE_LIMITED',
            'message':
                'Terlalu sering memeriksa status pesanan. Tunggu sebentar, '
                'lalu coba lagi.',
          },
        );
      }
      return _answering(current)(method, path);
    };
    final navigator = await _start(
      tester,
      current(),
      const ValidasiTransaksiPage(serverOrderCode: _kode),
    );
    // Pemantauan Validasi (5 detik) dijawab 429: jeda 60 detik untuk semua
    // halaman
    await _pumpSeconds(tester, 5);
    expect(_server.count('/sync'), 1);
    _server.log.clear();
    limited = false;

    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              _detailPage(OrderManager.instance.findServerOrder(_kode)!),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    // Data yang ada ditampilkan; tanpa permintaan selama jeda
    expect(_server.log, isEmpty);
    await _pumpSeconds(tester, 50);
    expect(_server.log, isEmpty);
    await _pumpSeconds(tester, 15);
    expect(_server.count('/sync'), 1);
    expect(find.textContaining('Terlalu sering'), findsNothing);
    await _stop(tester);
  });
}

// Data pesanan ---------------------------------------------------------------

const _kode = 'ORD-9001';
const _snapUrl = 'https://app.sandbox.midtrans.com/snap/v4/redirection/abc';

/// DTO pesanan seperti PesananPembeliDto (detail, dengan `pengiriman`).
Map<String, dynamic> _order({
  String status = 'Baru',
  String payStatus = 'menunggu',
  required int sisaDetik,
  required bool bisaDibayar,
  String? kodeBayar,
  bool bisaDibatalkan = true,
}) {
  final now = DateTime.now().toUtc();
  return {
    'kode': _kode,
    'toko': {'id': 1, 'nama': 'Warung Uji'},
    'status': status,
    'metode': 'BCA VA',
    'lunas': false,
    'total': 20000,
    'ongkir': 5000,
    'totalBayar': 25000,
    'alamat': 'Jl. Uji No. 1, Malang',
    'dibuatPada': now.subtract(const Duration(minutes: 55)).toIso8601String(),
    'items': [
      {'nama': 'Rawon', 'qty': 1, 'harga': 20000},
    ],
    'pembayaran': {
      'metode': 'BCA VA',
      'jumlah': 25000,
      'status': payStatus,
      'penyedia': 'midtrans',
      'kodeBayar': kodeBayar,
      'kedaluwarsaPada': now
          .add(Duration(seconds: sisaDetik))
          .toIso8601String(),
      'sisaDetik': sisaDetik,
      'dibayarPada': null,
      'jenisBayar': null,
      'bisaDibayar': bisaDibayar,
      'perluRefund': false,
      'alasanRefund': null,
    },
    'bisaDibatalkan': bisaDibatalkan,
    'pengiriman': null,
  };
}

/// Pesanan yang sudah dibatalkan server karena lewat batas bayar.
Map<String, dynamic> _cancelledOrder() => _order(
  status: 'Dibatalkan',
  payStatus: 'kedaluwarsa',
  sisaDetik: 0,
  bisaDibayar: false,
  bisaDibatalkan: false,
);

OrderDetailPage _detailPage(Object order) => OrderDetailPage(
  order: OrderItemModel.fromServer(
    order is ServerOrder
        ? order
        : ServerOrder.fromJson(order as Map<String, dynamic>)!,
  ),
);

// Server palsu ---------------------------------------------------------------

typedef _Answer = (int, Object?);
typedef _Handler = _Answer Function(String method, String path);

final _server = _FakeServer();

_Answer _ok(Object? data) => (200, {'status': 'success', 'data': data});

const _Answer _notFound = (
  404,
  {'status': 'error', 'message': 'Tidak ditemukan.'},
);

/// Daftar, detail, dan sinkron pembayaran menjawab pesanan [current].
_Handler _answering(Map<String, dynamic> Function() current) => (method, path) {
  if (path == '/api/buyer/orders') return _ok([current()]);
  if (path.endsWith('/sync') || path.endsWith('/$_kode')) {
    return _ok(current());
  }
  return _notFound;
};

Future<GlobalKey<NavigatorState>> _start(
  WidgetTester tester,
  Map<String, dynamic> initial,
  Widget home,
) async {
  HttpOverrides.global = _server;
  _server.log.clear();
  // OrderManager dibuat dulu agar ikut mendengar sesi yang dimulai
  OrderManager.instance;
  AuthSession.instance.start(
    token: 'uji-${DateTime.now().microsecondsSinceEpoch}',
    user: const {'email': 'uji@example.com', 'nama': 'Uji'},
  );
  OrderManager.instance.upsertServerOrder(ServerOrder.fromJson(initial)!);
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1.0;
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigator,
      navigatorObservers: [appRouteObserver],
      home: home,
    ),
  );
  await tester.pump();
  // Daftar pesanan yang dimuat saat sesi dimulai tidak ikut dihitung
  _server.log.remove('GET /api/buyer/orders');
  return navigator;
}

Future<void> _stop(WidgetTester tester) async {
  _server.releaseGate();
  await tester.pumpWidget(const SizedBox());
  // Juga menghapus pesanan dan jeda 429 dari OrderManager
  AuthSession.instance.clear();
  await tester.pump();
  tester.view.reset();
}

Future<void> _pumpSeconds(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

class _FakeServer extends HttpOverrides {
  _Handler handler = (method, path) => _notFound;

  /// Permintaan yang terkirim, mis. "GET /api/buyer/orders/ORD-9001".
  final List<String> log = [];

  /// Permintaan yang path-nya berakhiran [gatedSuffix] menunggu [gate].
  String? gatedSuffix;
  Completer<void>? gate;

  int count(String suffix) => log.where((r) => r.endsWith(suffix)).length;

  void releaseGate() {
    final pending = gate;
    gate = null;
    gatedSuffix = null;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeClient(this);
}

class _FakeClient implements HttpClient {
  _FakeClient(this._server);

  final _FakeServer _server;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(_server, method, url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHeaders implements HttpHeaders {
  final Map<String, List<String>> _values = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] = ['$value'];
  }

  @override
  void forEach(void Function(String name, List<String> values) action) =>
      _values.forEach(action);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this._server, this.method, this.uri);

  final _FakeServer _server;

  @override
  final String method;

  @override
  final Uri uri;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  int contentLength = -1;

  @override
  bool persistentConnection = true;

  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();

  @override
  Future<HttpClientResponse> close() async {
    _server.log.add('$method ${uri.path}');
    final suffix = _server.gatedSuffix;
    final gate = _server.gate;
    if (suffix != null && gate != null && uri.path.endsWith(suffix)) {
      await gate.future;
    }
    final (status, body) = _server.handler(method, uri.path);
    return _FakeResponse(status, utf8.encode(jsonEncode(body)));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.statusCode, this._body);

  final List<int> _body;

  @override
  final int statusCode;

  @override
  int get contentLength => _body.length;

  @override
  final HttpHeaders headers = _FakeHeaders()
    ..set('content-type', 'application/json; charset=utf-8');

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  bool get persistentConnection => true;

  @override
  String get reasonPhrase => 'OK';

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.fromIterable([_body]).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
