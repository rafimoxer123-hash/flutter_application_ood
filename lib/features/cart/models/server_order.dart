/// ============================================================================
/// Model pesanan dari backend (GET/POST /api/buyer/orders) beserta aturan
/// murni untuk menampilkannya: status, langkah timeline, kurir, pembayaran.
///
/// Semua fungsi di sini tanpa jaringan/penyimpanan agar mudah diuji
/// (lihat test/order_api_mapping_test.dart). Kunci JSON sama dengan DTO
/// backend (PesananPembeliDto, PembayaranDto, PengirimanDto), sehingga
/// toJson() -> fromJson() menghasilkan data yang sama (dipakai untuk
/// memulihkan halaman setelah browser di-refresh).
/// ============================================================================
library;

/// Status pesanan di backend (kolom pesanan.status).
abstract final class ServerOrderStatus {
  static const baru = 'Baru';
  static const diproses = 'Diproses';
  static const selesai = 'Selesai';
  static const dibatalkan = 'Dibatalkan';
}

/// Tahap ringkas pengiriman kurir (PengirimanDto.tahap).
abstract final class CourierStage {
  static const mencari = 'mencari';
  static const menjemput = 'menjemput';
  static const mengantar = 'mengantar';
  static const selesai = 'selesai';
  static const gagal = 'gagal';
}

/// Status tagihan (PembayaranDto.status).
abstract final class PaymentStatus {
  static const menunggu = 'menunggu';
  static const berhasil = 'berhasil';
  static const gagal = 'gagal';
  static const kedaluwarsa = 'kedaluwarsa';
}

/// Alasan dana dikembalikan admin pasar (PembayaranDto.alasanRefund). Baca
/// lewat [refundReasonOf], yang juga menangani server lama tanpa kolom ini.
abstract final class RefundReason {
  /// Pembayaran masuk setelah pesanan dibatalkan
  static const setelahBatal = 'setelah_batal';

  /// Pembayaran kedua untuk pesanan yang tidak dibatalkan (pesanan tetap
  /// lunas dan diproses seperti biasa)
  static const pembayaranGanda = 'pembayaran_ganda';
}

// Pembaca nilai JSON yang toleran ------------------------------------------

String _text(Object? value, [String fallback = '']) {
  if (value is String) return value.trim();
  if (value is num) return value.toString();
  return fallback;
}

String? _textOrNull(Object? value) {
  final text = _text(value);
  return text.isEmpty ? null : text;
}

int _int(Object? value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  if (value is String) {
    final trimmed = value.trim();
    return int.tryParse(trimmed) ??
        double.tryParse(trimmed)?.toInt() ??
        fallback;
  }
  return fallback;
}

int? _intOrNull(Object? value) {
  final number = value is num
      ? value
      : (value is String ? num.tryParse(value.trim()) : null);
  if (number == null || !number.isFinite) return null;
  return number.toInt();
}

double? _double(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

bool _bool(Object? value) =>
    value == true || value == 1 || value == '1' || value == 'true';

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value.trim()) : null;

Map<String, dynamic>? _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;

// Kurir ----------------------------------------------------------------------

/// Data driver kurir (null sampai kurir ditemukan).
class CourierDriver {
  final String? nama;
  final String? telepon;
  final String? plat;
  final String? foto;

  const CourierDriver({this.nama, this.telepon, this.plat, this.foto});

  bool get isEmpty =>
      nama == null && telepon == null && plat == null && foto == null;

  static CourierDriver? fromJson(Object? json) {
    final map = _map(json);
    if (map == null) return null;
    final driver = CourierDriver(
      nama: _textOrNull(map['nama']),
      telepon: _textOrNull(map['telepon']),
      plat: _textOrNull(map['plat']),
      foto: _textOrNull(map['foto']),
    );
    return driver.isEmpty ? null : driver;
  }

  Map<String, dynamic> toJson() => {
    'nama': nama,
    'telepon': telepon,
    'plat': plat,
    'foto': foto,
  };
}

/// Satu perubahan status kurir (urut dari yang paling lama).
class CourierHistoryEntry {
  final String status;
  final String statusLabel;
  final DateTime? waktu;

  const CourierHistoryEntry({
    required this.status,
    required this.statusLabel,
    this.waktu,
  });

  static CourierHistoryEntry? fromJson(Object? json) {
    final map = _map(json);
    if (map == null) return null;
    final status = _text(map['status']);
    if (status.isEmpty) return null;
    return CourierHistoryEntry(
      status: status,
      statusLabel: _text(map['statusLabel'], status),
      waktu: _date(map['waktu']),
    );
  }

  Map<String, dynamic> toJson() => {
    'status': status,
    'statusLabel': statusLabel,
    'waktu': waktu?.toIso8601String(),
  };
}

/// Pengiriman kurir terbaru pesanan (PengirimanDto): GoSend/GrabExpress.
class CourierInfo {
  final int id;

  /// "gojek" atau "grab"
  final String kurir;
  final String layanan;

  /// Mis. "GoSend Instant", "GrabExpress Same Day"
  final String namaLayanan;

  /// Status mentah Biteship (confirmed, allocated, picking_up, ...)
  final String status;
  final String statusLabel;

  /// mencari | menjemput | mengantar | selesai | gagal
  final String tahap;
  final bool aktif;
  final bool bisaDibatalkan;
  final int harga;
  final String? nomorResi;
  final String? linkLacak;
  final CourierDriver? driver;
  final List<CourierHistoryEntry> riwayat;

