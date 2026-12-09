import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/core/services/local_app_storage.dart';
import 'package:flutter_application_ood/core/services/order_api_service.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';

/// ============================================================================
/// VIEWMODEL: OrderManager
/// State Management Pesanan & Statistik Akun berbasis ChangeNotifier (Singleton)
///
/// - Sudah login ([usesServer]): sumber data adalah backend. [activeOrders]
///   berisi pesanan server berstatus Baru/Diproses (atau kurirnya masih
///   aktif), [historyOrders] berisi yang Selesai/Dibatalkan. Dimuat saat
///   aplikasi mulai (bila ada sesi), setelah login, dan setelah checkout;
///   dihapus dari memori saat logout.
/// - Belum login: pesanan demo lokal seperti sebelumnya. Data demo tetap
///   tersimpan di perangkat (tidak dihapus) tetapi tidak ditampilkan selama
///   pembeli masuk ke akunnya.
/// ============================================================================
class OrderManager extends ChangeNotifier {
  static final OrderManager instance = OrderManager._internal();
  OrderManager._internal() {
    AuthSession.instance.addListener(_handleSessionChange);
  }

  // Pesanan dari backend --------------------------------------------------------

  final List<ServerOrder> _serverOrders = [];
  List<OrderItemModel> _serverActiveViews = const [];
  List<OrderItemModel> _serverHistoryViews = const [];

  /// Token sesi pemilik [_serverOrders] (null bila belum ada yang dimuat).
  String? _serverToken;
  bool _serverLoaded = false;
  bool _refreshing = false;
  String? _serverError;
  Future<void>? _pendingRefresh;
  String? _pendingToken;

  /// Pesanan yang ditambahkan/diperbarui selama daftar sedang dimuat (mis.
  /// checkout tepat setelah aplikasi dibuka). Respons daftar yang dikirim
  /// server sebelum pesanan itu dibuat tidak boleh menghapusnya.
  final Map<String, ServerOrder> _upsertedDuringLoad = {};

  /// true bila pembeli sudah login: daftar pesanan berasal dari backend.
  bool get usesServer => AuthSession.instance.isAuthenticated;

  /// true setelah daftar pesanan server berhasil dimuat untuk sesi ini.
  bool get serverLoaded =>
      _serverLoaded && _serverToken == AuthSession.instance.token;

  /// true selama daftar pesanan server sedang dimuat.
  bool get isRefreshing => _refreshing;

  /// Pesan galat pemuatan daftar pesanan terakhir (null bila berhasil).
  String? get serverError => _serverError;

  // Dependensi ke Repository Layer
  final WarungRepository _repository = WarungRepository.instance;

  // Fixture demo. Ganti dengan data pesanan dari backend saat endpoint tersedia.
  final List<OrderItemModel> _activeOrders = [
    OrderItemModel(
      orderId: '#OOD-20261109-041',
      warungName: 'Sego Liwet Bakar Kemangi',
      itemsSummary: '2 menu · Sego Liwet Bakar Ayam',
      totalPayment: 38000,
      estimatedTime: '12 menit',
      deliveryAddress: 'Jl. Veteran No. 12, Malang',
      status: 'Demo: driver sedang mengantar',
      driverName: 'Contoh: Budi (Driver)',
    ),
    OrderItemModel(
      orderId: '#OOD-20261109-038',
      warungName: 'Nasi Buk Hj. Supina',
      itemsSummary: '1 menu · Nasi Ayam Kampung',
      totalPayment: 33000,
      estimatedTime: '25–35 menit',
      deliveryAddress: 'Jl. Veteran No. 12, Malang',
      status: 'Demo: warung sedang memasak',
      driverName: 'Contoh: menunggu driver',
    ),
  ];

  final List<OrderItemModel> _historyOrders = [
    OrderItemModel(
      orderId: '#OOD-DEMO-006',
      warungName: 'Sego Liwet Bakar Kemangi',
      itemsSummary: '1 menu: Sego Liwet Bakar Ayam',
      totalPayment: 23000,
      estimatedTime: 'Selesai',
      deliveryAddress: 'Jl. Veteran No. 12, Malang',
      status: 'Demo: pesanan selesai',
      driverName: 'Contoh kurir',
    ),
  ];

