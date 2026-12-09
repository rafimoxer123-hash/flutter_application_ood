/// Model data item keranjang belanja (CartItem)
class CartItem {
  final String id;
  final String name;
  final String portion;
  final int price;
  final String imageUrl;
  final String warungName;
  int quantity;

  /// ID produk di backend. Null untuk menu contoh (demo) yang tidak ada di
  /// server; item seperti itu hanya bisa dipesan dalam mode simulasi.
  final int? productId;

  /// ID toko (warung) di backend; null untuk menu contoh.
  final int? warungId;

  CartItem({
    required this.id,
    required this.name,
    required this.portion,
    required this.price,
    required this.imageUrl,
    this.warungName = 'Warung Kuliner',
    this.quantity = 1,
    this.productId,
    this.warungId,
  });

  /// true bila item ini menu sungguhan dari backend (bisa dipesan ke warung).
  bool get isBackendItem => productId != null;

  CartItem copyWith({int? quantity, int? productId, int? warungId}) =>
      CartItem(
        id: id,
        name: name,
        portion: portion,
        price: price,
        imageUrl: imageUrl,
        warungName: warungName,
        quantity: quantity ?? this.quantity,
        productId: productId ?? this.productId,
        warungId: warungId ?? this.warungId,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'portion': portion,
    'price': price,
    'imageUrl': imageUrl,
    'warungName': warungName,
    'quantity': quantity,
    // Disimpan hanya bila ada, agar format keranjang lama tetap sama
    if (productId != null) 'productId': productId,
    if (warungId != null) 'warungId': warungId,
  };

  /// Membaca item tersimpan. Keranjang lama (sebelum ada productId/warungId)
  /// tetap terbaca; kedua ID itu lalu bernilai null.
  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
    id:
        json['id'] as String? ??
        DateTime.now().microsecondsSinceEpoch.toString(),
    name: json['name'] as String? ?? '',
    portion: json['portion'] as String? ?? '1 porsi',
    price: (json['price'] as num?)?.toInt() ?? 0,
    imageUrl: json['imageUrl'] as String? ?? '',
    warungName: json['warungName'] as String? ?? 'Warung Kuliner',
    quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    productId: _positiveInt(json['productId']),
    warungId: _positiveInt(json['warungId']),
  );

  static int? _positiveInt(Object? value) {
    final parsed = value is num
        ? (value == value.roundToDouble() ? value.toInt() : null)
        : value is String
        ? int.tryParse(value.trim())
        : null;
    return parsed != null && parsed > 0 ? parsed : null;
  }
}
