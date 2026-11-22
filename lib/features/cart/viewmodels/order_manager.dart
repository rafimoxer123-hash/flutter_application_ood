import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';

/// ============================================================================
/// VIEWMODEL: OrderManager
/// State Management Pesanan & Statistik Akun berbasis ChangeNotifier (Singleton)
/// Terhubung dengan WarungRepository untuk menyinkronkan transaksi ke backend
/// ============================================================================
class OrderManager extends ChangeNotifier {
  static final OrderManager instance = OrderManager._internal();
  OrderManager._internal();

  // Dependensi ke Repository Layer
  final WarungRepository _repository = WarungRepository.instance;

  // Data pesanan aktif awal (sesuai Frame 6: 2 pesanan aktif sedang diproses)
  final List<OrderItemModel> _activeOrders = [
    OrderItemModel(
      orderId: '#OOD-20261109-041',
      warungName: 'Sego Liwet Bakar Kemangi',
      itemsSummary: '2 menu · Sego Liwet Bakar Ayam',
      totalPayment: 38000,
      estimatedTime: '12 menit',
      deliveryAddress: 'Jl. Veteran No. 12, Malang',
      status: 'Driver Sedang Mengantar Pesananmu!',
      driverName: 'Budi (Driver)',
    ),
    OrderItemModel(
      orderId: '#OOD-20261109-038',
      warungName: 'Nasi Buk Hj. Supina',
      itemsSummary: '1 menu · Nasi Ayam Kampung',
      totalPayment: 33000,
      estimatedTime: '25–35 menit',
      deliveryAddress: 'Jl. Veteran No. 12, Malang',
      status: 'Warung Sedang Memasak Pesananmu',
      driverName: 'Menunggu Driver',
    ),
  ];

  int _historyCount = 18;
  final int _favoriteCount = 6;

  List<OrderItemModel> get activeOrders => List.unmodifiable(_activeOrders);

  int get activeOrdersCount => _activeOrders.length;

  int get historyCount => _historyCount;

  int get favoriteCount => _favoriteCount;

  // Menambahkan pesanan baru ketika checkout tervalidasi
  void addOrder({
    required String orderId,
    required String warungName,
    required String itemsSummary,
    required int totalPayment,
    required String estimatedTime,
    required String deliveryAddress,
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
      status: 'Warung Mulai Memasak Pesananmu',
      driverName: 'Mencari Driver Terdekat',
    );

    _activeOrders.insert(0, newOrder);

    // Kirim sinkronisasi ke backend melalui repository
    _repository.syncOrderToBackend(newOrder);

    notifyListeners();
  }

  // Menyelesaikan pesanan (pindah ke riwayat)
  void completeOrder(String orderId) {
    _activeOrders.removeWhere((order) => order.orderId == orderId);
    _historyCount++;
    // TODO: [API Connection] Update status order di backend (PATCH /api/v1/orders/{id}/complete)
    notifyListeners();
  }
}