  /// true bila pengiriman hanya simulasi (server tanpa kunci Biteship)
  final bool simulasi;
  final DateTime? dibuatPada;
  final DateTime? diperbaruiPada;

  const CourierInfo({
    required this.id,
    required this.kurir,
    required this.layanan,
    required this.namaLayanan,
    required this.status,
    required this.statusLabel,
    required this.tahap,
    required this.aktif,
    this.bisaDibatalkan = false,
    this.harga = 0,
    this.nomorResi,
    this.linkLacak,
    this.driver,
    this.riwayat = const [],
    this.simulasi = false,
    this.dibuatPada,
    this.diperbaruiPada,
  });

  bool get isGojek => kurir == 'gojek';
  bool get isGrab => kurir == 'grab';

  static CourierInfo? fromJson(Object? json) {
    final map = _map(json);
    if (map == null) return null;
    final status = _text(map['status']);
    final kurir = _text(map['kurir']).toLowerCase();
    final riwayat = map['riwayat'];
    return CourierInfo(
      id: _int(map['id']),
      kurir: kurir,
      layanan: _text(map['layanan']),
      namaLayanan: _text(
        map['namaLayanan'],
        kurir == 'grab' ? 'GrabExpress' : 'GoSend',
      ),
      status: status,
      statusLabel: _text(map['statusLabel'], status),
      tahap: _text(map['tahap'], CourierStage.mencari),
      aktif: _bool(map['aktif']),
      bisaDibatalkan: _bool(map['bisaDibatalkan']),
      harga: _int(map['harga']),
      nomorResi: _textOrNull(map['nomorResi']),
      linkLacak: _textOrNull(map['linkLacak']),
      driver: CourierDriver.fromJson(map['driver']),
      riwayat: riwayat is List
          ? riwayat
                .map(CourierHistoryEntry.fromJson)
                .whereType<CourierHistoryEntry>()
                .toList(growable: false)
          : const [],
      simulasi: _bool(map['simulasi']),
      dibuatPada: _date(map['dibuatPada']),
      diperbaruiPada: _date(map['diperbaruiPada']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'kurir': kurir,
    'layanan': layanan,
    'namaLayanan': namaLayanan,
    'status': status,
    'statusLabel': statusLabel,
    'tahap': tahap,
    'aktif': aktif,
    'bisaDibatalkan': bisaDibatalkan,
    'harga': harga,
    'nomorResi': nomorResi,
    'linkLacak': linkLacak,
    'driver': driver?.toJson(),
    'riwayat': riwayat.map((entry) => entry.toJson()).toList(),
    'simulasi': simulasi,
    'dibuatPada': dibuatPada?.toIso8601String(),
    'diperbaruiPada': diperbaruiPada?.toIso8601String(),
  };
}

// Pembayaran -----------------------------------------------------------------

/// Tagihan pesanan (PembayaranDto).
class ServerPayment {
  final String metode;
  final int jumlah;

  /// menunggu | berhasil | gagal | kedaluwarsa
  final String status;

  /// "manual" sampai terhubung ke gateway, "midtrans" setelah Snap dibuat
  final String penyedia;

  /// Untuk Midtrans: tautan halaman pembayaran (redirect URL Snap). Server
  /// hanya mengisinya selama tagihan menunggu dan batas waktunya belum lewat.
  final String? kodeBayar;

  /// Batas waktu pembayaran menurut server; null untuk COD dan pesanan lama.
  /// Dipakai untuk menampilkan jamnya ("sebelum 14:35"); hitung mundur dan
  /// pengecekan di perangkat memakai [countdownDeadline].
  final DateTime? kedaluwarsaPada;

  /// Batas waktu menurut jam perangkat: saat respons diterima + `sisaDetik`
  /// dari server, jadi tidak terpengaruh jam perangkat yang salah. null bila
  /// server tidak mengirim `sisaDetik` (server lama atau tanpa batas waktu).
  final DateTime? batasLokal;
  final DateTime? dibayarPada;

  /// payment_type Midtrans setelah diketahui (bank_transfer, echannel, qris,
  /// gopay, ...).
  final String? jenisBayar;

  /// Penilaian server: pesanan non-COD berstatus Baru yang tagihannya
  /// menunggu/gagal, batas waktunya belum lewat, dan masih ada halaman
  /// pembayaran yang bisa dibuka lagi atau sisa waktunya minimal 2 menit
  /// untuk sesi baru ([kMinNewPaymentSession]). null bila server belum
  /// mengirim kolom ini (lihat [canStartPayment]).
  final bool? bisaDibayar;

  /// true bila dana perlu dikembalikan admin pasar: uang masuk setelah
  /// pesanan dibatalkan, atau pembayaran ganda (lihat [refundReasonOf]).
  final bool perluRefund;

  /// Nilai mentah `alasanRefund` dari server ([RefundReason]); null bila tidak
  /// dikirim. Baca lewat [refundReasonOf].
  final String? alasanRefund;

  const ServerPayment({
    required this.metode,
    required this.jumlah,
    required this.status,
    required this.penyedia,
    this.kodeBayar,
    this.kedaluwarsaPada,
    this.batasLokal,
    this.dibayarPada,
    this.jenisBayar,
    this.bisaDibayar,
    this.perluRefund = false,
    this.alasanRefund,
  });

  /// Batas waktu untuk hitung mundur dan pengecekan di perangkat:
  /// [batasLokal] bila ada, selain itu [kedaluwarsaPada].
  DateTime? get countdownDeadline => batasLokal ?? kedaluwarsaPada;

  /// Tautan halaman pembayaran Midtrans yang tersimpan di server, bila ada.
  String? get paymentUrl {
    final code = kodeBayar;
    if (penyedia != 'midtrans' || code == null) return null;
    final uri = Uri.tryParse(code);
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      return null;
    }
    return code;
  }

  /// [now]: saat respons diterima (bawaan: sekarang), untuk menghitung
  /// [batasLokal] dari `sisaDetik`.
  static ServerPayment? fromJson(Object? json, {DateTime? now}) {
    final map = _map(json);
    if (map == null) return null;
    return ServerPayment(
      metode: _text(map['metode']),
      jumlah: _int(map['jumlah']),
      status: _text(map['status'], PaymentStatus.menunggu),
      penyedia: _text(map['penyedia'], 'manual'),
      kodeBayar: _textOrNull(map['kodeBayar']),
      kedaluwarsaPada: _date(map['kedaluwarsaPada']),
      batasLokal: _localDeadline(map, now),
      dibayarPada: _date(map['dibayarPada']),
      jenisBayar: _textOrNull(map['jenisBayar']),
      // Kolom tidak dikirim (server lama) dibedakan dari false
      bisaDibayar: map['bisaDibayar'] == null
          ? null
          : _bool(map['bisaDibayar']),
      perluRefund: _bool(map['perluRefund']),
      alasanRefund: _textOrNull(map['alasanRefund']),
    );
  }

  // `sisaDetik` (segar dari server) lebih diutamakan daripada `batasLokal`
  // tersimpan (hasil toJson sebelumnya); tanpa keduanya null, jadi
  // [countdownDeadline] memakai kedaluwarsaPada.
  static DateTime? _localDeadline(Map<String, dynamic> map, DateTime? now) {
    final seconds = _intOrNull(map['sisaDetik']);
    if (seconds != null) {
      return (now ?? DateTime.now()).toUtc().add(
        Duration(seconds: seconds < 0 ? 0 : seconds),
      );
    }
    return _date(map['batasLokal'])?.toUtc();
  }

  Map<String, dynamic> toJson() => {
    'metode': metode,
    'jumlah': jumlah,
    'status': status,
    'penyedia': penyedia,
    'kodeBayar': kodeBayar,
    'kedaluwarsaPada': kedaluwarsaPada?.toIso8601String(),
    // `sisaDetik` sengaja tidak disimpan: nilainya hanya benar saat respons
    // diterima. Yang disimpan batas versi jam perangkat yang sudah dihitung.
    'batasLokal': batasLokal?.toUtc().toIso8601String(),
    'dibayarPada': dibayarPada?.toIso8601String(),
    'jenisBayar': jenisBayar,
    'bisaDibayar': bisaDibayar,
    'perluRefund': perluRefund,
    'alasanRefund': alasanRefund,
  };
}

// Pesanan --------------------------------------------------------------------

/// Satu baris menu pada pesanan server (harga per porsi saat dipesan).
class ServerOrderLine {
  final String nama;
  final int qty;
  final int harga;

