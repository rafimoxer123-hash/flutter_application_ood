import 'package:flutter/foundation.dart';

import 'package:flutter_application_ood/features/cart/models/cart_item.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';

/// ============================================================================
/// VIEWMODEL: CartManager
/// State Management Keranjang Belanja berbasis ChangeNotifier (Singleton)
/// Terhubung dengan WarungRepository untuk validasi data menu & warung
/// ============================================================================
class CartManager extends ChangeNotifier {
  static final CartManager instance = CartManager._internal();
  CartManager._internal();

  // Dependensi ke Repository Layer
  final WarungRepository _repository = WarungRepository.instance;

  // Daftar item di keranjang (awalnya kosong sebelum pengguna memesan)
  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);

  bool get isEmpty => _items.isEmpty;

  int get totalItems => _items.fold(0, (sum, item) => sum + item.quantity);

  int get subtotal =>
      _items.fold(0, (sum, item) => sum + (item.price * item.quantity));

  // Ongkos kirim tetap jika ada pesanan (Rp8.000), Rp0 jika keranjang kosong
  int get deliveryFee => _items.isEmpty ? 0 : 8000;

  // Total bayar keseluruhan (Subtotal + Ongkos Kirim)
  int get totalPayment => _items.isEmpty ? 0 : subtotal + deliveryFee;

  // Cek jumlah porsi dari menu tertentu
  int getItemQuantity(String name) {
    final index = _items.indexWhere((item) => item.name == name);
    return index >= 0 ? _items[index].quantity : 0;
  }

  // Menambahkan item ke keranjang atau memperbarui jika sudah ada
  void addItem({
    required String name,
    required int price,
    String portion = 'Porsi · siap saji',
    String imageUrl = '',
    String warungName = 'Sego Liwet Bakar Kemangi',
    int quantity = 1,
  }) {
    if (quantity <= 0) return;

    // Validasi keberadaan warung melalui Repository Layer
    final warung = _repository.getWarungByName(warungName);
    final resolvedWarungName = warung != null ? warung.name : warungName;

    final index = _items.indexWhere((item) => item.name == name);
    if (index >= 0) {
      _items[index].quantity += quantity;
    } else {
      _items.add(
        CartItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: name,
          portion: portion,
          price: price,
          imageUrl: imageUrl,
          warungName: resolvedWarungName,
          quantity: quantity,
        ),
      );
    }
    // TODO: [API Connection] Sinkronisasi data keranjang ke endpoint backend (POST /api/v1/cart/items)
    notifyListeners();
  }

  // Mengubah kuantitas item (+1 atau -1)
  void updateQuantity(String name, int delta) {
    final index = _items.indexWhere((item) => item.name == name);
    if (index >= 0) {
      _items[index].quantity += delta;
      if (_items[index].quantity <= 0) {
        _items.removeAt(index);
      }
      // TODO: [API Connection] Update item quantity ke backend (PATCH /api/v1/cart/items/{id})
      notifyListeners();
    }
  }

  // Menghapus item dari keranjang
  void removeItem(String name) {
    _items.removeWhere((item) => item.name == name);
    // TODO: [API Connection] Hapus item keranjang di backend (DELETE /api/v1/cart/items/{id})
    notifyListeners();
  }

  // Mengosongkan keranjang setelah transaksi selesai
  void clearCart() {
    _items.clear();
    // TODO: [API Connection] Bersihkan keranjang di backend (POST /api/v1/cart/clear)
    notifyListeners();
  }
}
