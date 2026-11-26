/// Model data item keranjang belanja (CartItem)
class CartItem {
  final String id;
  final String name;
  final String portion;
  final int price;
  final String imageUrl;
  final String warungName;
  int quantity;

  CartItem({
    required this.id,
    required this.name,
    required this.portion,
    required this.price,
    required this.imageUrl,
    this.warungName = 'Warung Kuliner',
    this.quantity = 1,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'portion': portion,
    'price': price,
    'imageUrl': imageUrl,
    'warungName': warungName,
    'quantity': quantity,
  };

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
  );
}