  const ServerOrderLine({
    required this.nama,
    required this.qty,
    required this.harga,
  });

  int get subtotal => qty * harga;

  static ServerOrderLine? fromJson(Object? json) {
    final map = _map(json);
    if (map == null) return null;
    final nama = _text(map['nama']);
    if (nama.isEmpty) return null;
    return ServerOrderLine(
      nama: nama,
      qty: _int(map['qty'], 1),
      harga: _int(map['harga']),
    );
  }

  Map<String, dynamic> toJson() => {'nama': nama, 'qty': qty, 'harga': harga};
}

/// Pesanan milik pembeli (PesananPembeliDto + `pengiriman` dari endpoint detail).
class ServerOrder {
  final String kode;
  final int tokoId;
  final String tokoNama;

  /// Baru | Diproses | Selesai | Dibatalkan
  final String status;

  /// Salah satu METODE_BAYAR backend (QRIS, GoPay, BCA VA, ...). Pesanan lama
  /// bisa bernilai "GoPay Auto-deduct" (dibaca sama dengan GoPay).
  final String metode;
  final bool lunas;

  /// true bila pembeli masih boleh membatalkan pesanan ini (status Baru dan
  /// belum dibayar, termasuk COD).
  final bool bisaDibatalkan;

  /// Subtotal menu (dihitung server)
  final int total;
  final int ongkir;

  /// total + ongkir: yang harus dibayar pembeli
  final int totalBayar;
  final String? alamat;
  final double? alamatLat;
  final double? alamatLng;
  final String? catatan;
  final DateTime dibuatPada;
  final List<ServerOrderLine> items;
  final ServerPayment? pembayaran;

  /// Kurir terbaru; null bila belum pernah dipanggil (atau belum diketahui,
  /// lihat [courierKnown]).
  final CourierInfo? pengiriman;

  /// true bila data berasal dari endpoint detail (yang menyertakan
  /// `pengiriman`). Daftar pesanan tidak menyertakannya, jadi info kurir
  /// lama dipertahankan saat daftar dimuat ulang.
  final bool courierKnown;

  const ServerOrder({
    required this.kode,
    required this.tokoId,
    required this.tokoNama,
    required this.status,
    required this.metode,
    required this.lunas,
    required this.total,
    required this.ongkir,
    required this.totalBayar,
    required this.dibuatPada,
    this.bisaDibatalkan = false,
    this.alamat,
    this.alamatLat,
    this.alamatLng,
    this.catatan,
    this.items = const [],
    this.pembayaran,
    this.pengiriman,
    this.courierKnown = false,
  });

