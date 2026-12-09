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

  /// Alamat contoh bawaan untuk pengguna baru (belum diganti pembeli).
  static const String defaultAddress = 'Jl. Veteran No. 12, Malang';

  // Data default profil pengguna baru
  String _name = 'Pengguna Baru';
  String _phone = '+62 812 0000 0000';
  String _address = defaultAddress;
  String _email = 'pengguna@pasarod.id';

  // Titik koordinat & patokan alamat pengiriman (opsional, dari pemilih peta
  // atau alamat tersimpan). Dikosongkan bila alamat diganti lewat teks biasa.
  double? _addressLat;
  double? _addressLng;
  String? _addressDetail;

  // Getters
  String get name => _name;
  String get phone => _phone;
  String get address => _address;
  String get email => _email;
  double? get addressLat => _addressLat;
  double? get addressLng => _addressLng;
  String? get addressDetail => _addressDetail;

  /// true bila alamat pengiriman memiliki titik koordinat yang valid.
  bool get hasAddressLocation => _addressLat != null && _addressLng != null;

  Future<void> loadFromStorage() async {
    final storedProfile = LocalAppStorage.readMap('user_profile_v1');
    if (storedProfile == null) return;

    _name = storedProfile['name'] as String? ?? _name;
    _phone = storedProfile['phone'] as String? ?? _phone;
    _address = storedProfile['address'] as String? ?? _address;
    _email = storedProfile['email'] as String? ?? _email;

    final lat = _readCoordinate(storedProfile['addressLat']);
    final lng = _readCoordinate(storedProfile['addressLng']);
    final pointValid = _isValidPoint(lat, lng);
    _addressLat = pointValid ? lat : null;
    _addressLng = pointValid ? lng : null;
    final detail = storedProfile['addressDetail'];
    _addressDetail = detail is String && detail.trim().isNotEmpty
        ? detail.trim()
        : null;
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

  /// Memperbarui alamat pengiriman utama (teks saja). Bila teks alamat
  /// berubah, titik koordinat & patokan lama dikosongkan karena tidak lagi
  /// sesuai dengan alamat baru.
  void updateAddress(String newAddress) {
    if (newAddress.trim().isNotEmpty && newAddress.trim() != _address) {
      _address = newAddress.trim();
      _addressLat = null;
      _addressLng = null;
      _addressDetail = null;
      unawaited(_persist());
      notifyListeners();
    }
  }

  /// Memperbarui alamat pengiriman beserta titik koordinat (dari peta/GPS
  /// atau alamat tersimpan) dan patokan opsional. Koordinat yang tidak valid
  /// atau tidak lengkap berpasangan diabaikan (disimpan kosong).
  void updateAddressWithLocation(
    String newAddress, {
    double? lat,
    double? lng,
    String? detail,
  }) {
    final trimmed = newAddress.trim();
    if (trimmed.isEmpty) return;

    final pointValid = _isValidPoint(lat, lng);
    final newLat = pointValid ? lat : null;
    final newLng = pointValid ? lng : null;
    final trimmedDetail = detail?.trim();
    final newDetail = trimmedDetail == null || trimmedDetail.isEmpty
        ? null
        : trimmedDetail;

    if (trimmed == _address &&
        newLat == _addressLat &&
        newLng == _addressLng &&
        newDetail == _addressDetail) {
      return;
    }

    _address = trimmed;
    _addressLat = newLat;
    _addressLng = newLng;
    _addressDetail = newDetail;
    unawaited(_persist());
    notifyListeners();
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
    'addressLat': _addressLat,
    'addressLng': _addressLng,
    'addressDetail': _addressDetail,
  });

  static double? _readCoordinate(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static bool _isValidPoint(double? lat, double? lng) =>
      lat != null &&
      lng != null &&
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180;
}
