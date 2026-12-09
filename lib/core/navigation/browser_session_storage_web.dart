import 'package:web/web.dart' as web;

/// Web: membungkus window.sessionStorage (bertahan saat refresh, hilang saat
/// tab ditutup). Galat penyimpanan (mis. mode privat/kuota penuh) diabaikan.
class BrowserSessionStorage {
  BrowserSessionStorage._();

  static bool get isAvailable => true;

  static String? read(String key) {
    try {
      return web.window.sessionStorage.getItem(key);
    } catch (_) {
      return null;
    }
  }

  static void write(String key, String value) {
    try {
      web.window.sessionStorage.setItem(key, value);
    } catch (_) {}
  }

  static void remove(String key) {
    try {
      web.window.sessionStorage.removeItem(key);
    } catch (_) {}
  }
}