  bool get isCashOnDelivery => isCashOnDeliveryMethod(metode);
  bool get isCancelled => status == ServerOrderStatus.dibatalkan;
  bool get isCompleted => status == ServerOrderStatus.selesai;

  /// Masih berjalan: Baru/Diproses, atau kurirnya masih aktif.
  bool get isActive => isServerOrderActive(status, pengiriman);

  int get totalQuantity => items.fold(0, (sum, line) => sum + line.qty);

  /// Membaca DTO pesanan. Mengembalikan null bila data bukan objek atau tidak
  /// memiliki kode pesanan. [now]: saat respons diterima (bawaan: sekarang),
  /// lihat [ServerPayment.batasLokal].
  static ServerOrder? fromJson(Object? json, {DateTime? now}) {
    final map = _map(json);
    if (map == null) return null;
    final kode = _text(map['kode']);
    if (kode.isEmpty) return null;

    final toko = _map(map['toko']);
    final total = _int(map['total']);
    final ongkir = _int(map['ongkir']);
    final rawItems = map['items'];
    final lat = _double(map['alamatLat']);
    final lng = _double(map['alamatLng']);
    final hasPoint = lat != null && lng != null;

    return ServerOrder(
      kode: kode,
      tokoId: _int(toko?['id']),
      tokoNama: _text(toko?['nama'], 'Warung'),
      status: _text(map['status'], ServerOrderStatus.baru),
      metode: _text(map['metode']),
      lunas: _bool(map['lunas']),
      total: total,
      ongkir: ongkir,
      totalBayar: _int(map['totalBayar'], total + ongkir),
      bisaDibatalkan: _bool(map['bisaDibatalkan']),
      alamat: _textOrNull(map['alamat']),
      alamatLat: hasPoint ? lat : null,
      alamatLng: hasPoint ? lng : null,
      catatan: _textOrNull(map['catatan']),
      dibuatPada: _date(map['dibuatPada']) ?? DateTime.now(),
      items: rawItems is List
          ? rawItems
                .map(ServerOrderLine.fromJson)
                .whereType<ServerOrderLine>()
                .toList(growable: false)
          : const [],
      pembayaran: ServerPayment.fromJson(map['pembayaran'], now: now),
      pengiriman: CourierInfo.fromJson(map['pengiriman']),
      courierKnown: map.containsKey('pengiriman'),
    );
  }

  Map<String, dynamic> toJson() => {
    'kode': kode,
    'toko': {'id': tokoId, 'nama': tokoNama},
    'status': status,
    'metode': metode,
    'lunas': lunas,
    'total': total,
    'ongkir': ongkir,
    'totalBayar': totalBayar,
    'bisaDibatalkan': bisaDibatalkan,
    'alamat': alamat,
    'alamatLat': alamatLat,
    'alamatLng': alamatLng,
    'catatan': catatan,
    'dibuatPada': dibuatPada.toUtc().toIso8601String(),
    'items': items.map((line) => line.toJson()).toList(),
    'pembayaran': pembayaran?.toJson(),
    if (courierKnown) 'pengiriman': pengiriman?.toJson(),
  };