  bool _loadedFromStorage = false;

  List<OrderItemModel> get activeOrders =>
      usesServer ? _serverActiveViews : List.unmodifiable(_activeOrders);

  List<OrderItemModel> get historyOrders =>
      usesServer ? _serverHistoryViews : List.unmodifiable(_historyOrders);

  int get activeOrdersCount => activeOrders.length;

  int get historyCount => historyOrders.length;

  /// Mencari pesanan berdasarkan nomor/kode di semua daftar (server dan
  /// demo lokal), termasuk yang sedang tidak ditampilkan.
  OrderItemModel? findOrder(String orderId) {
    final server = findServerOrder(orderId);
    if (server != null) return OrderItemModel.fromServer(server);
    for (final order in [..._activeOrders, ..._historyOrders]) {
      if (order.orderId == orderId) return order;
    }
    return null;
  }

  /// Pesanan server dengan [kode], bila sudah dimuat.
  ServerOrder? findServerOrder(String kode) {
    for (final order in _serverOrders) {
      if (order.kode == kode) return order;
    }
    return null;
  }

  /// Memuat ulang daftar pesanan dari backend (GET /api/buyer/orders).
  /// Tidak melempar galat: hasil gagal tercatat di [serverError]. Panggilan
  /// yang bersamaan untuk sesi yang sama memakai satu permintaan saja.
  Future<void> refreshFromServer() {
    final token = AuthSession.instance.token;
    if (token == null || token.isEmpty) return Future<void>.value();
    final pending = _pendingRefresh;
    if (pending != null && _pendingToken == token) return pending;

    _pendingToken = token;
    late final Future<void> refresh;
    refresh = _loadServerOrders(token).whenComplete(() {
      if (identical(_pendingRefresh, refresh)) {
        _pendingRefresh = null;
        _pendingToken = null;
      }
    });
    _pendingRefresh = refresh;
    return refresh;
  }

  Future<void> _loadServerOrders(String token) async {
    // Sengaja tanpa notifyListeners di sini: metode ini boleh dipanggil dari
    // initState (saat framework sedang membangun widget). Halaman yang baru
    // dibuka membaca [isRefreshing] pada build pertamanya; pendengar lain
    // diberi tahu saat pemuatan selesai.
    _refreshing = true;
    try {
      final orders = await OrderApiService.instance.list();
      // Sesi berganti/berakhir selama menunggu: abaikan hasil lama
      if (AuthSession.instance.token != token) return;
      final previous = {for (final o in _serverOrders) o.kode: o};
      // Data detail/sinkron pembayaran yang tiba selama daftar dimuat lebih
      // baru daripada isi daftar (mis. pesanan baru saja lunas): dipakai.
      final fresh = orders
          .map(
            (o) =>
                _upsertedDuringLoad[o.kode] ??
                o.withCourierFrom(previous[o.kode]),
          )
          .toList();
      final freshCodes = {for (final o in fresh) o.kode};
      final missed = _upsertedDuringLoad.values
          .where((o) => !freshCodes.contains(o.kode))
          .toList();
      _serverOrders
        ..clear()
        ..addAll(missed)
        ..addAll(fresh);
      _serverToken = token;
      _serverLoaded = true;
      _serverError = null;
    } on ApiException catch (error) {
      if (AuthSession.instance.token == token) _serverError = error.message;
    } catch (error) {
      debugPrint('OrderManager: gagal memuat pesanan: $error');
      if (AuthSession.instance.token == token) {
        _serverError = 'Daftar pesanan belum bisa dimuat. Coba lagi.';
      }
    } finally {
      _refreshing = false;
      _upsertedDuringLoad.clear();
      _rebuildServerViews();
      notifyListeners();
    }
  }

  // Batas permintaan status pesanan (429) ------------------------------------

  DateTime? _statusRateLimitedUntil;

  /// Sampai kapan pengecekan status OTOMATIS (polling) ditunda karena server
  /// menjawab 429: endpoint detail pesanan dan sinkron pembayaran dibatasi per
  /// pembeli. Dipakai bersama semua halaman. Permintaan dari pembeli (tombol
  /// cek/muat ulang) tetap dikirim dan menampilkan pesan server.
  DateTime? get statusRateLimitedUntil => _statusRateLimitedUntil;

