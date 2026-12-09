/// Model data untuk Menu Makanan/Minuman di Pasar Oro-Oro Dowo
class WarungMenuItem {
  final String name;
  final String description;
  final int price;
  final String imageUrl;

  /// ID produk di backend (null untuk menu contoh lokal). Dipakai saat
  /// checkout untuk membuat pesanan sungguhan (POST /api/buyer/orders).
  final int? productId;

  const WarungMenuItem({
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
    this.productId,
  });
}

/// Model data untuk Warung Kuliner di Pasar Oro-Oro Dowo
class WarungModel {
  /// ID toko di backend (null untuk data contoh lokal)
  final int? id;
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

  /// Semua kategori kuliner yang dijual warung (dari kategori produknya).
  /// [category] tetap kategori utama untuk label; kosong berarti hanya [category].
  final List<String> categories;

  const WarungModel({
    this.id,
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
    this.categories = const [],
  });

  /// Teks rating untuk ditampilkan: "4.5", atau "Baru" bila belum ada ulasan
  String get ratingLabel => rating > 0 ? rating.toStringAsFixed(1) : 'Baru';

  /// Rating beserta jumlah pemberi rating: "4.5 (12)", atau "Baru"
  String get ratingWithCount => rating > 0 && reviewsCount > 0
      ? '$ratingLabel ($reviewsCount)'
      : ratingLabel;

  /// Salinan warung dengan rating dan jumlah ulasan terbaru
  WarungModel withRating(double newRating, int newReviewsCount) => WarungModel(
    id: id,
    name: name,
    rating: newRating,
    address: address,
    reviewsCount: newReviewsCount,
    distance: distance,
    openingHours: openingHours,
    priceRange: priceRange,
    category: category,
    heroImageUrl: heroImageUrl,
    menus: menus,
    categories: categories,
  );

  /// true bila warung menjual produk pada kategori [name]
  bool hasCategory(String name) {
    final target = name.toLowerCase();
    if (category.toLowerCase() == target) return true;
    return categories.any((c) => c.toLowerCase() == target);
  }
}
