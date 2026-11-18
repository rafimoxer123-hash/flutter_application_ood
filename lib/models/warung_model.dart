/// Model data untuk Menu Makanan/Minuman di Pasar Oro-Oro Dowo
class WarungMenuItem {
  final String name;
  final String description;
  final int price;
  final String imageUrl;

  const WarungMenuItem({
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
  });
}

/// Model data untuk Warung Kuliner di Pasar Oro-Oro Dowo
class WarungModel {
  final String name;
  final double rating;
  final String address;
  final int reviewsCount;
  final String distance;
  final String openingHours;
  final String priceRange;
  final String category;
  final String heroImageUrl;
  final List<WarungMenuItem> menus;

  const WarungModel({
    required this.name,
    required this.rating,
    required this.address,
    required this.reviewsCount,
    required this.distance,
    required this.openingHours,
    required this.priceRange,
    required this.category,
    required this.heroImageUrl,
    required this.menus,
  });
}