  /// Salinan dengan info kurir dari [previous] bila data ini (dari daftar
  /// pesanan) belum memuat info kurir.
  ServerOrder withCourierFrom(ServerOrder? previous) {
    if (courierKnown || previous == null || !previous.courierKnown) {
      return this;
    }
    return ServerOrder(
      kode: kode,
      tokoId: tokoId,
      tokoNama: tokoNama,
      status: status,
      metode: metode,
      lunas: lunas,
      total: total,
      ongkir: ongkir,
      totalBayar: totalBayar,
      dibuatPada: dibuatPada,
      bisaDibatalkan: bisaDibatalkan,
      alamat: alamat,
      alamatLat: alamatLat,
      alamatLng: alamatLng,
      catatan: catatan,
      items: items,
      pembayaran: pembayaran,
      pengiriman: previous.pengiriman,
      courierKnown: true,
    );
  }
}

// Aturan tampilan ------------------------------------------------------------

/// Langkah timeline untuk pesanan yang dibatalkan (tanpa progres).
const int kTimelineCancelled = -1;

/// Langkah pada timeline 5 langkah di Detail Pesanan:
/// 0 Menunggu toko, 1 Diterima toko, 2 Disiapkan, 3 Diantar, 4 Selesai.
///
/// - Dibatalkan -> [kTimelineCancelled]
/// - Selesai, atau kurir sudah mengantar sampai tujuan -> 4
/// - kurir sedang mengantar -> 3
/// - Baru -> 0
/// - Diproses (tanpa kurir, kurir mencari/menjemput, atau kurir gagal) -> 2
int orderTimelineStep(String status, CourierInfo? courier) {
  if (status == ServerOrderStatus.dibatalkan) return kTimelineCancelled;
  if (status == ServerOrderStatus.selesai) return 4;
  final tahap = courier?.tahap;
  if (tahap == CourierStage.selesai) return 4;
  if (tahap == CourierStage.mengantar) return 3;
  if (status == ServerOrderStatus.baru) return 0;
  if (status == ServerOrderStatus.diproses) return 2;
  return 0;
}

/// Pesanan masih berjalan: status Baru/Diproses, atau kurir masih aktif.
bool isServerOrderActive(String status, CourierInfo? courier) {
  if (status == ServerOrderStatus.baru ||
      status == ServerOrderStatus.diproses) {
    return true;
  }
  return courier?.aktif ?? false;
}

/// Indeks langkah kurir untuk 4 langkah mini (Mencari kurir, Menjemput di
/// lapak, Mengantar, Terkirim); -1 bila pengiriman gagal/dibatalkan.
int courierStepIndex(String tahap) => switch (tahap) {
  CourierStage.mencari => 0,
  CourierStage.menjemput => 1,
  CourierStage.mengantar => 2,
  CourierStage.selesai => 3,
  _ => -1,
};

/// Status pesanan online berstatus Baru yang belum dibayar: warung belum bisa
/// mengonfirmasinya, jadi yang ditampilkan status pembayarannya. null untuk
/// COD, pesanan yang sudah lunas, dan status selain Baru.
String? _unpaidNewOrderLabel(ServerOrder order) {
  if (order.status != ServerOrderStatus.baru || order.isCashOnDelivery) {
    return null;
  }
  return switch (paymentStateOf(order)) {
    OrderPaymentState.waiting => 'Menunggu pembayaran',
    OrderPaymentState.failed => 'Pembayaran gagal',
    OrderPaymentState.expired => 'Batas waktu pembayaran habis',
    OrderPaymentState.paid || OrderPaymentState.cashOnDelivery => null,
  };
}

/// Teks status pesanan untuk pembeli.
String serverOrderStatusLabel(ServerOrder order) {
  switch (order.status) {
    case ServerOrderStatus.dibatalkan:
      return 'Pesanan dibatalkan';
    case ServerOrderStatus.selesai:
      return 'Pesanan selesai';
    case ServerOrderStatus.baru:
      return _unpaidNewOrderLabel(order) ?? 'Menunggu konfirmasi warung';
    case ServerOrderStatus.diproses:
      final courier = order.pengiriman;
      if (courier != null && courier.aktif) return courier.statusLabel;
      if (courier?.tahap == CourierStage.selesai) return 'Terkirim ke pembeli';
      return 'Sedang disiapkan warung';
  }
  return order.status;
}

/// Label langkah pertama timeline Detail Pesanan: "Menunggu toko", atau
/// status pembayarannya bila pesanan online berstatus Baru belum dibayar
/// (sama dengan [serverOrderStatusLabel]).
String orderTimelineFirstStep(ServerOrder order) =>
    _unpaidNewOrderLabel(order) ?? 'Menunggu toko';

/// true bila metode backend adalah bayar di tempat.
bool isCashOnDeliveryMethod(String backendMethod) => backendMethod == 'COD';

/// Label metode pembayaran backend untuk ditampilkan. Nilai lama
/// "GoPay Auto-deduct" ditampilkan sebagai GoPay.
String paymentMethodLabel(String backendMethod) => switch (backendMethod) {
  'QRIS' => 'QRIS',
  'GoPay' || 'GoPay Auto-deduct' => 'GoPay',
  'BCA VA' => 'BCA Virtual Account',
  'Mandiri VA' => 'Mandiri Virtual Account',
  'BRI VA' => 'BRI Virtual Account',
  'COD' => 'Bayar di Tempat (COD)',
  _ => backendMethod.isEmpty ? '-' : backendMethod,
};

/// Keadaan pembayaran sebuah pesanan server.
enum OrderPaymentState {
  /// Bayar tunai saat pesanan tiba (belum lunas)
  cashOnDelivery,

  /// Sudah lunas
  paid,

  /// Menunggu pembayaran online
  waiting,

  /// Pembayaran online gagal/dibatalkan
  failed,

