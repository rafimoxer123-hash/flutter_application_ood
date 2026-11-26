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
  final String paymentMethod;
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
    this.paymentMethod = 'Belum tersedia',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'warungName': warungName,
    'itemsSummary': itemsSummary,
    'totalPayment': totalPayment,
    'estimatedTime': estimatedTime,
    'deliveryAddress': deliveryAddress,
    'status': status,
    'driverName': driverName,
    'paymentMethod': paymentMethod,
    'createdAt': createdAt.toIso8601String(),
  };

  factory OrderItemModel.fromJson(Map<String, dynamic> json) => OrderItemModel(
    orderId: json['orderId'] as String? ?? '',
    warungName: json['warungName'] as String? ?? '',
    itemsSummary: json['itemsSummary'] as String? ?? '',
    totalPayment: (json['totalPayment'] as num?)?.toInt() ?? 0,
    estimatedTime: json['estimatedTime'] as String? ?? 'Belum tersedia',
    deliveryAddress: json['deliveryAddress'] as String? ?? '',
    status: json['status'] as String? ?? 'Menunggu konfirmasi',
    driverName: json['driverName'] as String? ?? 'Belum tersedia',
    paymentMethod: json['paymentMethod'] as String? ?? 'Belum tersedia',
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
  );

  OrderItemModel copyWith({
    String? orderId,
    String? warungName,
    String? itemsSummary,
    int? totalPayment,
    String? estimatedTime,
    String? deliveryAddress,
    String? status,
    String? driverName,
    String? paymentMethod,
    DateTime? createdAt,
  }) {
    return OrderItemModel(
      orderId: orderId ?? this.orderId,
      warungName: warungName ?? this.warungName,
      itemsSummary: itemsSummary ?? this.itemsSummary,
      totalPayment: totalPayment ?? this.totalPayment,
      estimatedTime: estimatedTime ?? this.estimatedTime,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      status: status ?? this.status,
      driverName: driverName ?? this.driverName,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
