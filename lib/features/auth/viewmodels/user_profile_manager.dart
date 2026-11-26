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
  void updateProfile({required String name, required String phone}) {
    bool hasChanged = false;

    if (name.trim().isNotEmpty && name.trim() != _name) {
      _name = name.trim();
      hasChanged = true;
    }

    if (phone.trim().isNotEmpty && phone.trim() != _phone) {
      _phone = phone.trim();
      hasChanged = true;
    }

    if (hasChanged) {
      unawaited(_persist());
      notifyListeners();
    }
  }

  /// Memperbarui alamat pengiriman utama
  void updateAddress(String newAddress) {
    if (newAddress.trim().isNotEmpty && newAddress.trim() != _address) {
      _address = newAddress.trim();
      unawaited(_persist());
      notifyListeners();
    }
  }

  /// Menerima data pendaftaran baru dari RegisterPage
  void setRegisteredUser({
    required String name,
    required String phone,
    String? email,
  }) {
    if (name.trim().isNotEmpty) _name = name.trim();
    if (phone.trim().isNotEmpty) _phone = phone.trim();
    if (email != null && email.trim().isNotEmpty) _email = email.trim();
    unawaited(_persist());
    notifyListeners();
  }

  Future<void> _persist() => LocalAppStorage.writeMap('user_profile_v1', {
    'name': _name,
    'phone': _phone,
    'address': _address,
    'email': _email,
  });
}
