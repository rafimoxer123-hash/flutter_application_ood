/// Platform non-web: tidak ada script yang perlu dimuat.
class MapsScriptLoader {
  MapsScriptLoader._();

  /// Selalu false di luar web.
  static bool get isLoaded => false;

  /// Selalu false di luar web.
  static bool get authFailed => false;

  /// Tidak dipakai di luar web; selesai tanpa melakukan apa-apa.
  static Future<void> load(
    String apiKey, {
    Duration timeout = const Duration(seconds: 15),
    void Function()? onAuthFailure,
  }) async {}
}
