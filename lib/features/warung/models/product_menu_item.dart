/// Model item produk kuliner untuk halaman Detail Produk (ProductMenuItem)
class ProductMenuItem {
  final String id;
  final String name;
  final String portion;
  final int price;
  final String? imageUrl;
  int quantity;

  ProductMenuItem({
    required this.id,
    required this.name,
    required this.portion,
    required this.price,
    this.imageUrl,
    this.quantity = 0,
  });
}
