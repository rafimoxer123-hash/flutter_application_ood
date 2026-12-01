import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/local_app_storage.dart';

/// ============================================================================
/// VIEWMODEL: UserProfileManager
/// State Management Data Profil Pengguna berbasis ChangeNotifier (Singleton)
/// Menyimpan data nama, nomor telepon, alamat utama, dan inisial avatar
/// ============================================================================
class UserProfileManager extends ChangeNotifier {
  static final UserProfileManager instance = UserProfileManager._internal();
  UserProfileManager._internal();

  // Data default profil pengguna baru
  String _name = 'Pengguna Baru';
  String _phone = '+62 812 0000 0000';
  String _address = 'Jl. Veteran No. 12, Malang';
  String _email = 'pengguna@pasarod.id';

  // Getters
  String get name => _name;
  String get phone => _phone;
  String get address => _address;
  String get email => _email;

  Future<void> loadFromStorage() async {
    final storedProfile = LocalAppStorage.readMap('user_profile_v1');
    if (storedProfile == null) return;

    _name = storedProfile['name'] as String? ?? _name;
    _phone = storedProfile['phone'] as String? ?? _phone;
    _address = storedProfile['address'] as String? ?? _address;
    _email = storedProfile['email'] as String? ?? _email;
    notifyListeners();
  }

  /// Menghitung inisial avatar lingkaran secara otomatis
  /// Contoh:
  /// - "Pengguna Baru" -> "PB"
  /// - "Lionel Messi"  -> "LM"
  /// - "Ahmad Dahlan"  -> "AD"
  /// - "Rafi"          -> "RA"
  /// - ""              -> "PB"
  String get initials {
    final trimmed = _name.trim();
    if (trimmed.isEmpty) return 'PB';

    final parts = trimmed
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'PB';

    if (parts.length == 1) {
      final word = parts[0];
      return word.length >= 2
          ? word.substring(0, 2).toUpperCase()
          : word.toUpperCase();
    }

    final first = parts[0][0];
    final second = parts[1][0];
    return '$first$second'.toUpperCase();
  }

  /// Memperbarui nama dan nomor telepon dari modal Edit Profil
  Future<void> updateProfile({
    required String name,
    required String phone,
  }) async {
    final oldName = _name;
    final oldPhone = _phone;
    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();

    if (trimmedName.isEmpty || trimmedPhone.isEmpty) return;
    if (trimmedName == _name && trimmedPhone == _phone) return;

    _name = trimmedName;
    _phone = trimmedPhone;
    try {
      await _persist();
    } catch (_) {
      _name = oldName;
      _phone = oldPhone;
      rethrow;
    }
    notifyListeners();
  }

  /// Memperbarui alamat pengiriman utama
  void updateAddress(String newAddress) {
    if (newAddress.trim().isNotEmpty && newAddress.trim() != _address) {
      _address = newAddress.trim();
      unawaited(_persist());
      notifyListeners();
    }
  }

  /// Memperbarui profil lokal setelah pembeli berhasil masuk atau diverifikasi.
  Future<void> setRegisteredUser({
    required String name,
    required String phone,
    String? email,
  }) async {
    final oldName = _name;
    final oldPhone = _phone;
    final oldEmail = _email;

    if (name.trim().isNotEmpty) _name = name.trim();
    if (phone.trim().isNotEmpty) _phone = phone.trim();
    if (email != null && email.trim().isNotEmpty) _email = email.trim();
    try {
      await _persist();
    } catch (_) {
      _name = oldName;
      _phone = oldPhone;
      _email = oldEmail;
      rethrow;
    }
    notifyListeners();
  }

  Future<void> _persist() => LocalAppStorage.writeMap('user_profile_v1', {
    'name': _name,
    'phone': _phone,
    'address': _address,
    'email': _email,
  });
}
