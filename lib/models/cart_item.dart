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
}
