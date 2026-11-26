import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Local mobile cache for the demo. Server data should replace this layer later.
class LocalAppStorage {
  LocalAppStorage._();

  static SharedPreferences? _preferences;

  static Future<void> initialize() async {
    _preferences ??= await SharedPreferences.getInstance();
  }

  static SharedPreferences get _store {
    final preferences = _preferences;
    if (preferences == null) {
      throw StateError('LocalAppStorage.initialize() must run first.');
    }
    return preferences;
  }

  static bool containsKey(String key) => _store.containsKey(key);

  static Map<String, dynamic>? readMap(String key) {
    final value = _store.getString(key);
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static List<Map<String, dynamic>>? readMapList(String key) {
    final value = _store.getString(key);
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on FormatException {
      return null;
    }
  }

  static List<String>? readStringList(String key) => _store.getStringList(key);

  static bool readBool(String key, {bool defaultValue = false}) =>
      _store.getBool(key) ?? defaultValue;

  static Future<void> writeMap(String key, Map<String, dynamic> value) =>
      _store.setString(key, jsonEncode(value));

  static Future<void> writeMapList(
    String key,
    List<Map<String, dynamic>> value,
  ) => _store.setString(key, jsonEncode(value));

  static Future<void> writeStringList(String key, List<String> value) =>
      _store.setStringList(key, value);

  static Future<void> writeBool(String key, bool value) =>
      _store.setBool(key, value);
}