  void _noteRateLimited(ApiException error) {
    if (error.statusCode != 429) return;
    _statusRateLimitedUntil = DateTime.now().add(kPaymentPollRateLimitBackoff);
  }

  /// Memuat ulang satu pesanan beserta info kurirnya
  /// (GET /api/buyer/orders/:kode). Melempar [ApiException] bila gagal.
  Future<ServerOrder> refreshOne(String kode) async {
    final token = AuthSession.instance.token;
    final ServerOrder order;
    try {
      order = await OrderApiService.instance.detail(kode);
    } on ApiException catch (error) {
      _noteRateLimited(error);
      rethrow;
    }
    if (AuthSession.instance.token == token) upsertServerOrder(order);
    return order;
  }

  /// Membuat/memakai ulang sesi pembayaran Midtrans untuk pesanan [kode];
  /// pesanan terbaru dari server ikut disimpan. Melempar [ApiException] bila
  /// gagal (409 berisi pesan server, mis. batas waktu bayar sudah habis).
  Future<MidtransPaymentSession> startPayment(String kode) async {
    final token = AuthSession.instance.token;
    final session = await OrderApiService.instance.startMidtransPayment(kode);
    final order = session.order;
    if (order != null && AuthSession.instance.token == token) {
      upsertServerOrder(order);
    }
    return session;
  }

  /// Mencocokkan status pembayaran pesanan [kode] ke Midtrans lewat server,
  /// lalu menyimpan hasilnya. Melempar [ApiException] bila gagal.
  Future<ServerOrder> syncPayment(String kode) async {
    final token = AuthSession.instance.token;
    final ServerOrder order;
    try {
      order = await OrderApiService.instance.syncMidtransPayment(kode);
    } on ApiException catch (error) {
      _noteRateLimited(error);
      rethrow;
    }
    if (AuthSession.instance.token == token) upsertServerOrder(order);
    return order;
  }

  /// Membatalkan pesanan [kode] (selama status Baru dan belum dibayar), lalu
  /// menyimpan hasilnya. Melempar [ApiException] bila gagal (409 berisi
  /// pesan server).
  Future<ServerOrder> cancelOrder(String kode) async {
    final token = AuthSession.instance.token;
    final order = await OrderApiService.instance.cancelOrder(kode);
    if (AuthSession.instance.token == token) upsertServerOrder(order);
    return order;
  }

  /// Menambahkan atau mengganti pesanan server (mis. hasil checkout atau
  /// detail terbaru). Info kurir lama dipertahankan bila data baru tidak
  /// memuatnya.
  void upsertServerOrder(ServerOrder order) {
    final token = AuthSession.instance.token;
    if (token == null || token.isEmpty) return;
    if (_serverToken != token) {
      // Data milik sesi lain tidak boleh bercampur
      _serverOrders.clear();
      _serverLoaded = false;
      _serverToken = token;
    }
    final index = _serverOrders.indexWhere((o) => o.kode == order.kode);
    final merged = index >= 0
        ? order.withCourierFrom(_serverOrders[index])
        : order;
    if (index >= 0) {
      _serverOrders[index] = merged;
    } else {
      _serverOrders.insert(0, merged);
    }
    if (_pendingRefresh != null) _upsertedDuringLoad[merged.kode] = merged;
    _rebuildServerViews();
    notifyListeners();
  }

  /// Menghapus pesanan server dari memori (mis. saat logout).
  void clearServerOrders() {
    _serverOrders.clear();
    _upsertedDuringLoad.clear();
    _serverToken = null;
    _serverLoaded = false;
    _serverError = null;
    _statusRateLimitedUntil = null;
    _rebuildServerViews();
    notifyListeners();
  }

  void _handleSessionChange() {
    final token = AuthSession.instance.token;
    if (token == null || token.isEmpty) {
      clearServerOrders();
      return;
    }
    if (token != _serverToken) {
      _serverOrders.clear();
      _serverLoaded = false;
      _serverError = null;
      // Batas permintaan berlaku per pembeli: sesi baru mulai dari nol
      _statusRateLimitedUntil = null;
      _serverToken = token;
      _rebuildServerViews();
      notifyListeners();
    }
    unawaited(refreshFromServer());
  }