  /// Batas waktu pembayaran online habis
  expired,
}

OrderPaymentState paymentStateOf(ServerOrder order) {
  final payment = order.pembayaran;
  if (order.lunas || payment?.status == PaymentStatus.berhasil) {
    return OrderPaymentState.paid;
  }
  if (order.isCashOnDelivery) return OrderPaymentState.cashOnDelivery;
  if (payment?.status == PaymentStatus.gagal) return OrderPaymentState.failed;
  if (payment?.status == PaymentStatus.kedaluwarsa) {
    return OrderPaymentState.expired;
  }
  return OrderPaymentState.waiting;
}

/// true bila pesanan dibatalkan sebelum dibayar (pembeli/warung membatalkan;
/// server menandai tagihannya gagal, termasuk tagihan COD). Tagihannya tidak
/// berlaku lagi. Pesanan yang batas bayarnya habis tidak termasuk: labelnya
/// tetap "Batas waktu pembayaran habis".
bool isCancelledUnpaid(ServerOrder order) {
  if (!order.isCancelled) return false;
  final state = paymentStateOf(order);
  return state != OrderPaymentState.paid && state != OrderPaymentState.expired;
}

String paymentStatusLabel(ServerOrder order) {
  // Bukan "Pembayaran gagal"/"Bayar tunai saat pesanan tiba" di bawah
  // "Pesanan dibatalkan"
  if (isCancelledUnpaid(order)) {
    return order.isCashOnDelivery ? 'Tidak ditagih' : 'Tidak dibayar';
  }
  return switch (paymentStateOf(order)) {
    OrderPaymentState.paid => 'Lunas',
    OrderPaymentState.cashOnDelivery => 'Bayar tunai saat pesanan tiba',
    OrderPaymentState.waiting => 'Menunggu pembayaran',
    OrderPaymentState.failed => 'Pembayaran gagal',
    OrderPaymentState.expired => 'Batas waktu pembayaran habis',
  };
}

/// true bila hitung mundur batas bayar di perangkat sudah mencapai nol.
/// Memakai [ServerPayment.countdownDeadline] (dari `sisaDetik` server bila
/// ada), jadi jam perangkat yang salah tidak membuatnya cepat habis.
bool isPaymentDeadlinePassed(ServerOrder order, {DateTime? now}) {
  final deadline = order.pembayaran?.countdownDeadline;
  if (deadline == null) return false;
  return !(now ?? DateTime.now()).isBefore(deadline);
}

/// true bila pesanan online belum dibayar dan belum dibatalkan: tagihannya
/// menunggu atau gagal (gagal masih bisa dibayar ulang selama batas waktu).
bool isAwaitingOnlinePayment(ServerOrder order) {
  if (order.isCancelled || order.isCashOnDelivery) return false;
  final state = paymentStateOf(order);
  return state == OrderPaymentState.waiting ||
      state == OrderPaymentState.failed;
}

/// true bila hitung mundur di perangkat sudah nol tetapi menurut data
/// terakhir pesanan online ini belum dibayar dan belum dibatalkan. Server
/// akan membatalkannya (saat pesanan dibaca setelah batasnya, atau oleh
/// pemeriksaan berkala), jadi statusnya perlu dicek lagi sampai dibatalkan,
/// termasuk pembayaran gagal yang biasanya tidak dipantau.
bool isAwaitingAutoCancel(ServerOrder order, {DateTime? now}) =>
    isAwaitingOnlinePayment(order) && isPaymentDeadlinePassed(order, now: now);

/// Sisa waktu minimal agar server mau membuat sesi pembayaran Midtrans BARU
/// (expiry Snap minimal 2 menit penuh). Di bawahnya POST
/// .../payment/midtrans menjawab 409 "Batas waktu pembayaran hampir habis…"
/// dan `bisaDibayar` bernilai false; halaman pembayaran yang masih berjalan
/// tetap bisa dibuka lagi.
const Duration kMinNewPaymentSession = Duration(minutes: 2);

/// Saat (jam perangkat) server mulai menolak membuat sesi pembayaran baru
/// untuk pesanan ini: [kMinNewPaymentSession] sebelum batas bayar. null bila
/// aturan ini tidak berlaku: pesanan tidak menunggu pembayaran online, masih
/// ada halaman pembayaran yang bisa dibuka lagi ([ServerPayment.paymentUrl]
/// yang tidak ditolak server lewat `bisaDibayar` false), atau server tidak
/// mengirim `sisaDetik` (server lama yang juga belum punya aturan ini, atau
/// pesanan tanpa batas waktu). Hanya memakai [ServerPayment.batasLokal], jadi
/// jam perangkat yang meleset tidak berpengaruh.
///
/// Sejalan dengan `bisaDibayar` server: jawaban yang menolak karena sisa
/// waktunya kurang dari 2 menit membawa `sisaDetik` di bawah 120, jadi batas
/// ini sudah lewat saat jawaban itu diterima; jawaban yang mengizinkan sesi
/// baru membawa `sisaDetik` minimal 120, jadi batas ini belum lewat saat
/// jawaban itu diterima.
DateTime? newPaymentCutoff(ServerOrder order) {
  final payment = order.pembayaran;
  final deadline = payment?.batasLokal;
  if (payment == null || deadline == null || !isAwaitingOnlinePayment(order)) {
    return null;
  }
  // Halaman pembayaran yang masih bisa dibuka lagi berlaku sampai batas
  // waktunya. Bila server tidak lagi mengizinkannya (mis. halaman Snap-nya
  // sudah berakhir), aturan 2 menit berlaku seperti tanpa halaman.
  if (payment.paymentUrl != null && payment.bisaDibayar != false) return null;
  return deadline.subtract(kMinNewPaymentSession);
}

/// true bila server pasti menolak membuka pembayaran (409 "hampir habis"):
/// perlu sesi pembayaran baru (pembayaran gagal, belum ada halaman
/// pembayaran, atau halamannya tidak lagi diizinkan server) padahal sisa
/// waktunya kurang dari [kMinNewPaymentSession]. Pesanan menunggu dibatalkan
/// otomatis saat batas waktunya habis.
bool isTooLateForNewPayment(ServerOrder order, {DateTime? now}) {
  final cutoff = newPaymentCutoff(order);
  return cutoff != null && (now ?? DateTime.now()).isAfter(cutoff);
}

/// true bila pembeli boleh membuka (atau membuat ulang) halaman pembayaran
/// Midtrans ("Bayar sekarang"/"Bayar ulang"). Mengikuti `bisaDibayar` dari
/// server, kecuali:
/// - server pasti menolak membuat sesi baru karena sisa waktunya kurang dari
///   2 menit ([isTooLateForNewPayment]);
/// - hitung mundur dari `sisaDetik` server ([ServerPayment.batasLokal]) sudah
///   nol: batas server paling lambat sekitar 1 detik lagi (`sisaDetik`
///   dibulatkan ke bawah), dan halaman Snap tidak pernah berlaku melewati
///   batas itu, jadi tombol bayar tidak berguna lagi.
/// Server lama tanpa `sisaDetik` (batas hanya dari kedaluwarsaPada, jam
/// perangkat bisa meleset) tetap mengikuti `bisaDibayar` setelah nol. Bila
/// server belum mengirim `bisaDibayar`, pakai aturan lama: belum dibatalkan
/// dan masih menunggu pembayaran.
bool canStartPayment(ServerOrder order, {DateTime? now}) {
  if (order.isCashOnDelivery) return false;
  final payment = order.pembayaran;
  final allowed = payment?.bisaDibayar;
  if (allowed == null) {
    return !order.isCancelled &&
        paymentStateOf(order) == OrderPaymentState.waiting;
  }
  if (!allowed) return false;
  if (payment!.batasLokal != null && isPaymentDeadlinePassed(order, now: now)) {
    return false;
  }
  return !isTooLateForNewPayment(order, now: now);
}

/// true bila pembayaran gagal dan pembeli masih boleh mencoba lagi.
bool canRetryPayment(ServerOrder order, {DateTime? now}) =>
    paymentStateOf(order) == OrderPaymentState.failed &&
    canStartPayment(order, now: now);

/// true bila hitung mundur di perangkat sudah nol DAN pembayaran tidak bisa
/// dibuka lagi ([canStartPayment]): saat itu pembeli diberi tahu bahwa batas
/// waktunya habis dan pesanan akan dibatalkan otomatis. Dengan `sisaDetik`
/// dari server, ini selalu berlaku saat hitung mundur nol (juga bila halaman
/// pembayarannya masih tersimpan); server lama mengikuti `bisaDibayar`.
bool isPaymentDeadlineOver(ServerOrder order, {DateTime? now}) =>
    isPaymentDeadlinePassed(order, now: now) &&
    !canStartPayment(order, now: now);

/// Saat-saat tampilan pembayaran pesanan ini berubah dengan sendirinya, tanpa
/// data baru dari server: tombol bayar hilang saat [newPaymentCutoff] tiba
/// dan saat hitung mundurnya nol ([ServerPayment.countdownDeadline]).
/// Kosong bila pesanan tidak menunggu pembayaran online.
List<DateTime> paymentUiChangeTimes(ServerOrder order) {
  if (!isAwaitingOnlinePayment(order)) return const [];
  return [?newPaymentCutoff(order), ?order.pembayaran?.countdownDeadline];
}

/// Alasan dana pesanan ini dikembalikan admin pasar ([RefundReason]); null
/// bila tidak ada yang perlu dikembalikan. Server lama yang belum mengirim
/// `alasanRefund`: pesanan Dibatalkan -> setelah batal, selain itu
/// pembayaran ganda.
String? refundReasonOf(ServerOrder order) {
  final payment = order.pembayaran;
  if (payment == null || !payment.perluRefund) return null;
  return switch (payment.alasanRefund) {
    RefundReason.setelahBatal => RefundReason.setelahBatal,
    RefundReason.pembayaranGanda => RefundReason.pembayaranGanda,
    _ =>
      order.isCancelled
          ? RefundReason.setelahBatal
          : RefundReason.pembayaranGanda,
  };
}

/// true selama status pembayaran online perlu dipantau (polling): pesanan
/// non-COD yang belum dibatalkan, belum lunas, dan tagihannya menunggu.
bool shouldPollPayment(ServerOrder order) =>
    !order.isCancelled &&
    !order.isCashOnDelivery &&
    paymentStateOf(order) == OrderPaymentState.waiting;

/// Jeda polling cepat selama [kPaymentPollFastWindow] pertama.
const Duration kPaymentPollFast = Duration(seconds: 5);

/// Jeda polling setelah jendela cepat lewat.
const Duration kPaymentPollSlow = Duration(seconds: 15);

/// Lama polling cepat sejak halaman/jendela pembayaran dibuka.
const Duration kPaymentPollFastWindow = Duration(minutes: 3);

/// Jeda polling berikutnya, [elapsed] dihitung sejak halaman dibuka atau
/// jendela pembayaran terakhir dibuka.
Duration paymentPollInterval(Duration elapsed) =>
    elapsed < kPaymentPollFastWindow ? kPaymentPollFast : kPaymentPollSlow;

/// Jeda pengecekan otomatis setelah server menjawab 429 (batas permintaan
/// per pembeli terlampaui). Pengecekan yang diminta pembeli tetap dikirim.
const Duration kPaymentPollRateLimitBackoff = Duration(seconds: 60);

/// Jeda pengecekan setelah hitung mundur di perangkat mencapai nol.
/// `sisaDetik` dibulatkan ke bawah, jadi nol di perangkat bisa datang hingga
/// sekitar 1 detik sebelum batas menurut server. Dicek 2 detik kemudian agar
/// permintaannya tiba setelah batas itu: server membatalkan pesanan yang
/// lewat batas saat pesanan dibaca.
const Duration kPaymentExpiryCheckDelay = Duration(seconds: 2);

/// Jeda sebelum pengecekan otomatis berikutnya: [delay], atau lebih lama bila
/// server masih membatasi permintaan sampai [rateLimitedUntil].
Duration nextPollDelay(
  Duration delay, {
  DateTime? rateLimitedUntil,
  DateTime? now,
}) {
  if (rateLimitedUntil == null) return delay;
  final wait = rateLimitedUntil.difference(now ?? DateTime.now());
  return wait > delay ? wait : delay;
}

/// Sisa waktu bayar: "54:12" bila kurang dari satu jam, selain itu
/// "1 jam 3 menit" (atau "2 jam"). Detik dibulatkan ke atas agar angka 00:00
/// baru tampil saat waktunya benar-benar habis.
String formatPaymentRemaining(Duration remaining) {
  final totalSeconds = remaining <= Duration.zero
      ? 0
      : (remaining.inMilliseconds / 1000).ceil();
  if (totalSeconds < 3600) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  return minutes == 0 ? '$hours jam' : '$hours jam $minutes menit';
}

/// Teks hitung mundur: "Bayar dalam 54:12", atau "Batas waktu pembayaran
/// habis" bila [deadline] sudah lewat. [payable] false: pesanan sudah tidak
/// bisa dibayar lagi walaupun waktunya belum habis (sisa waktu kurang dari
/// 2 menit, lihat [isTooLateForNewPayment]), jadi tanpa ajakan membayar:
/// "Dibatalkan otomatis dalam 01:30".
String paymentCountdownLabel(
  DateTime deadline,
  DateTime now, {
  bool payable = true,
}) {
  final remaining = deadline.difference(now);
  if (remaining <= Duration.zero) return 'Batas waktu pembayaran habis';
  final left = formatPaymentRemaining(remaining);
  return payable ? 'Bayar dalam $left' : 'Dibatalkan otomatis dalam $left';
}

/// Label payment_type Midtrans (PembayaranDto.jenisBayar), mis.
/// "bank_transfer" -> "Virtual Account". null bila belum diketahui.
String? paymentTypeLabel(String? jenisBayar) {
  final type = jenisBayar?.trim().toLowerCase() ?? '';
  if (type.isEmpty) return null;
  return switch (type) {
    'bank_transfer' || 'echannel' || 'permata' => 'Virtual Account',
    'qris' || 'other_qris' => 'QRIS',
    'gopay' => 'GoPay',
    'shopeepay' => 'ShopeePay',
    'credit_card' => 'Kartu kredit',
    'cstore' => 'Gerai retail',
    // Jenis lain: "bca_klikpay" -> "Bca klikpay"
    _ => '${type[0].toUpperCase()}${type.substring(1).replaceAll('_', ' ')}',
  };
}

/// Warna lencana pembayaran pada kartu pesanan.
enum PaymentBadgeTone {
  /// Masih menunggu pembayaran
  pending,

