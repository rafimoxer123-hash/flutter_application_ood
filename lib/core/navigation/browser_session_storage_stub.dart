/// Platform non-web: tidak ada sessionStorage, jadi tidak ada yang disimpan.
class BrowserSessionStorage {
  BrowserSessionStorage._();

  static bool get isAvailable => false;

  static String? read(String key) => null;

  static void write(String key, String value) {}

  static void remove(String key) {}
}
