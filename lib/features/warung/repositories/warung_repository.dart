import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/api_config.dart';
import 'package:flutter_application_ood/features/warung/models/warung_model.dart';
import 'package:http/http.dart' as http;

/// ============================================================================
/// REPOSITORY LAYER: WarungRepository
/// Single Source of Truth (SSOT) untuk menyuplai data warung, menu, kategori,
/// dan integrasi data pesanan ke ViewModel & UI Layer.
///
/// Data diambil dari backend (GET /api/public/stores dan
/// GET /api/public/stores/:id/products) lewat [loadFromApi] saat aplikasi mulai,
/// sehingga toko yang tampil sama dengan yang terdaftar di web admin.
/// Data contoh lokal TIDAK dipakai: bila backend tidak bisa dijangkau, daftar
/// toko kosong, [loadError] terisi (UI menampilkan pesan + tombol coba lagi),
/// dan pemuatan dicoba ulang otomatis sampai berhasil.
/// ============================================================================
///
/// Memberi tahu pendengar (ChangeNotifier) saat data berubah, mis. setelah
/// pembeli memberi rating, agar Beranda dan daftar warung ikut ter-update.
class WarungRepository extends ChangeNotifier {
  // Pola Singleton untuk konsistensi akses repositori di seluruh aplikasi
  static final WarungRepository instance = WarungRepository._internal();
  WarungRepository._internal();

  List<WarungModel> _warungs = const [];

  /// true bila data saat ini berasal dari backend
  bool loadedFromApi = false;

  /// true selama daftar toko sedang diambil dari backend
  bool isLoading = false;

  /// Pesan galat pemuatan terakhir (null bila berhasil / belum dicoba)
  String? loadError;

  Timer? _retryTimer;
  int _failures = 0;

  /// Kategori produk di backend → kategori kuliner yang dipakai aplikasi
  static const Map<String, String> _kategoriAplikasi = {
    'Makanan utama': 'Makanan Berat',
    'Lauk & pendamping': 'Makanan Berat',
    'Minuman': 'Kopi & Minuman',
    'Jajanan pasar': 'Jajanan Manis',
  };

  /// Kategori kuliner aplikasi untuk satu kategori produk backend
  static String appCategoryOf(String backendKategori) =>
      _kategoriAplikasi[backendKategori] ?? 'Makanan Berat';

  /// Mengambil daftar toko beserta menunya dari backend.
  /// Bila gagal, dicoba ulang otomatis (5 dtk, 10 dtk, … maks. 30 dtk).
  Future<void> loadFromApi() async {
    if (isLoading) return;
    _retryTimer?.cancel();
    isLoading = true;
    notifyListeners();
    final client = http.Client();
    try {
      final stores = await _getList(client, '/api/public/stores');
      final warungs = await Future.wait(
        stores.map((s) async {
          final toko = s as Map<String, dynamic>;
          final produk = await _getList(
            client,
            '/api/public/stores/${toko['id']}/products',
          );
          return _toWarung(toko, produk.cast<Map<String, dynamic>>());
        }),
      );
      _warungs = List.unmodifiable(warungs);
      loadedFromApi = true;
      loadError = null;
      _failures = 0;
    } catch (error) {
      _failures++;
      loadError =
          'Daftar warung belum bisa dimuat dari server. '
          'Periksa koneksi atau pastikan backend berjalan.';
      final retryIn = Duration(seconds: (5 * _failures).clamp(5, 30));
      debugPrint(
        'Gagal memuat toko dari ${ApiConfig.baseUrl}: $error. '
        'Dicoba lagi dalam ${retryIn.inSeconds} detik.',
      );
      _retryTimer = Timer(retryIn, loadFromApi);
    } finally {
      client.close();
      isLoading = false;
      notifyListeners();
    }
  }

