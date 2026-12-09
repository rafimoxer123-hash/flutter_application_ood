import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_ood/features/cart/models/cart_item.dart';
import 'package:flutter_application_ood/features/cart/models/checkout_rules.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';

// ---------------------------------------------------------------------------
// Fixture: DTO seperti yang dikirim backend (PesananPembeliDto/PengirimanDto)
// ---------------------------------------------------------------------------

Map<String, dynamic> _orderJson({
  String status = 'Baru',
  String metode = 'COD',
  bool lunas = false,
  Object? pembayaran,
  Object? pengiriman = _absent,
}) => {
  'kode': 'ORD-1001',
  'toko': {'id': 3, 'nama': 'Rawon Bu Sri'},
  'status': status,
  'metode': metode,
  'lunas': lunas,
  'total': 60000,
  'ongkir': 8000,
  'totalBayar': 68000,
  'alamat': 'Jl. Kawi No. 5, Malang',
  'alamatLat': -7.9666,
  'alamatLng': 112.6326,
  'catatan': null,
  'dibuatPada': '2026-12-01T03:15:00.000Z',
  'items': [
    {'nama': 'Rawon daging', 'qty': 2, 'harga': 25000},
    {'nama': 'Es teh', 'qty': 2, 'harga': 5000},
  ],
  'pembayaran': pembayaran,
  if (!identical(pengiriman, _absent)) 'pengiriman': pengiriman,
};

const Object _absent = Object();

Map<String, dynamic> _courierJson({
  String kurir = 'gojek',
  String status = 'picking_up',
  String tahap = 'menjemput',
  bool aktif = true,
  Object? driver = const {
    'nama': 'Budi',
    'telepon': '081234567890',
    'plat': 'N 1234 AB',
    'foto': null,
  },
}) => {
  'id': 7,
  'kurir': kurir,
  'layanan': 'instant',
  'namaLayanan': kurir == 'grab' ? 'GrabExpress Instant' : 'GoSend Instant',
  'status': status,
  'statusLabel': 'Kurir menuju lapak',
  'tahap': tahap,
  'aktif': aktif,
  'bisaDibatalkan': true,
  'harga': 15000,
  'nomorResi': 'GK-123',
  'linkLacak': 'https://track.example/abc',
  'driver': driver,
  'riwayat': [
    {
      'status': 'confirmed',
      'statusLabel': 'Mencari kurir',
      'waktu': '2026-12-01T03:20:00.000Z',
    },
    {
      'status': 'picking_up',
      'statusLabel': 'Kurir menuju lapak',
      'waktu': '2026-12-01T03:25:00.000Z',
    },
  ],
  'simulasi': true,
  'dibuatPada': '2026-12-01T03:20:00.000Z',
  'diperbaruiPada': '2026-12-01T03:25:00.000Z',
};

CourierInfo _courier(String tahap, {bool aktif = true}) =>
    CourierInfo.fromJson(_courierJson(tahap: tahap, aktif: aktif))!;

CartItem _cartItem(String name, {int? productId}) => CartItem(
  id: name,
  name: name,
  portion: '1 porsi',
  price: 10000,
  imageUrl: '',
  warungName: 'Rawon Bu Sri',
  productId: productId,
);