  void _rebuildServerViews() {
    final active = <OrderItemModel>[];
    final history = <OrderItemModel>[];
    for (final order in _serverOrders) {
      (order.isActive ? active : history).add(OrderItemModel.fromServer(order));
    }
    _serverActiveViews = List.unmodifiable(active);
    _serverHistoryViews = List.unmodifiable(history);
  }

  Future<void> loadFromStorage() async {
    final activeOrders = LocalAppStorage.readMapList('active_orders_v1');
    final historyOrders = LocalAppStorage.readMapList('history_orders_v1');

    if (activeOrders != null) {
      _activeOrders
        ..clear()
        ..addAll(activeOrders.map(OrderItemModel.fromJson));
    }
    if (historyOrders != null) {
      _historyOrders
        ..clear()
        ..addAll(historyOrders.map(OrderItemModel.fromJson));
    }

    _loadedFromStorage = true;
    await _persist();
    notifyListeners();
  }

  // Menambahkan pesanan lokal untuk mode demo.
  void addOrder({
    required String orderId,
    required String warungName,
    required String itemsSummary,
    required int totalPayment,
    required String estimatedTime,
    required String deliveryAddress,
    String paymentMethod = 'Belum tersedia',
  }) {
    // Validasi atau pastikan warung terdaftar di repository
    final warung = _repository.getWarungByName(warungName);
    final resolvedWarungName = warung != null ? warung.name : warungName;

    final newOrder = OrderItemModel(
      orderId: orderId,
      warungName: resolvedWarungName,
      itemsSummary: itemsSummary,
      totalPayment: totalPayment,
      estimatedTime: estimatedTime,
      deliveryAddress: deliveryAddress,
      status: 'Mode demo - belum dikirim ke warung',
      driverName: 'Belum tersedia',
      paymentMethod: paymentMethod,
    );

    _activeOrders.insert(0, newOrder);
    unawaited(_persist());

    // TODO: [Backend] Buat pesanan di server sebelum menganggap order aktif.

    notifyListeners();
  }

  /// Terapkan status terbaru dari backend. Status terminal dipindahkan ke riwayat.
  // TODO: Hubungkan refresh/listener endpoint pesanan dan panggil method ini
  // saat status pelanggan berubah di web admin.
  void updateOrderStatus(String orderId, String status) {
    final activeIndex = _activeOrders.indexWhere(
      (order) => order.orderId == orderId,
    );
    if (activeIndex >= 0) {
      final updatedOrder = _activeOrders[activeIndex].copyWith(status: status);
      if (_isTerminalStatus(status)) {
        _activeOrders.removeAt(activeIndex);
        _historyOrders.removeWhere((order) => order.orderId == orderId);
        _historyOrders.insert(0, updatedOrder);
      } else {
        _activeOrders[activeIndex] = updatedOrder;
      }
      unawaited(_persist());
      notifyListeners();
      return;
    }

    final historyIndex = _historyOrders.indexWhere(
      (order) => order.orderId == orderId,
    );
    if (historyIndex < 0) return;

    _historyOrders[historyIndex] = _historyOrders[historyIndex].copyWith(
      status: status,
    );
    unawaited(_persist());
    notifyListeners();
  }

  // Backward-compatible helper untuk menandai pesanan selesai.
  void completeOrder(String orderId) => updateOrderStatus(orderId, 'Selesai');

  bool _isTerminalStatus(String status) {
    final normalized = status.toLowerCase().replaceAll('_', ' ');
    return normalized.contains('selesai') ||
        normalized.contains('delivered') ||
        normalized.contains('completed') ||
        normalized.contains('ditolak') ||
        normalized.contains('rejected') ||
        normalized.contains('dibatalkan') ||
        normalized.contains('cancelled') ||
        normalized.contains('canceled');
  }

  Future<void> _persist() async {
    if (!_loadedFromStorage) return;
    await Future.wait([
      LocalAppStorage.writeMapList(
        'active_orders_v1',
        _activeOrders.map((order) => order.toJson()).toList(),
      ),
      LocalAppStorage.writeMapList(
        'history_orders_v1',
        _historyOrders.map((order) => order.toJson()).toList(),
      ),
    ]);
  }
}
