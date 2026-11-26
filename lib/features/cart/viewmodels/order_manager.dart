import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/local_app_storage.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';

/// ============================================================================
/// VIEWMODEL: OrderManager
/// State Management Pesanan & Statistik Akun berbasis ChangeNotifier (Singleton)
/// Pesanan demo disimpan lokal; pembuatan order sungguhan memerlukan backend.
/// ============================================================================
class OrderManager extends ChangeNotifier {
  static final OrderManager instance = OrderManager._internal();
  OrderManager._internal();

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

  List<OrderItemModel> get activeOrders => List.unmodifiable(_activeOrders);

  List<OrderItemModel> get historyOrders => List.unmodifiable(_historyOrders);

  int get activeOrdersCount => _activeOrders.length;

  int get historyCount => _historyOrders.length;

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