  /// Gagal atau batas waktunya habis
  problem,

  /// Dana akan dikembalikan admin pasar
  refund,
}

/// Lencana pembayaran kecil untuk kartu daftar pesanan.
class PaymentBadge {
  final String label;
  final PaymentBadgeTone tone;

  const PaymentBadge(this.label, this.tone);
}

/// Lencana pembayaran untuk pesanan non-COD yang belum lunas (atau yang
/// dananya perlu dikembalikan). null bila tidak perlu ditampilkan: COD,
/// sudah lunas, atau dibatalkan tanpa urusan pembayaran.
PaymentBadge? orderPaymentBadge(ServerOrder order) {
  if (order.isCashOnDelivery) return null;
  switch (refundReasonOf(order)) {
    case RefundReason.setelahBatal:
      return const PaymentBadge(
        'Dana akan dikembalikan',
        PaymentBadgeTone.refund,
      );
    case RefundReason.pembayaranGanda:
      return const PaymentBadge(
        'Kelebihan dana akan dikembalikan',
        PaymentBadgeTone.refund,
      );
  }
  final state = paymentStateOf(order);
  if (state == OrderPaymentState.expired) {
    return const PaymentBadge(
      'Batas waktu pembayaran habis',
      PaymentBadgeTone.problem,
    );
  }
  if (order.isCancelled) return null;
  return switch (state) {
    OrderPaymentState.waiting => const PaymentBadge(
      'Menunggu pembayaran',
      PaymentBadgeTone.pending,
    ),
    OrderPaymentState.failed => const PaymentBadge(
      'Pembayaran gagal',
      PaymentBadgeTone.problem,
    ),
    _ => null,
  };
}

/// Sesi pembayaran Midtrans Snap (POST /api/buyer/orders/:kode/payment/midtrans).
class MidtransPaymentSession {
  /// Halaman pembayaran Snap (mode redirect)
  final String redirectUrl;
  final String? token;
  final DateTime? kedaluwarsaPada;

  /// Pesanan terbaru dari server (`pesanan`), bila dikirim
  final ServerOrder? order;

  const MidtransPaymentSession({
    required this.redirectUrl,
    this.token,
    this.kedaluwarsaPada,
    this.order,
  });

  /// null bila data bukan objek atau tautan pembayarannya bukan http(s).
  static MidtransPaymentSession? fromJson(Object? json) {
    final map = _map(json);
    if (map == null) return null;
    final url = _text(map['redirectUrl']);
    final uri = Uri.tryParse(url);
    if (url.isEmpty ||
        uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.host.isEmpty) {
      return null;
    }
    return MidtransPaymentSession(
      redirectUrl: url,
      token: _textOrNull(map['token']),
      kedaluwarsaPada: _date(map['kedaluwarsaPada']),
      order: ServerOrder.fromJson(map['pesanan']),
    );
  }
}

/// Ringkasan menu, mis. "3 menu: 2x Rawon daging, 1x Es teh".
String itemsSummaryOf(List<ServerOrderLine> items) {
  if (items.isEmpty) return '-';
  final count = items.fold(0, (sum, line) => sum + line.qty);
  return '$count menu: ${items.map((line) => '${line.qty}x ${line.nama}').join(', ')}';
}