void main() {
  group('ServerOrder.fromJson (PesananPembeliDto -> model)', () {
    test('memetakan semua kolom pesanan, item, dan pembayaran', () {
      final order = ServerOrder.fromJson(
        _orderJson(
          metode: 'BCA VA',
          pembayaran: {
            'metode': 'BCA VA',
            'jumlah': 68000,
            'status': 'menunggu',
            'penyedia': 'midtrans',
            'kodeBayar': 'https://app.sandbox.midtrans.com/snap/v4/x',
            'kedaluwarsaPada': null,
            'dibayarPada': null,
          },
        ),
      )!;

      expect(order.kode, 'ORD-1001');
      expect(order.tokoId, 3);
      expect(order.tokoNama, 'Rawon Bu Sri');
      expect(order.status, ServerOrderStatus.baru);
      expect(order.metode, 'BCA VA');
      expect(order.lunas, isFalse);
      expect(order.total, 60000);
      expect(order.ongkir, 8000);
      expect(order.totalBayar, 68000);
      expect(order.alamat, 'Jl. Kawi No. 5, Malang');
      expect(order.alamatLat, closeTo(-7.9666, 1e-9));
      expect(order.alamatLng, closeTo(112.6326, 1e-9));
      expect(order.catatan, isNull);
      expect(order.dibuatPada, DateTime.utc(2026, 12, 1, 3, 15));
      expect(order.items, hasLength(2));
      expect(order.items.first.nama, 'Rawon daging');
      expect(order.items.first.subtotal, 50000);
      expect(order.totalQuantity, 4);
      expect(order.pembayaran!.status, PaymentStatus.menunggu);
      expect(
        order.pembayaran!.paymentUrl,
        'https://app.sandbox.midtrans.com/snap/v4/x',
      );
      expect(order.isCashOnDelivery, isFalse);
    });

    test('data daftar (tanpa kunci pengiriman) -> kurir belum diketahui', () {
      final order = ServerOrder.fromJson(_orderJson())!;
      expect(order.pengiriman, isNull);
      expect(order.courierKnown, isFalse);
      expect(order.pembayaran, isNull);
    });

    test('detail dengan pengiriman null -> kurir diketahui, tidak ada', () {
      final order = ServerOrder.fromJson(_orderJson(pengiriman: null))!;
      expect(order.pengiriman, isNull);
      expect(order.courierKnown, isTrue);
    });

    test('detail dengan pengiriman -> semua kolom kurir terbaca', () {
      final order = ServerOrder.fromJson(
        _orderJson(status: 'Diproses', pengiriman: _courierJson()),
      )!;
      final courier = order.pengiriman!;
      expect(order.courierKnown, isTrue);
      expect(courier.id, 7);
      expect(courier.isGojek, isTrue);
      expect(courier.namaLayanan, 'GoSend Instant');
      expect(courier.status, 'picking_up');
      expect(courier.statusLabel, 'Kurir menuju lapak');
      expect(courier.tahap, CourierStage.menjemput);
      expect(courier.aktif, isTrue);
      expect(courier.bisaDibatalkan, isTrue);
      expect(courier.harga, 15000);
      expect(courier.nomorResi, 'GK-123');
      expect(courier.linkLacak, 'https://track.example/abc');
      expect(courier.simulasi, isTrue);
      expect(courier.driver!.nama, 'Budi');
      expect(courier.driver!.telepon, '081234567890');
      expect(courier.driver!.plat, 'N 1234 AB');
      expect(courier.driver!.foto, isNull);
      expect(courier.riwayat, hasLength(2));
      expect(courier.riwayat.last.statusLabel, 'Kurir menuju lapak');
      expect(courier.riwayat.last.waktu, DateTime.utc(2026, 12, 1, 3, 25));
    });

    test('driver null (kurir belum ditemukan) dan kurir grab', () {
      final courier = CourierInfo.fromJson(
        _courierJson(
          kurir: 'grab',
          status: 'confirmed',
          tahap: 'mencari',
          driver: null,
        ),
      )!;
      expect(courier.isGrab, isTrue);
      expect(courier.driver, isNull);
    });

    test('toleran terhadap angka berbentuk teks dan nilai kosong', () {
      final order = ServerOrder.fromJson({
        'kode': 'ORD-9',
        'toko': {'id': '4', 'nama': 'Warung X'},
        'status': 'Selesai',
        'metode': 'COD',
        'lunas': 1,
        'total': '12000',
        'ongkir': 8000,
        'alamatLat': '-7.9',
        'alamatLng': null,
        'dibuatPada': 'bukan tanggal',
        'items': [
          {'nama': '', 'qty': 1, 'harga': 1},
          {'nama': 'Tahu', 'qty': '3', 'harga': '2000'},
          'rusak',
        ],
      })!;
      expect(order.tokoId, 4);
      expect(order.lunas, isTrue);
      expect(order.total, 12000);
      // totalBayar tidak dikirim: total + ongkir
      expect(order.totalBayar, 20000);
      // Koordinat hanya dipakai bila lengkap berpasangan
      expect(order.alamatLat, isNull);
      expect(order.alamatLng, isNull);
      expect(order.items.single.nama, 'Tahu');
      expect(order.items.single.qty, 3);
    });

    test('bukan objek atau tanpa kode -> null', () {
      expect(ServerOrder.fromJson(null), isNull);
      expect(ServerOrder.fromJson('ORD-1'), isNull);
      expect(ServerOrder.fromJson({'kode': ''}), isNull);
    });

    test('toJson -> fromJson menghasilkan data yang sama', () {
      final original = ServerOrder.fromJson(
        _orderJson(
          status: 'Diproses',
          pengiriman: _courierJson(),
          pembayaran: {
            'metode': 'QRIS',
            'jumlah': 68000,
            'status': 'berhasil',
            'penyedia': 'midtrans',
            'kodeBayar': null,
            'kedaluwarsaPada': null,
            'dibayarPada': '2026-12-01T03:16:00.000Z',
          },
        ),
      )!;
      final copy = ServerOrder.fromJson(original.toJson())!;
      expect(copy.toJson(), original.toJson());
      expect(copy.pengiriman!.driver!.plat, 'N 1234 AB');
      expect(copy.pembayaran!.dibayarPada, DateTime.utc(2026, 12, 1, 3, 16));
    });

    test(
      'withCourierFrom mempertahankan info kurir lama untuk data daftar',
      () {
        final detail = ServerOrder.fromJson(
          _orderJson(status: 'Diproses', pengiriman: _courierJson()),
        )!;
        final fromList = ServerOrder.fromJson(_orderJson(status: 'Diproses'))!;
        final merged = fromList.withCourierFrom(detail);
        expect(merged.courierKnown, isTrue);
        expect(merged.pengiriman!.id, 7);

        // Data detail baru (pengiriman null) tidak ditimpa info lama
        final freshDetail = ServerOrder.fromJson(
          _orderJson(status: 'Diproses', pengiriman: null),
        )!;
        expect(freshDetail.withCourierFrom(detail).pengiriman, isNull);
      },
    );
  });

  group('OrderItemModel dari pesanan server', () {
    test('fromServer mengisi kolom tampilan', () {
      final server = ServerOrder.fromJson(
        _orderJson(status: 'Diproses', pengiriman: _courierJson()),
      )!;
      final model = OrderItemModel.fromServer(server);
      expect(model.isServerOrder, isTrue);
      expect(model.orderId, 'ORD-1001');
      expect(model.warungName, 'Rawon Bu Sri');
      expect(model.itemsSummary, '4 menu: 2x Rawon daging, 2x Es teh');
      expect(model.totalPayment, 68000);
      expect(model.status, 'Kurir menuju lapak');
      expect(model.driverName, 'Budi');
      expect(model.paymentMethod, 'Bayar di Tempat (COD)');
    });

    test('toJson/fromJson memulihkan pesanan server (refresh browser)', () {
      final server = ServerOrder.fromJson(_orderJson(pengiriman: null))!;
      final restored = OrderItemModel.fromJson(
        OrderItemModel.fromServer(server).toJson(),
      );
      expect(restored.isServerOrder, isTrue);
      expect(restored.server!.kode, 'ORD-1001');
      expect(restored.status, 'Menunggu konfirmasi warung');
    });

    test('pesanan demo lama tetap terbaca tanpa data server', () {
      final demo = OrderItemModel.fromJson({
        'orderId': '#OOD-1',
        'warungName': 'Warung Demo',
        'itemsSummary': '1 menu',
        'totalPayment': 20000,
        'status': 'Mode demo - belum dikirim ke warung',
      });
      expect(demo.isServerOrder, isFalse);
      expect(demo.toJson().containsKey('server'), isFalse);
    });
  });

  group('orderTimelineStep (status -> langkah timeline)', () {
    test('Baru -> 0 (Menunggu toko)', () {
      expect(orderTimelineStep('Baru', null), 0);
    });

    test('Diproses tanpa kurir -> 2 (Disiapkan)', () {
      expect(orderTimelineStep('Diproses', null), 2);
    });

    test('Diproses, kurir mencari/menjemput -> 2', () {
      expect(orderTimelineStep('Diproses', _courier('mencari')), 2);
      expect(orderTimelineStep('Diproses', _courier('menjemput')), 2);
    });

    test('kurir mengantar -> 3 (Diantar)', () {
      expect(orderTimelineStep('Diproses', _courier('mengantar')), 3);
    });

    test('kurir selesai atau pesanan Selesai -> 4', () {
      expect(
        orderTimelineStep('Diproses', _courier('selesai', aktif: false)),
        4,
      );
      expect(orderTimelineStep('Selesai', null), 4);
      expect(orderTimelineStep('Selesai', _courier('mengantar')), 4);
    });

    test('kurir gagal saat Diproses -> tetap 2', () {
      expect(orderTimelineStep('Diproses', _courier('gagal', aktif: false)), 2);
    });

    test('Dibatalkan -> dibatalkan (tanpa progres), apa pun kurirnya', () {
      expect(orderTimelineStep('Dibatalkan', null), kTimelineCancelled);
      expect(
        orderTimelineStep('Dibatalkan', _courier('mengantar')),
        kTimelineCancelled,
      );
    });

    test('status tidak dikenal -> 0', () {
      expect(orderTimelineStep('Lainnya', null), 0);
    });
  });

  group('aktif/riwayat, kurir, dan pembayaran', () {
    test('isServerOrderActive', () {
      expect(isServerOrderActive('Baru', null), isTrue);
      expect(isServerOrderActive('Diproses', null), isTrue);
      expect(isServerOrderActive('Selesai', null), isFalse);
      expect(isServerOrderActive('Dibatalkan', null), isFalse);
      // Kurir masih aktif: tetap dianggap berjalan
      expect(isServerOrderActive('Selesai', _courier('mengantar')), isTrue);
    });

    test('courierStepIndex', () {
      expect(courierStepIndex('mencari'), 0);
      expect(courierStepIndex('menjemput'), 1);
      expect(courierStepIndex('mengantar'), 2);
      expect(courierStepIndex('selesai'), 3);
      expect(courierStepIndex('gagal'), -1);
    });

    test('serverOrderStatusLabel', () {
      ServerOrder order(String status, [Object? courier = _absent]) =>
          ServerOrder.fromJson(
            _orderJson(status: status, pengiriman: courier),
          )!;
      expect(
        serverOrderStatusLabel(order('Baru')),
        'Menunggu konfirmasi warung',
      );
      expect(
        serverOrderStatusLabel(order('Diproses')),
        'Sedang disiapkan warung',
      );
      expect(
        serverOrderStatusLabel(order('Diproses', _courierJson())),
        'Kurir menuju lapak',
      );
      expect(serverOrderStatusLabel(order('Selesai')), 'Pesanan selesai');
      expect(serverOrderStatusLabel(order('Dibatalkan')), 'Pesanan dibatalkan');
    });

    test('paymentStateOf / paymentStatusLabel', () {
      ServerOrder order({
        String metode = 'QRIS',
        bool lunas = false,
        String? payStatus,
      }) => ServerOrder.fromJson(
        _orderJson(
          metode: metode,
          lunas: lunas,
          pembayaran: payStatus == null
              ? null
              : {
                  'metode': metode,
                  'jumlah': 68000,
                  'status': payStatus,
                  'penyedia': 'midtrans',
                },
        ),
      )!;

      expect(
        paymentStateOf(order(metode: 'COD')),
        OrderPaymentState.cashOnDelivery,
      );
      expect(paymentStatusLabel(order(lunas: true)), 'Lunas');
      expect(
        paymentStateOf(order(payStatus: 'berhasil')),
        OrderPaymentState.paid,
      );
      expect(
        paymentStatusLabel(order(payStatus: 'menunggu')),
        'Menunggu pembayaran',
      );
      expect(
        paymentStateOf(order(payStatus: 'gagal')),
        OrderPaymentState.failed,
      );
      expect(paymentStatusLabel(order(payStatus: 'gagal')), 'Pembayaran gagal');
      expect(
        paymentStateOf(order(payStatus: 'kedaluwarsa')),
        OrderPaymentState.expired,
      );
      expect(
        paymentStatusLabel(order(payStatus: 'kedaluwarsa')),
        'Batas waktu pembayaran habis',
      );
    });

    test('paymentStatusLabel pesanan yang dibatalkan sebelum dibayar', () {
      // Pembatalan oleh pembeli/warung menandai tagihan yang belum lunas
      // sebagai gagal, termasuk tagihan COD
      ServerOrder cancelled({
        String metode = 'BCA VA',
        bool lunas = false,
        String payStatus = 'gagal',
      }) => ServerOrder.fromJson(
        _orderJson(
          status: 'Dibatalkan',
          metode: metode,
          lunas: lunas,
          pembayaran: {
            'metode': metode,
            'jumlah': 68000,
            'status': payStatus,
            'penyedia': metode == 'COD' ? 'manual' : 'midtrans',
          },
        ),
      )!;

      expect(paymentStatusLabel(cancelled()), 'Tidak dibayar');
      expect(isCancelledUnpaid(cancelled()), isTrue);
      expect(
        paymentStatusLabel(cancelled(payStatus: 'menunggu')),
        'Tidak dibayar',
      );
      expect(paymentStatusLabel(cancelled(metode: 'COD')), 'Tidak ditagih');
      // Batas bayar habis dan uang yang sudah masuk tetap dengan labelnya
      expect(
        paymentStatusLabel(cancelled(payStatus: 'kedaluwarsa')),
        'Batas waktu pembayaran habis',
      );
      expect(isCancelledUnpaid(cancelled(payStatus: 'kedaluwarsa')), isFalse);
      expect(
        paymentStatusLabel(cancelled(lunas: true, payStatus: 'berhasil')),
        'Lunas',
      );
      // Pesanan yang tidak dibatalkan tidak terpengaruh
      final active = ServerOrder.fromJson(
        _orderJson(
          metode: 'BCA VA',
          pembayaran: {
            'metode': 'BCA VA',
            'jumlah': 68000,
            'status': 'gagal',
            'penyedia': 'midtrans',
          },
        ),
      )!;
      expect(isCancelledUnpaid(active), isFalse);
      expect(paymentStatusLabel(active), 'Pembayaran gagal');
    });
  });

  group('aturan pembayaran Midtrans', () {
    final now = DateTime.utc(2026, 12, 1, 3, 30);

    ServerOrder order({
      String metode = 'QRIS',
      String status = 'Baru',
      bool lunas = false,
      bool bisaDibatalkan = false,
      String? payStatus = 'menunggu',
      Object? bisaDibayar = _absent,
      DateTime? deadline,
      bool perluRefund = false,
      String? jenisBayar,
      Object? sisaDetik = _absent,
      Object? alasanRefund = _absent,
      DateTime? receivedAt,
      String? kodeBayar,
    }) {
      final json = _orderJson(
        metode: metode,
        status: status,
        lunas: lunas,
        pembayaran: payStatus == null
            ? null
            : {
                'metode': metode,
                'jumlah': 68000,
                'status': payStatus,
                'penyedia': 'midtrans',
                'kodeBayar': kodeBayar,
                'kedaluwarsaPada': deadline?.toIso8601String(),
                'dibayarPada': null,
                'jenisBayar': jenisBayar,
                'perluRefund': perluRefund,
                if (!identical(bisaDibayar, _absent))
                  'bisaDibayar': bisaDibayar,
                if (!identical(sisaDetik, _absent)) 'sisaDetik': sisaDetik,
                if (!identical(alasanRefund, _absent))
                  'alasanRefund': alasanRefund,
              },
      )..['bisaDibatalkan'] = bisaDibatalkan;
      return ServerOrder.fromJson(json, now: receivedAt)!;
    }

    test('kolom baru PembayaranDto & bisaDibatalkan terbaca', () {
      final o = order(
        bisaDibatalkan: true,
        bisaDibayar: true,
        deadline: DateTime.utc(2026, 12, 1, 4, 15),
        jenisBayar: 'bank_transfer',
        perluRefund: true,
      );
      expect(o.bisaDibatalkan, isTrue);
      expect(o.pembayaran!.bisaDibayar, isTrue);
      expect(o.pembayaran!.jenisBayar, 'bank_transfer');
      expect(o.pembayaran!.perluRefund, isTrue);
      expect(o.pembayaran!.kedaluwarsaPada, DateTime.utc(2026, 12, 1, 4, 15));

      // Tidak dikirim server (versi lama): bisaDibayar tidak diketahui
      final legacy = order();
      expect(legacy.pembayaran!.bisaDibayar, isNull);
      expect(legacy.pembayaran!.perluRefund, isFalse);
      expect(legacy.bisaDibatalkan, isFalse);

      // toJson -> fromJson mempertahankan kolom baru (termasuk null)
      for (final original in [o, legacy]) {
        final copy = ServerOrder.fromJson(original.toJson())!;
        expect(copy.toJson(), original.toJson());
        expect(copy.pembayaran!.bisaDibayar, original.pembayaran!.bisaDibayar);
        expect(copy.bisaDibatalkan, original.bisaDibatalkan);
      }
    });

    test('canStartPayment mengikuti bisaDibayar dari server', () {
      expect(canStartPayment(order(bisaDibayar: true)), isTrue);
      expect(canStartPayment(order(bisaDibayar: false)), isFalse);
      // Gagal tetapi server mengizinkan bayar ulang
      expect(
        canStartPayment(order(payStatus: 'gagal', bisaDibayar: true)),
        isTrue,
      );
      // COD tidak pernah dibayar online
      expect(
        canStartPayment(order(metode: 'COD', bisaDibayar: true)),
        isFalse,
      );
    });

    test('canStartPayment tanpa bisaDibayar memakai aturan lama', () {
      expect(canStartPayment(order()), isTrue);
      expect(canStartPayment(order(payStatus: null)), isTrue);
      expect(canStartPayment(order(lunas: true)), isFalse);
      expect(canStartPayment(order(metode: 'COD')), isFalse);
      expect(canStartPayment(order(payStatus: 'gagal')), isFalse);
      expect(canStartPayment(order(status: 'Dibatalkan')), isFalse);
    });

    test(
      'hitung mundur perangkat habis tidak menutup tombol bayar selama '
      'server masih mengizinkan',
      () {
        final deadline = DateTime.utc(2026, 12, 1, 3, 45);
        final o = order(bisaDibayar: true, deadline: deadline);
        expect(isPaymentDeadlinePassed(o, now: now), isFalse);
        expect(isPaymentDeadlinePassed(o, now: deadline), isTrue);
        // Jam perangkat bisa meleset: tombol tetap mengikuti bisaDibayar
        expect(canStartPayment(o), isTrue);
        expect(isPaymentDeadlineOver(o, now: deadline), isFalse);

        // Server sudah tidak mengizinkan: baru dianggap habis
        final closed = order(bisaDibayar: false, deadline: deadline);
        expect(canStartPayment(closed), isFalse);
        expect(isPaymentDeadlineOver(closed, now: now), isFalse);
        expect(isPaymentDeadlineOver(closed, now: deadline), isTrue);
        expect(
          isPaymentDeadlineOver(
            closed,
            now: deadline.add(const Duration(minutes: 1)),
          ),
          isTrue,
        );

        // Pesanan lama tanpa batas waktu tidak pernah kedaluwarsa di perangkat
        expect(isPaymentDeadlinePassed(order(), now: now), isFalse);
        expect(
          isPaymentDeadlineOver(order(bisaDibayar: false), now: now),
          isFalse,
        );
      },
    );

    test('canRetryPayment hanya untuk pembayaran gagal yang boleh diulang', () {
      expect(
        canRetryPayment(order(payStatus: 'gagal', bisaDibayar: true)),
        isTrue,
      );
      expect(
        canRetryPayment(order(payStatus: 'gagal', bisaDibayar: false)),
        isFalse,
      );
      // Batas waktu menurut jam perangkat sudah lewat, tetapi server masih
      // mengizinkan: tetap boleh (server menolak dengan 409 bila sudah lewat)
      expect(
        canRetryPayment(
          order(
            payStatus: 'gagal',
            bisaDibayar: true,
            deadline: DateTime.utc(2026, 12, 1, 3, 0),
          ),
        ),
        isTrue,
      );
      // Masih menunggu: "Bayar sekarang", bukan "Bayar ulang"
      expect(canRetryPayment(order(bisaDibayar: true)), isFalse);
    });

    group('sisa waktu < 2 menit: server tidak membuat sesi bayar baru', () {
      // Jam perangkat 3 jam lebih cepat daripada server (batas 04:15 UTC)
      final receivedAt = DateTime.utc(2026, 12, 1, 7, 0);
      final serverDeadline = DateTime.utc(2026, 12, 1, 4, 15);
      const snapUrl =
          'https://app.sandbox.midtrans.com/snap/v4/redirection/abc';

      test('pembayaran gagal: "Bayar ulang" hilang saat sisa < 2 menit', () {
        final o = order(
          payStatus: 'gagal',
          bisaDibayar: true,
          deadline: serverDeadline,
          sisaDetik: 300,
          receivedAt: receivedAt,
        );
        final cutoff = receivedAt.add(const Duration(minutes: 3));
        expect(newPaymentCutoff(o), cutoff);
        expect(canStartPayment(o, now: receivedAt), isTrue);
        expect(canRetryPayment(o, now: receivedAt), isTrue);
        // Tepat 2 menit tersisa: server masih mau membuat sesi baru
        expect(isTooLateForNewPayment(o, now: cutoff), isFalse);
        expect(canStartPayment(o, now: cutoff), isTrue);
        // Kurang dari 2 menit: server menjawab 409 "hampir habis"
        final late = cutoff.add(const Duration(seconds: 1));
        expect(isTooLateForNewPayment(o, now: late), isTrue);
        expect(canStartPayment(o, now: late), isFalse);
        expect(canRetryPayment(o, now: late), isFalse);
        // Belum nol: "hampir habis", belum "batas waktu habis"
        expect(isPaymentDeadlineOver(o, now: late), isFalse);
        // Nol: batas waktu habis, pesanan akan dibatalkan otomatis
        final zero = receivedAt.add(const Duration(seconds: 300));
        expect(isPaymentDeadlineOver(o, now: zero), isTrue);
      });

      test('halaman pembayaran yang masih berjalan tetap bisa dibuka', () {
        final withSession = order(
          bisaDibayar: true,
          deadline: serverDeadline,
          sisaDetik: 60,
          receivedAt: receivedAt,
          kodeBayar: snapUrl,
        );
        expect(withSession.pembayaran!.paymentUrl, snapUrl);
        expect(newPaymentCutoff(withSession), isNull);
        expect(canStartPayment(withSession, now: receivedAt), isTrue);
        expect(isTooLateForNewPayment(withSession, now: receivedAt), isFalse);
        // Hitung mundur dari sisaDetik sudah nol: batas server paling lambat
        // sekitar 1 detik lagi dan halaman Snap sudah berakhir, jadi tombol
        // "Bayar sekarang" hilang walaupun jawaban terakhir masih mengizinkan
        final zero = receivedAt.add(const Duration(seconds: 60));
        expect(
          canStartPayment(
            withSession,
            now: zero.subtract(const Duration(milliseconds: 1)),
          ),
          isTrue,
        );
        expect(canStartPayment(withSession, now: zero), isFalse);
        expect(isPaymentDeadlineOver(withSession, now: zero), isTrue);

        // Menunggu tanpa halaman pembayaran (sesi belum pernah dibuat)
        final noSession = order(
          bisaDibayar: true,
          deadline: serverDeadline,
          sisaDetik: 60,
          receivedAt: receivedAt,
        );
        expect(canStartPayment(noSession, now: receivedAt), isFalse);
        expect(isPaymentDeadlineOver(noSession, now: receivedAt), isFalse);
        expect(isPaymentDeadlineOver(noSession, now: zero), isTrue);
      });

      test('jawaban yang tiba sesaat sebelum batas server (sisaDetik 0)', () {
        // Server masih menyebut gagal dan bisaDibayar true. Yang tampil
        // "batas waktu habis, dibatalkan otomatis", tanpa "Bayar ulang".
        final early = order(
          payStatus: 'gagal',
          bisaDibayar: true,
          deadline: serverDeadline,
          sisaDetik: 0,
          receivedAt: receivedAt,
        );
        expect(canStartPayment(early, now: receivedAt), isFalse);
        expect(isPaymentDeadlineOver(early, now: receivedAt), isTrue);
      });

      test('server menolak (bisaDibayar false) saat sisa < 2 menit', () {
        // Pembayaran gagal, atau belum pernah dibuka, dengan sisa 90 detik:
        // tanpa tombol bayar, dengan penjelasan "hampir habis" (bukan galat
        // atau ajakan membayar tanpa tombol)
        final zero = receivedAt.add(const Duration(seconds: 90));
        for (final payStatus in ['gagal', 'menunggu']) {
          final o = order(
            payStatus: payStatus,
            bisaDibayar: false,
            deadline: serverDeadline,
            sisaDetik: 90,
            receivedAt: receivedAt,
          );
          expect(canStartPayment(o, now: receivedAt), isFalse);
          expect(isTooLateForNewPayment(o, now: receivedAt), isTrue);
          expect(isPaymentDeadlineOver(o, now: receivedAt), isFalse);
          expect(isPaymentDeadlineOver(o, now: zero), isTrue);
          // Halaman dibangun ulang saat batas 2 menit (sudah lewat) dan nol
          expect(paymentUiChangeTimes(o), [
            receivedAt.subtract(const Duration(seconds: 30)),
            zero,
          ]);
        }

        // Halaman pembayaran masih tersimpan, tetapi server tidak lagi
        // mengizinkannya (mis. halaman Snap-nya sudah berakhir): sama,
        // "hampir habis"
        final closedPage = order(
          bisaDibayar: false,
          deadline: serverDeadline,
          sisaDetik: 50,
          receivedAt: receivedAt,
          kodeBayar: snapUrl,
        );
        expect(closedPage.pembayaran!.paymentUrl, snapUrl);
        expect(
          newPaymentCutoff(closedPage),
          receivedAt.subtract(const Duration(seconds: 70)),
        );
        expect(isTooLateForNewPayment(closedPage, now: receivedAt), isTrue);
        expect(canStartPayment(closedPage, now: receivedAt), isFalse);
        expect(isPaymentDeadlineOver(closedPage, now: receivedAt), isFalse);

        // Tidak menunggu pembayaran online: tidak ada yang dijadwalkan
        expect(
          paymentUiChangeTimes(
            order(
              lunas: true,
              payStatus: 'berhasil',
              sisaDetik: 90,
              receivedAt: receivedAt,
            ),
          ),
          isEmpty,
        );
      });

      test('sejalan dengan bisaDibayar server di sekitar batas 2 menit', () {
        // Aturan server (bisaDibayarOnline tanpa sesi terbuka): boleh bila
        // sisa >= 2 menit; sisaDetik dibulatkan ke bawah. Jawaban disusun
        // pada berbagai saat di sekitar batas 2 menit dan tiba setelah
        // perjalanan 0-900 ms.
        final deadlineMs = serverDeadline.millisecondsSinceEpoch + 700;
        for (final latencyMs in [0, 150, 900]) {
          for (var leftMs = 118000; leftMs <= 123000; leftMs += 37) {
            final composedMs = deadlineMs - leftMs;
            final serverAllows = leftMs >= 120000;
            final o = order(
              payStatus: 'gagal',
              bisaDibayar: serverAllows,
              deadline: DateTime.fromMillisecondsSinceEpoch(
                deadlineMs,
                isUtc: true,
              ),
              sisaDetik: leftMs ~/ 1000,
              receivedAt: receivedAt,
            );
            final reason = 'sisa ${leftMs}ms, perjalanan ${latencyMs}ms';
            // Saat jawaban diterima: tombol bayar persis mengikuti server,
            // dan penolakan selalu disertai penjelasan "hampir habis"
            expect(
              canStartPayment(o, now: receivedAt),
              serverAllows,
              reason: reason,
            );
            expect(
              isTooLateForNewPayment(o, now: receivedAt),
              !serverAllows,
              reason: reason,
            );
            // Batas 2 menit di perangkat (dipetakan ke jam server) paling
            // awal 1 detik sebelum server mulai menolak, paling lambat
            // selama perjalanan jawaban sesudahnya
            final cutoffServerMs =
                composedMs +
                latencyMs +
                newPaymentCutoff(o)!.difference(receivedAt).inMilliseconds;
            final flipMs = deadlineMs - 120000;
            expect(
              cutoffServerMs - flipMs,
              allOf(
                greaterThan(latencyMs - 1000),
                lessThanOrEqualTo(latencyMs),
              ),
              reason: reason,
            );
          }
        }
      });

      test('tidak berlaku tanpa sisaDetik atau tanpa tagihan online', () {
        // Server lama: batas dari kedaluwarsaPada (jam perangkat bisa
        // meleset) tidak dipakai untuk menyembunyikan tombol
        final legacy = order(
          payStatus: 'gagal',
          bisaDibayar: true,
          deadline: DateTime.utc(2026, 12, 1, 3, 31),
        );
        expect(newPaymentCutoff(legacy), isNull);
        expect(canStartPayment(legacy, now: now), isTrue);
        for (final o in [
          order(
            lunas: true,
            payStatus: 'berhasil',
            sisaDetik: 30,
            receivedAt: receivedAt,
          ),
          order(
            status: 'Dibatalkan',
            payStatus: 'kedaluwarsa',
            sisaDetik: 0,
            receivedAt: receivedAt,
          ),
          order(metode: 'COD', sisaDetik: 30, receivedAt: receivedAt),
        ]) {
          expect(newPaymentCutoff(o), isNull);
          expect(isTooLateForNewPayment(o, now: receivedAt), isFalse);
        }
      });
    });

    test('isAwaitingOnlinePayment: online, belum lunas, belum dibatalkan', () {
      expect(isAwaitingOnlinePayment(order()), isTrue);
      expect(isAwaitingOnlinePayment(order(payStatus: 'gagal')), isTrue);
      expect(isAwaitingOnlinePayment(order(payStatus: null)), isTrue);
      expect(isAwaitingOnlinePayment(order(payStatus: 'berhasil')), isFalse);
      expect(isAwaitingOnlinePayment(order(lunas: true)), isFalse);
      expect(
        isAwaitingOnlinePayment(order(payStatus: 'kedaluwarsa')),
        isFalse,
      );
      expect(isAwaitingOnlinePayment(order(status: 'Dibatalkan')), isFalse);
      expect(isAwaitingOnlinePayment(order(metode: 'COD')), isFalse);
    });

    test('isAwaitingAutoCancel: hitung mundur nol, pesanan belum dibatalkan', () {
      final receivedAt = DateTime.utc(2026, 12, 1, 7, 0);
      final zero = receivedAt.add(const Duration(seconds: 30));
      // Pembayaran gagal (biasanya tidak dipantau) tetap dicek setelah nol
      final failed = order(
        payStatus: 'gagal',
        bisaDibayar: true,
        sisaDetik: 30,
        receivedAt: receivedAt,
      );
      expect(isAwaitingAutoCancel(failed, now: receivedAt), isFalse);
      expect(isAwaitingAutoCancel(failed, now: zero), isTrue);
      final waiting = order(sisaDetik: 0, receivedAt: receivedAt);
      expect(isAwaitingAutoCancel(waiting, now: receivedAt), isTrue);
      // Sudah dibatalkan/lunas, COD, atau tanpa batas waktu: tidak
      for (final o in [
        order(
          status: 'Dibatalkan',
          payStatus: 'kedaluwarsa',
          sisaDetik: 0,
          receivedAt: receivedAt,
        ),
        order(
          lunas: true,
          payStatus: 'berhasil',
          sisaDetik: 0,
          receivedAt: receivedAt,
        ),
        order(metode: 'COD', sisaDetik: 0, receivedAt: receivedAt),
        order(payStatus: 'gagal'),
      ]) {
        expect(isAwaitingAutoCancel(o, now: zero), isFalse);
      }
    });

    test('pengecekan saat hitung mundur habis dikirim 2 detik kemudian', () {
      // sisaDetik dibulatkan ke bawah: nol di perangkat paling awal sekitar
      // 1 detik sebelum batas server, jadi pengecekannya tiba sesudahnya
      expect(kPaymentExpiryCheckDelay, const Duration(seconds: 2));
    });

    group('sisaDetik dan batasLokal (jam perangkat)', () {
      // Batas menurut server 04:15 UTC; jam perangkat 3 jam lebih cepat
      final serverDeadline = DateTime.utc(2026, 12, 1, 4, 15);
      final deviceNow = DateTime.utc(2026, 12, 1, 7, 5);

      test('batasLokal = saat respons diterima + sisaDetik', () {
        final o = order(
          bisaDibayar: true,
          deadline: serverDeadline,
          sisaDetik: 600,
          receivedAt: deviceNow,
        );
        final payment = o.pembayaran!;
        expect(payment.batasLokal, deviceNow.add(const Duration(minutes: 10)));
        expect(payment.countdownDeadline, payment.batasLokal);
        // Jam tampilan tetap dari server
        expect(payment.kedaluwarsaPada, serverDeadline);

        // Jam perangkat yang meleset jauh tidak membuat hitung mundur habis
        expect(isPaymentDeadlinePassed(o, now: deviceNow), isFalse);
        expect(
          isPaymentDeadlinePassed(
            o,
            now: deviceNow.add(const Duration(seconds: 599)),
          ),
          isFalse,
        );
        expect(
          isPaymentDeadlinePassed(
            o,
            now: deviceNow.add(const Duration(seconds: 600)),
          ),
          isTrue,
        );
      });

      test('tanpa sisaDetik memakai kedaluwarsaPada (server lama)', () {
        final o = order(deadline: serverDeadline, receivedAt: deviceNow);
        expect(o.pembayaran!.batasLokal, isNull);
        expect(o.pembayaran!.countdownDeadline, serverDeadline);
        expect(isPaymentDeadlinePassed(o, now: deviceNow), isTrue);

        // sisaDetik null (tanpa batas waktu) juga tidak membuat batasLokal
        final legacy = order(sisaDetik: null, receivedAt: deviceNow);
        expect(legacy.pembayaran!.batasLokal, isNull);
        expect(legacy.pembayaran!.countdownDeadline, isNull);
        expect(isPaymentDeadlinePassed(legacy, now: deviceNow), isFalse);
      });

      test('sisaDetik 0/negatif berarti sudah habis; teks angka diterima', () {
        for (final value in [0, -5]) {
          final o = order(
            deadline: serverDeadline,
            sisaDetik: value,
            receivedAt: deviceNow,
          );
          expect(o.pembayaran!.batasLokal, deviceNow);
          expect(isPaymentDeadlinePassed(o, now: deviceNow), isTrue);
        }
        final fromText = order(sisaDetik: '90', receivedAt: deviceNow);
        expect(
          fromText.pembayaran!.batasLokal,
          deviceNow.add(const Duration(seconds: 90)),
        );
        // Nilai rusak diabaikan
        final broken = order(sisaDetik: 'abc', receivedAt: deviceNow);
        expect(broken.pembayaran!.batasLokal, isNull);
      });

      test('toJson menyimpan batasLokal, tanpa sisaDetik yang sudah basi', () {
        final original = order(
          bisaDibayar: true,
          deadline: serverDeadline,
          sisaDetik: 600,
          receivedAt: deviceNow,
        );
        final json = original.toJson();
        final paymentJson = json['pembayaran'] as Map<String, dynamic>;
        expect(paymentJson.containsKey('sisaDetik'), isFalse);
        expect(paymentJson['batasLokal'], '2026-12-01T07:15:00.000Z');

        // Dipulihkan 10 menit kemudian (refresh browser): sisaDetik tidak
        // dihitung ulang dari waktu pemulihan
        final restored = ServerOrder.fromJson(
          json,
          now: deviceNow.add(const Duration(minutes: 10)),
        )!;
        expect(restored.pembayaran!.batasLokal, original.pembayaran!.batasLokal);
        expect(restored.toJson(), json);
        expect(
          isPaymentDeadlinePassed(
            restored,
            now: deviceNow.add(const Duration(minutes: 10)),
          ),
          isTrue,
        );
      });

      test('fromJson: sisaDetik segar > batasLokal tersimpan > '
          'kedaluwarsaPada', () {
        final stored = <String, dynamic>{
          'metode': 'QRIS',
          'jumlah': 68000,
          'status': 'menunggu',
          'penyedia': 'midtrans',
          'kedaluwarsaPada': serverDeadline.toIso8601String(),
          'batasLokal': '2026-12-01T07:20:00.000Z',
        };
        // Hanya batasLokal: dipakai apa adanya
        expect(
          ServerPayment.fromJson(stored, now: deviceNow)!.countdownDeadline,
          DateTime.utc(2026, 12, 1, 7, 20),
        );
        // sisaDetik segar ikut dikirim: lebih diutamakan
        expect(
          ServerPayment.fromJson({
            ...stored,
            'sisaDetik': 30,
          }, now: deviceNow)!.countdownDeadline,
          deviceNow.add(const Duration(seconds: 30)),
        );
        // Tanpa keduanya: kedaluwarsaPada
        expect(
          ServerPayment.fromJson({
            ...stored,
            'batasLokal': null,
          }, now: deviceNow)!.countdownDeadline,
          serverDeadline,
        );
      });
    });

    group('alasanRefund (pengembalian dana)', () {
      test('nilai dari server dipakai bila perluRefund', () {
        expect(
          refundReasonOf(
            order(
              lunas: true,
              payStatus: 'berhasil',
              perluRefund: true,
              alasanRefund: 'pembayaran_ganda',
            ),
          ),
          RefundReason.pembayaranGanda,
        );
        expect(
          refundReasonOf(
            order(
              status: 'Dibatalkan',
              lunas: true,
              payStatus: 'berhasil',
              perluRefund: true,
              alasanRefund: 'setelah_batal',
            ),
          ),
          RefundReason.setelahBatal,
        );
      });

      test('tanpa alasanRefund: Dibatalkan -> setelah batal, selain itu '
          'pembayaran ganda', () {
        ServerOrder paid(String status, {Object? alasan = _absent}) => order(
          status: status,
          lunas: true,
          payStatus: 'berhasil',
          perluRefund: true,
          alasanRefund: alasan,
        );
        expect(refundReasonOf(paid('Dibatalkan')), RefundReason.setelahBatal);
        for (final status in ['Baru', 'Diproses', 'Selesai']) {
          expect(refundReasonOf(paid(status)), RefundReason.pembayaranGanda);
        }
        // null atau nilai tidak dikenal juga memakai aturan cadangan
        expect(
          refundReasonOf(paid('Dibatalkan', alasan: null)),
          RefundReason.setelahBatal,
        );
        expect(
          refundReasonOf(paid('Diproses', alasan: 'lainnya')),
          RefundReason.pembayaranGanda,
        );
      });

      test('tidak ada pengembalian dana bila perluRefund false', () {
        expect(refundReasonOf(order()), isNull);
        expect(
          refundReasonOf(order(alasanRefund: 'pembayaran_ganda')),
          isNull,
        );
        expect(refundReasonOf(order(payStatus: null)), isNull);
      });

      test('lencana kartu sesuai alasannya; tersimpan saat toJson', () {
        final ganda = order(
          status: 'Diproses',
          lunas: true,
          payStatus: 'berhasil',
          perluRefund: true,
          alasanRefund: 'pembayaran_ganda',
        );
        final badge = orderPaymentBadge(ganda)!;
        expect(badge.label, 'Kelebihan dana akan dikembalikan');
        expect(badge.tone, PaymentBadgeTone.refund);
        // Pesanan tetap tampil lunas dan diproses seperti biasa
        expect(paymentStatusLabel(ganda), 'Lunas');
        expect(serverOrderStatusLabel(ganda), 'Sedang disiapkan warung');

        final batal = order(
          status: 'Dibatalkan',
          lunas: true,
          payStatus: 'berhasil',
          perluRefund: true,
        );
        expect(orderPaymentBadge(batal)!.label, 'Dana akan dikembalikan');

        final copy = ServerOrder.fromJson(ganda.toJson())!;
        expect(copy.pembayaran!.alasanRefund, 'pembayaran_ganda');
        expect(refundReasonOf(copy), RefundReason.pembayaranGanda);
        expect(copy.toJson(), ganda.toJson());
      });
    });

    test('status pesanan online Baru yang belum dibayar', () {
      expect(serverOrderStatusLabel(order()), 'Menunggu pembayaran');
      // Tagihan belum dikirim server: tetap menunggu pembayaran
      expect(
        serverOrderStatusLabel(order(payStatus: null)),
        'Menunggu pembayaran',
      );
      expect(
        serverOrderStatusLabel(order(payStatus: 'gagal')),
        'Pembayaran gagal',
      );
      expect(
        serverOrderStatusLabel(order(payStatus: 'kedaluwarsa')),
        'Batas waktu pembayaran habis',
      );
      // Sudah lunas atau COD: menunggu konfirmasi warung seperti biasa
      expect(
        serverOrderStatusLabel(order(payStatus: 'berhasil')),
        'Menunggu konfirmasi warung',
      );
      expect(
        serverOrderStatusLabel(order(lunas: true)),
        'Menunggu konfirmasi warung',
      );
      expect(
        serverOrderStatusLabel(order(metode: 'COD', payStatus: null)),
        'Menunggu konfirmasi warung',
      );
      // Status lain tidak berubah
      expect(
        serverOrderStatusLabel(order(status: 'Dibatalkan')),
        'Pesanan dibatalkan',
      );

      // Langkah pertama timeline Detail Pesanan ikut menyesuaikan
      expect(orderTimelineFirstStep(order()), 'Menunggu pembayaran');
      expect(
        orderTimelineFirstStep(order(payStatus: 'gagal')),
        'Pembayaran gagal',
      );
      expect(orderTimelineFirstStep(order(lunas: true)), 'Menunggu toko');
      expect(
        orderTimelineFirstStep(order(metode: 'COD', payStatus: null)),
        'Menunggu toko',
      );
      expect(
        orderTimelineFirstStep(order(status: 'Diproses', lunas: true)),
        'Menunggu toko',
      );

      // Kartu riwayat/akun: status sama dengan lencana pembayarannya, jadi
      // kartu hanya menampilkan salah satunya
      for (final o in [order(), order(payStatus: 'gagal')]) {
        expect(
          OrderItemModel.fromServer(o).status,
          orderPaymentBadge(o)!.label,
        );
        expect(OrderItemModel.fromServer(o).status, paymentStatusLabel(o));
      }
    });

    test('jeda setelah 429: pengecekan otomatis menunggu 60 detik', () {
      expect(kPaymentPollRateLimitBackoff, const Duration(seconds: 60));
      const fast = Duration(seconds: 5);
      expect(nextPollDelay(fast, now: now), fast);
      final limitedUntil = now.add(kPaymentPollRateLimitBackoff);
      expect(
        nextPollDelay(fast, rateLimitedUntil: limitedUntil, now: now),
        const Duration(seconds: 60),
      );
      expect(
        nextPollDelay(
          Duration.zero,
          rateLimitedUntil: limitedUntil,
          now: now.add(const Duration(seconds: 45)),
        ),
        const Duration(seconds: 15),
      );
      // Jeda sudah lewat: kembali ke jadwal biasa
      expect(
        nextPollDelay(
          fast,
          rateLimitedUntil: limitedUntil,
          now: now.add(const Duration(minutes: 2)),
        ),
        fast,
      );
    });

    test('shouldPollPayment hanya selama pembayaran online menunggu', () {
      expect(shouldPollPayment(order()), isTrue);
      expect(shouldPollPayment(order(payStatus: null)), isTrue);
      expect(shouldPollPayment(order(payStatus: 'berhasil')), isFalse);
      expect(shouldPollPayment(order(lunas: true)), isFalse);
      expect(shouldPollPayment(order(payStatus: 'gagal')), isFalse);
      expect(shouldPollPayment(order(payStatus: 'kedaluwarsa')), isFalse);
      expect(shouldPollPayment(order(status: 'Dibatalkan')), isFalse);
      expect(shouldPollPayment(order(metode: 'COD')), isFalse);
    });

    test('jeda polling: 5 detik selama 3 menit pertama, lalu 15 detik', () {
      expect(paymentPollInterval(Duration.zero), const Duration(seconds: 5));
      expect(
        paymentPollInterval(const Duration(minutes: 2, seconds: 59)),
        const Duration(seconds: 5),
      );
      expect(
        paymentPollInterval(const Duration(minutes: 3)),
        const Duration(seconds: 15),
      );
      expect(
        paymentPollInterval(const Duration(hours: 1)),
        const Duration(seconds: 15),
      );
    });

    test('format sisa waktu bayar', () {
      expect(
        formatPaymentRemaining(const Duration(minutes: 54, seconds: 12)),
        '54:12',
      );
      expect(formatPaymentRemaining(const Duration(seconds: 5)), '00:05');
      expect(
        formatPaymentRemaining(const Duration(milliseconds: 400)),
        '00:01',
      );
      expect(
        formatPaymentRemaining(const Duration(minutes: 59, seconds: 59)),
        '59:59',
      );
      expect(formatPaymentRemaining(const Duration(hours: 1)), '1 jam');
      expect(
        formatPaymentRemaining(const Duration(hours: 1, minutes: 3)),
        '1 jam 3 menit',
      );
      expect(
        formatPaymentRemaining(
          const Duration(hours: 23, minutes: 59, seconds: 30),
        ),
        '23 jam 59 menit',
      );
      expect(formatPaymentRemaining(Duration.zero), '00:00');
      expect(formatPaymentRemaining(const Duration(seconds: -3)), '00:00');
    });

    test('teks hitung mundur', () {
      expect(
        paymentCountdownLabel(
          now.add(const Duration(minutes: 54, seconds: 12)),
          now,
        ),
        'Bayar dalam 54:12',
      );
      expect(
        paymentCountdownLabel(
          now.add(const Duration(hours: 1, minutes: 3)),
          now,
        ),
        'Bayar dalam 1 jam 3 menit',
      );
      expect(paymentCountdownLabel(now, now), 'Batas waktu pembayaran habis');
      expect(
        paymentCountdownLabel(now.subtract(const Duration(minutes: 1)), now),
        'Batas waktu pembayaran habis',
      );
      // Sudah tidak bisa dibayar lagi (sisa < 2 menit): tanpa ajakan membayar
      expect(
        paymentCountdownLabel(
          now.add(const Duration(seconds: 90)),
          now,
          payable: false,
        ),
        'Dibatalkan otomatis dalam 01:30',
      );
      expect(
        paymentCountdownLabel(now, now, payable: false),
        'Batas waktu pembayaran habis',
      );
    });

    test('label jenis pembayaran Midtrans (jenisBayar)', () {
      expect(paymentTypeLabel('bank_transfer'), 'Virtual Account');
      expect(paymentTypeLabel('echannel'), 'Virtual Account');
      expect(paymentTypeLabel('qris'), 'QRIS');
      expect(paymentTypeLabel('gopay'), 'GoPay');
      expect(paymentTypeLabel('shopeepay'), 'ShopeePay');
      expect(paymentTypeLabel('bca_klikpay'), 'Bca klikpay');
      expect(paymentTypeLabel(null), isNull);
      expect(paymentTypeLabel('  '), isNull);
    });

    test('lencana pembayaran di kartu pesanan', () {
      expect(orderPaymentBadge(order())!.label, 'Menunggu pembayaran');
      expect(orderPaymentBadge(order())!.tone, PaymentBadgeTone.pending);
      expect(
        orderPaymentBadge(order(payStatus: 'gagal'))!.label,
        'Pembayaran gagal',
      );
      expect(
        orderPaymentBadge(
          order(status: 'Dibatalkan', payStatus: 'kedaluwarsa'),
        )!.label,
        'Batas waktu pembayaran habis',
      );
      expect(
        orderPaymentBadge(
          order(
            status: 'Dibatalkan',
            lunas: true,
            payStatus: 'berhasil',
            perluRefund: true,
          ),
        )!.tone,
        PaymentBadgeTone.refund,
      );
      // Tanpa lencana: COD, lunas, dibatalkan biasa
      expect(orderPaymentBadge(order(metode: 'COD', payStatus: null)), isNull);
      expect(orderPaymentBadge(order(payStatus: 'berhasil')), isNull);
      expect(orderPaymentBadge(order(status: 'Dibatalkan')), isNull);
    });

    test('MidtransPaymentSession.fromJson', () {
      final session = MidtransPaymentSession.fromJson({
        'redirectUrl': 'https://app.sandbox.midtrans.com/snap/v4/redirection/x',
        'token': 'tok-1',
        'kedaluwarsaPada': '2026-12-01T04:15:00.000Z',
        'pesanan': _orderJson(metode: 'BCA VA'),
      })!;
      expect(
        session.redirectUrl,
        'https://app.sandbox.midtrans.com/snap/v4/redirection/x',
      );
      expect(session.token, 'tok-1');
      expect(session.kedaluwarsaPada, DateTime.utc(2026, 12, 1, 4, 15));
      expect(session.order!.kode, 'ORD-1001');
      expect(session.order!.metode, 'BCA VA');

      // Token null dan tanpa pesanan tetap diterima
      final minimal = MidtransPaymentSession.fromJson({
        'redirectUrl': 'https://app.midtrans.com/snap/v4/redirection/y',
        'token': null,
        'kedaluwarsaPada': null,
      })!;
      expect(minimal.token, isNull);
      expect(minimal.kedaluwarsaPada, isNull);
      expect(minimal.order, isNull);

      // Tautan tidak valid -> null
      expect(MidtransPaymentSession.fromJson(null), isNull);
      expect(MidtransPaymentSession.fromJson({'redirectUrl': ''}), isNull);
      expect(
        MidtransPaymentSession.fromJson({'redirectUrl': 'javascript:alert(1)'}),
        isNull,
      );
      expect(
        MidtransPaymentSession.fromJson({'redirectUrl': 'bukan tautan'}),
        isNull,
      );
    });
  });

  group('backendPaymentMethod (pilihan aplikasi -> METODE_BAYAR)', () {
    test('semua pilihan di halaman pembayaran terpetakan', () {
      expect(
        backendPaymentMethod('QRIS (GoPay, OVO, ShopeePay, Dana)'),
        'QRIS',
      );
      expect(backendPaymentMethod('QRIS'), 'QRIS');
      expect(backendPaymentMethod('GoPay'), 'GoPay');
      // Nama pilihan lama (halaman dipulihkan setelah refresh)
      expect(backendPaymentMethod('GoPay Auto-deduct'), 'GoPay');
      expect(backendPaymentMethod('BCA Virtual Account'), 'BCA VA');
      expect(backendPaymentMethod('Mandiri Virtual Account'), 'Mandiri VA');
      expect(backendPaymentMethod('BRI Virtual Account'), 'BRI VA');
      expect(backendPaymentMethod('Bayar di Tempat (COD)'), 'COD');
    });

    test('hasil selalu salah satu METODE_BAYAR backend', () {
      for (final method in kBackendPaymentMethods) {
        expect(backendPaymentMethod(method), method);
      }
      expect(kBackendPaymentMethods, [
        'QRIS',
        'GoPay',
        'BCA VA',
        'Mandiri VA',
        'BRI VA',
        'COD',
      ]);
    });

    test('metode tidak dikenal -> null', () {
      expect(backendPaymentMethod('Kartu Kredit'), isNull);
      expect(backendPaymentMethod(''), isNull);
    });

    test('label metode untuk ditampilkan', () {
      expect(paymentMethodLabel('BCA VA'), 'BCA Virtual Account');
      expect(paymentMethodLabel('GoPay'), 'GoPay');
      // Nilai lama yang mungkin masih tersimpan di pesanan
      expect(paymentMethodLabel('GoPay Auto-deduct'), 'GoPay');
      expect(paymentMethodLabel('COD'), 'Bayar di Tempat (COD)');
      expect(paymentMethodLabel(''), '-');
    });
  });

  group('CartItem JSON (kompatibel dengan keranjang lama)', () {
    test('keranjang lama tanpa productId/warungId tetap terbaca', () {
      final item = CartItem.fromJson({
        'id': '1',
        'name': 'Rawon daging',
        'portion': '1 porsi',
        'price': 30000,
        'imageUrl': '',
        'warungName': 'Rawon Bu Sri',
        'quantity': 2,
      });
      expect(item.name, 'Rawon daging');
      expect(item.quantity, 2);
      expect(item.productId, isNull);
      expect(item.warungId, isNull);
      expect(item.isBackendItem, isFalse);
    });

    test('productId/warungId tersimpan dan terbaca kembali', () {
      final item = _cartItem('Rawon daging', productId: 11);
      final withStore = item.copyWith(warungId: 3);
      final json = withStore.toJson();
      expect(json['productId'], 11);
      expect(json['warungId'], 3);
      final restored = CartItem.fromJson(json);
      expect(restored.productId, 11);
      expect(restored.warungId, 3);
      expect(restored.isBackendItem, isTrue);
    });

    test('item demo disimpan dengan format lama (tanpa kunci ID)', () {
      final json = _cartItem('Sego Liwet').toJson();
      expect(json.containsKey('productId'), isFalse);
      expect(json.containsKey('warungId'), isFalse);
    });

    test('ID tidak valid diabaikan', () {
      final item = CartItem.fromJson({
        'name': 'X',
        'productId': 'abc',
        'warungId': -2,
      });
      expect(item.productId, isNull);
      expect(item.warungId, isNull);
      expect(CartItem.fromJson({'name': 'X', 'productId': '15'}).productId, 15);
    });
  });

  group('classifyCart (menu asli / demo / campuran)', () {
    test('kosong', () {
      expect(classifyCart(const []).kind, CartCheckoutKind.empty);
    });

    test('semua menu backend -> server', () {
      final result = classifyCart([
        _cartItem('Rawon', productId: 1),
        _cartItem('Es teh', productId: 2),
      ]);
      expect(result.kind, CartCheckoutKind.server);
      expect(result.demoItemNames, isEmpty);
    });

    test('semua menu contoh -> demo', () {
      final result = classifyCart([_cartItem('Sego Liwet'), _cartItem('Teh')]);
      expect(result.kind, CartCheckoutKind.demo);
      expect(result.demoItemNames, ['Sego Liwet', 'Teh']);
    });

    test('campuran -> mixed, menyebut menu contoh', () {
      final result = classifyCart([
        _cartItem('Rawon', productId: 1),
        _cartItem('Sego Liwet'),
        _cartItem('Sego Liwet'),
      ]);
      expect(result.kind, CartCheckoutKind.mixed);
      expect(result.demoItemNames, ['Sego Liwet']);
    });
  });

  group('isi permintaan pesanan', () {
    test('alamat + patokan, dibersihkan dan maksimal 200 karakter', () {
      expect(
        composeOrderAddress('Jl. Kawi No. 5, Malang', 'Pagar hijau'),
        'Jl. Kawi No. 5, Malang (Patokan: Pagar hijau)',
      );
      expect(
        composeOrderAddress('Jl. Kawi; No. 5 <b>', null),
        'Jl. Kawi, No. 5 b',
      );
      final long = 'Jl. ${'Panjang ' * 30}';
      final composed = composeOrderAddress(long, 'Pagar hijau');
      expect(composed.length, lessThanOrEqualTo(kOrderAddressMaxLength));
      expect(composed.contains('Patokan'), isFalse);
    });

    test('produk sama digabung, koordinat berpasangan & dibulatkan', () {
      final body = buildOrderRequestBody(
        items: const [
          OrderLineRequest(productId: 1, quantity: 2),
          OrderLineRequest(productId: 2, quantity: 1),
          OrderLineRequest(productId: 1, quantity: 1),
          OrderLineRequest(productId: 3, quantity: 0),
        ],
        metode: 'COD',
        alamat: 'Jl. Kawi No. 5',
        catatan: '  ',
        lat: -7.96661234,
        lng: 112.63261234,
      );
      expect(body['items'], [
        {'produkId': 1, 'qty': 3},
        {'produkId': 2, 'qty': 1},
      ]);
      expect(body['metode'], 'COD');
      expect(body['alamat'], 'Jl. Kawi No. 5');
      expect(body.containsKey('catatan'), isFalse);
      expect(body['lat'], -7.966612);
      expect(body['lng'], 112.632612);
    });

    test('koordinat tidak lengkap tidak dikirim', () {
      final body = buildOrderRequestBody(
        items: const [OrderLineRequest(productId: 1, quantity: 1)],
        metode: 'QRIS',
        alamat: 'Jl. Kawi No. 5',
        lat: -7.9,
      );
      expect(body.containsKey('lat'), isFalse);
      expect(body.containsKey('lng'), isFalse);
    });
  });
}
