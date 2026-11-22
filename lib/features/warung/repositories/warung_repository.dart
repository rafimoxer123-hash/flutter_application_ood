import 'package:flutter_application_ood/features/warung/models/warung_model.dart';
import 'package:flutter_application_ood/features/warung/models/warung_data.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';

/// ============================================================================
/// REPOSITORY LAYER: WarungRepository
/// Single Source of Truth (SSOT) untuk menyuplai data warung, menu, kategori,
/// dan integrasi data pesanan ke ViewModel & UI Layer.
/// ============================================================================
class WarungRepository {
  // Pola Singleton untuk konsistensi akses repositori di seluruh aplikasi
  static final WarungRepository instance = WarungRepository._internal();
  WarungRepository._internal();

  /// Mengambil semua daftar warung kuliner yang aktif
  List<WarungModel> getAllWarungs() {
    // TODO: [API Connection] Mengambil data warung dari backend REST API (GET /api/v1/warungs)
    return List.unmodifiable(WarungData.allWarungs);
  }

  /// Mencari warung berdasarkan nama warung
  WarungModel? getWarungByName(String name) {
    try {
      return WarungData.allWarungs.firstWhere(
        (w) => w.name.toLowerCase().trim() == name.toLowerCase().trim(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Mengambil daftar warung berdasarkan kategori kuliner
  List<WarungModel> getWarungsByCategory(String category) {
    if (category.isEmpty || category.toLowerCase() == 'semua') {
      return getAllWarungs();
    }
    return WarungData.allWarungs
        .where((w) => w.category.toLowerCase() == category.toLowerCase())
        .toList();
  }

  /// Mengambil daftar semua kategori unik kuliner yang tersedia
  List<String> getAllCategories() {
    final categories = WarungData.allWarungs.map((w) => w.category).toSet().toList();
    return ['Semua', ...categories];
  }

  /// Mengambil seluruh menu dari warung tertentu
  List<WarungMenuItem> getMenusByWarung(String warungName) {
    final warung = getWarungByName(warungName);
    return warung?.menus ?? [];
  }

  /// Pencarian warung berdasarkan kata kunci nama atau nama menu
  List<WarungModel> searchWarungs(String query) {
    final cleanQuery = query.toLowerCase().trim();
    if (cleanQuery.isEmpty) return getAllWarungs();

    return WarungData.allWarungs.where((w) {
      final matchName = w.name.toLowerCase().contains(cleanQuery);
      final matchCategory = w.category.toLowerCase().contains(cleanQuery);
      final matchMenu = w.menus.any(
        (m) =>
            m.name.toLowerCase().contains(cleanQuery) ||
            m.description.toLowerCase().contains(cleanQuery),
      );
      return matchName || matchCategory || matchMenu;
    }).toList();
  }

  /// Sinkronisasi pesanan ke server backend
  Future<bool> syncOrderToBackend(OrderItemModel order) async {
    // TODO: [API Connection] Kirim pesanan ke backend (POST /api/v1/orders)
    // Future simulasi koneksi jaringan
    await Future.delayed(const Duration(milliseconds: 300));
    return true;
  }
}
