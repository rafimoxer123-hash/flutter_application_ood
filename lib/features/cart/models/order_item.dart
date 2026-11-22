/// Model data pesanan aktif dan riwayat transaksi (OrderItemModel)
class OrderItemModel {
  final String orderId;
  final String warungName;
  final String itemsSummary;
  final int totalPayment;
  final String estimatedTime;
  final String deliveryAddress;
  final String status;
  final String driverName;
  final DateTime createdAt;

  OrderItemModel({
    required this.orderId,
    required this.warungName,
    required this.itemsSummary,
    required this.totalPayment,
    required this.estimatedTime,
    required this.deliveryAddress,
    this.status = 'Driver Sedang Menuju Alamat',
    this.driverName = 'Budi (Driver)',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}
