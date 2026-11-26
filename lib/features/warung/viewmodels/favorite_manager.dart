import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/local_app_storage.dart';

/// Local favorite state for mobile; replace writes with the shared API later.
class FavoriteManager extends ChangeNotifier {
  static final FavoriteManager instance = FavoriteManager._internal();
  FavoriteManager._internal();

  static const String _storageKey = 'favorite_warung_names_v1';
  final Set<String> _warungNames = {};

  List<String> get warungNames => List.unmodifiable(_warungNames);
  int get favoriteCount => _warungNames.length;

  bool isFavorite(String warungName) =>
      _warungNames.contains(warungName.trim());

  Future<void> loadFromStorage() async {
    final storedNames = LocalAppStorage.readStringList(_storageKey);
    if (storedNames != null) {
      _warungNames
        ..clear()
        ..addAll(
          storedNames.map((name) => name.trim()).where((n) => n.isNotEmpty),
        );
    }
    notifyListeners();
  }

  void toggleFavorite(String warungName) {
    final normalizedName = warungName.trim();
    if (normalizedName.isEmpty) return;

    if (!_warungNames.add(normalizedName)) {
      _warungNames.remove(normalizedName);
    }
    unawaited(_persist());
    notifyListeners();
  }

  void removeFavorite(String warungName) {
    if (_warungNames.remove(warungName.trim())) {
      unawaited(_persist());
      notifyListeners();
    }
  }

  Future<void> _persist() => LocalAppStorage.writeStringList(
    _storageKey,
    _warungNames.toList()..sort(),
  );
}