  Future<List<dynamic>> _getList(http.Client client, String path) async {
    final response = await client
        .get(
          Uri.parse('${ApiConfig.baseUrl}$path'),
          headers: const {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode} pada $path');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return decoded['data'] as List<dynamic>;
  }

  WarungModel _toWarung(
    Map<String, dynamic> toko,
    List<Map<String, dynamic>> produk,
  ) {
    final menus = produk
        .where((p) => p['tersedia'] != false)
        .map(
          (p) => WarungMenuItem(
            name: p['nama'] as String,
            description: p['kategori'] as String? ?? '',
            price: (p['harga'] as num).toInt(),
            imageUrl: p['foto'] as String? ?? '',
            // ID produk backend: wajib untuk checkout ke server
            productId: (p['id'] as num?)?.toInt(),
          ),
        )
        .toList();

    final harga = menus.map((m) => m.price).toList()..sort();
    final priceRange = harga.isEmpty
        ? '-'
        : harga.first == harga.last
        ? _rupiah(harga.first)
        : '${_rupiah(harga.first)}–${_formatAngka(harga.last)}';

    // Kategori warung = kategori produk yang paling banyak dijual
    final jumlah = <String, int>{};
    for (final p in produk) {
      final k = appCategoryOf(p['kategori'] as String? ?? '');
      jumlah[k] = (jumlah[k] ?? 0) + 1;
    }
    final category = jumlah.isEmpty
        ? 'Makanan Berat'
        : (jumlah.entries.toList()..sort((a, b) => b.value - a.value))
              .first
              .key;

    final lokasi = toko['lokasi'] as String? ?? '';
    return WarungModel(
      id: toko['id'] as int,
      name: toko['nama'] as String,
      rating: (toko['rating'] as num?)?.toDouble() ?? 0,
      address: lokasi.isEmpty ? 'Pasar Oro-Oro Dowo' : lokasi,
      reviewsCount: (toko['jumlahUlasan'] as num?)?.toInt() ?? 0,
      distance: lokasi.isEmpty ? 'Pasar Oro-Oro Dowo' : 'Kuliner · $lokasi',
      openingHours: '${toko['jamBuka'] ?? '-'}–${toko['jamTutup'] ?? '-'}',
      priceRange: priceRange,
      category: category,
      heroImageUrl: toko['foto'] as String? ?? '',
      menus: menus,
      // Warung tampil di setiap kategori yang produknya ia jual
      categories: jumlah.keys.toList(),
    );
  }

  static String _formatAngka(int n) => n.toString().replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]}.',
  );

  static String _rupiah(int n) => 'Rp ${_formatAngka(n)}';

  /// Mengambil semua daftar warung kuliner yang aktif
  List<WarungModel> getAllWarungs() => List.unmodifiable(_warungs);

  /// Mencari warung berdasarkan nama warung
  WarungModel? getWarungByName(String name) {
    final target = name.toLowerCase().trim();
    for (final w in _warungs) {
      if (w.name.toLowerCase().trim() == target) return w;
    }
    return null;
  }

  /// Mengambil daftar warung berdasarkan kategori kuliner
  List<WarungModel> getWarungsByCategory(String category) {
    if (category.isEmpty || category.toLowerCase() == 'semua') {
      return getAllWarungs();
    }
    return _warungs.where((w) => w.hasCategory(category)).toList();
  }

  /// Mengganti rating warung di cache setelah pembeli memberi rating,
  /// agar Beranda dan daftar warung langsung menampilkan nilai terbaru.
  WarungModel? updateRating(int warungId, double rating, int reviewsCount) {
    WarungModel? updated;
    _warungs = List.unmodifiable(
      _warungs.map((w) {
        if (w.id != warungId) return w;
        return updated = w.withRating(rating, reviewsCount);
      }),
    );
    if (updated != null) notifyListeners();
    return updated;
  }

  /// Label jumlah warung pada satu kategori, mis. "3 warung"
  String countLabel(String category) =>
      '${getWarungsByCategory(category).length} warung';

  /// Mengambil daftar semua kategori unik kuliner yang tersedia
  List<String> getAllCategories() {
    final categories = _warungs
        .expand((w) => [w.category, ...w.categories])
        .toSet()
        .toList();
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

    return _warungs.where((w) {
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
}
