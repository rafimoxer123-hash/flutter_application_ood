import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_application_ood/core/services/local_app_storage.dart';
import 'package:flutter_application_ood/features/cart/models/cart_item.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';

/// ============================================================================
/// VIEWMODEL: CartManager
/// State Management Keranjang Belanja berbasis ChangeNotifier (Singleton)
/// Terhubung dengan WarungRepository untuk validasi data menu & warung
/// ============================================================================
class CartManager extends ChangeNotifier {
  static final CartManager instance = CartManager._internal();
  CartManager._internal() {
    // Data toko datang belakangan: item keranjang lama dihubungkan ke produk
    // backend begitu daftar toko selesai dimuat
    _repository.addListener(_onRepositoryChanged);
  }

  void _onRepositoryChanged() {
    if (_repository.loadedFromApi && !_repository.isLoading) {
      linkMissingProductIds();
    }
  }

  // Dependensi ke Repository Layer
  final WarungRepository _repository = WarungRepository.instance;

  // Daftar item di keranjang (awalnya kosong sebelum pengguna memesan)
  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);

  bool get isEmpty => _items.isEmpty;

  bool get hasMultipleWarungs =>
      _items.map((item) => item.warungName).toSet().length > 1;

  int get totalItems => _items.fold(0, (sum, item) => sum + item.quantity);

  int get subtotal =>
      _items.fold(0, (sum, item) => sum + (item.price * item.quantity));

  // Ongkos kirim tetap jika ada pesanan (Rp8.000), Rp0 jika keranjang kosong
  int get deliveryFee => _items.isEmpty ? 0 : 8000;

  // Total bayar keseluruhan (Subtotal + Ongkos Kirim)
  int get grandTotal => _items.isEmpty ? 0 : (subtotal + deliveryFee);

  // Backward compatibility alias untuk grandTotal
  int get totalPayment => grandTotal;

  Future<void> loadFromStorage() async {
    final storedItems = LocalAppStorage.readMapList('cart_items_v1');
    if (storedItems != null) {
      _items
        ..clear()
        ..addAll(
          storedItems
              .map(CartItem.fromJson)
              .where(
                (item) => item.name.trim().isNotEmpty && item.quantity > 0,
              ),
        );
    }
    notifyListeners();
    // Bila data toko sudah dimuat lebih dulu, hubungkan item lama sekarang
    _onRepositoryChanged();
  }

  // Cek jumlah porsi dari menu tertentu
  int getItemQuantity(String name, {String? warungName}) {
    final index = _items.indexWhere(
      (item) =>
          item.name == name &&
          (warungName == null || item.warungName == warungName),
    );
    return index >= 0 ? _items[index].quantity : 0;
  }

  // Menambahkan item ke keranjang atau memperbarui jika sudah ada.
  // [productId]/[warungId] diisi untuk menu dari backend (bisa dipesan ke
  // warung); menu contoh (demo) membiarkannya null.
  bool addItem({
    required String name,
    required int price,
    String portion = 'Porsi · siap saji',
    String imageUrl = '',
    String warungName = 'Sego Liwet Bakar Kemangi',
    int quantity = 1,
    int? productId,
    int? warungId,
  }) {
    if (quantity <= 0 || price <= 0 || name.trim().isEmpty) return false;

    // Validasi keberadaan warung melalui Repository Layer
    final warung = _repository.getWarungByName(warungName);
    final resolvedWarungName = warung != null ? warung.name : warungName;

    final index = _items.indexWhere(
      (item) => item.name == name && item.warungName == resolvedWarungName,
    );
    if (index >= 0) {
      final existing = _items[index];
      // Item lama tanpa ID produk ikut dilengkapi bila menu yang sama
      // ditambahkan lagi dari data backend
      _items[index] = existing.copyWith(
        quantity: existing.quantity + quantity,
        productId: existing.productId ?? productId,
        warungId: existing.warungId ?? warungId ?? warung?.id,
      );
    } else {
      _items.add(
        CartItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: name,
          portion: portion,
          price: price,
          imageUrl: imageUrl,
          warungName: resolvedWarungName,
          quantity: quantity,
          productId: productId,
          warungId: warungId ?? warung?.id,
        ),
      );
    }
    // TODO: [API Connection] Sinkronisasi data keranjang ke endpoint backend (POST /api/v1/cart/items)
    unawaited(_persist());
    notifyListeners();
    return true;
  }

  // Mengubah kuantitas item (+1 atau -1)
  void updateQuantity(String name, int delta, {String? warungName}) {
    final index = _items.indexWhere(
      (item) =>
          item.name == name &&
          (warungName == null || item.warungName == warungName),
    );
    if (index >= 0) {
      _items[index].quantity += delta;
      if (_items[index].quantity <= 0) {
        _items.removeAt(index);
      }
      // TODO: [API Connection] Update item quantity ke backend (PATCH /api/v1/cart/items/{id})
      unawaited(_persist());
      notifyListeners();
    }
  }

  // Menghapus item dari keranjang
  void removeItem(String name, {String? warungName}) {
    _items.removeWhere(
      (item) =>
          item.name == name &&
          (warungName == null || item.warungName == warungName),
    );
    // TODO: [API Connection] Hapus item keranjang di backend (DELETE /api/v1/cart/items/{id})
    unawaited(_persist());
    notifyListeners();
  }

  /// Melengkapi ID produk item keranjang lama (disimpan sebelum aplikasi
  /// mencatat productId) dari data toko backend yang sudah dimuat. Item hanya
  /// dihubungkan bila warung, nama menu, DAN harganya sama persis, agar menu
  /// contoh tidak tertukar dengan produk lain. Mengembalikan jumlah item yang
  /// berhasil dihubungkan.
  int linkMissingProductIds() {
    var linked = 0;
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (item.productId != null) continue;
      final warung = _repository.getWarungByName(item.warungName);
      if (warung == null || warung.id == null) continue;
      for (final menu in warung.menus) {
        if (menu.productId != null &&
            menu.name == item.name &&
            menu.price == item.price) {
          _items[i] = item.copyWith(
            productId: menu.productId,
            warungId: warung.id,
          );
          linked++;
          break;
        }
      }
    }
    if (linked > 0) {
      unawaited(_persist());
      notifyListeners();
    }
    return linked;
  }

  // Mengosongkan keranjang setelah transaksi selesai
  void clearCart() {
    _items.clear();
    // TODO: [API Connection] Bersihkan keranjang di backend (POST /api/v1/cart/clear)
    unawaited(_persist());
    notifyListeners();
  }

  Future<void> _persist() => LocalAppStorage.writeMapList(
    'cart_items_v1',
    _items.map((item) => item.toJson()).toList(),
  );
}
