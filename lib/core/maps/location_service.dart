import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Jenis kegagalan membaca lokasi, agar tampilan bisa memilih tindakan yang
/// tepat (pengaturan lokasi perangkat vs. pengaturan izin aplikasi).
enum LocationErrorKind {
  /// Layanan lokasi (GPS) perangkat mati, atau (web) sistem tidak mengizinkan
  /// browser membaca lokasi. Android: [LocationService.openLocationSettings].
  serviceDisabled,

  /// Izin lokasi belum diberikan, tetapi masih bisa diminta lagi.
  denied,

  /// Izin lokasi diblokir: hanya bisa diubah lewat pengaturan aplikasi
  /// ([LocationService.openSettings]) atau ikon gembok di browser.
  deniedForever,

  /// Lokasi tidak didapat dalam batas waktu.
  timeout,

  /// Penyebab lain: perangkat atau browser tidak dapat membaca lokasi.
  unavailable,
}

/// Galat mengambil lokasi perangkat; [message] siap ditampilkan ke pengguna
/// dan [kind] menunjukkan penyebabnya.
class LocationException implements Exception {
  final String message;
  final LocationErrorKind kind;

  const LocationException(
    this.message, {
    this.kind = LocationErrorKind.unavailable,
  });

  @override
  String toString() => message;
}

/// ============================================================================
/// LocationService: lokasi perangkat saat ini (paket geolocator).
///
/// Memeriksa layanan lokasi dan izin terlebih dahulu; izin diminta satu kali
/// per pemanggilan bila belum diberikan. Semua kegagalan dilempar sebagai
/// [LocationException] berbahasa Indonesia beserta [LocationErrorKind]-nya.
///
/// Web: dialog izin browser dimunculkan oleh pembacaan lokasi itu sendiri
/// (lihat [_readWithPrompt]), bukan oleh Geolocator.requestPermission().
/// ============================================================================
class LocationService {
  LocationService._();

  static final LocationService instance = LocationService._();

  /// Batas membaca lokasi setelah izin diberikan.
  static const Duration _timeout = Duration(seconds: 15);

  /// Web: batas longgar selama dialog izin browser mungkin masih terbuka.
  static const Duration _promptTimeout = Duration(seconds: 60);

  /// Web: jeda memeriksa apakah dialog izin sudah dijawab "Izinkan".
  static const Duration _promptPollInterval = Duration(milliseconds: 500);

  static const LocationSettings _settings = LocationSettings(
    accuracy: LocationAccuracy.high,
    timeLimit: _timeout,
  );

  static const String _disabledMessage =
      'Layanan lokasi (GPS) belum aktif. Aktifkan lokasi lalu coba lagi.';
  static const String _timeoutMessage =
      'Lokasi tidak ditemukan dalam 15 detik. Pastikan sinyal GPS/internet '
      'baik lalu coba lagi.';
  static const String _unavailableMessage =
      'Lokasi perangkat tidak dapat dibaca. Coba lagi atau pilih titik di peta.';
  static const String _promptTimeoutMessage =
      'Lokasi belum didapat. Pastikan akses lokasi untuk situs ini sudah '
      'diizinkan, lalu coba lagi.';
  static const String _webSystemBlockedMessage =
      'Browser belum dapat membaca lokasi. Pastikan layanan lokasi perangkat '
      'aktif dan diizinkan untuk browser ini, lalu coba lagi.';

  static String get _deniedMessage => kIsWeb
      ? 'Izin lokasi ditolak. Izinkan akses lokasi untuk situs ini lalu coba lagi.'
      : 'Izin lokasi ditolak. Izinkan akses lokasi untuk aplikasi ini lalu coba lagi.';

  static String get _deniedForeverMessage => kIsWeb
      ? 'Akses lokasi diblokir di browser. Izinkan lokasi lewat ikon gembok di '
            'bilah alamat, lalu coba lagi.'
      : 'Akses lokasi diblokir. Izinkan lokasi di Pengaturan aplikasi, lalu '
            'coba lagi.';

  /// Koordinat perangkat saat ini.
  Future<({double lat, double lng})> current() async {
    final promptOnWeb = await _ensurePermission();

    try {
      final position = promptOnWeb
          ? await _readWithPrompt()
          : await Geolocator.getCurrentPosition(locationSettings: _settings)
                .timeout(_timeout + const Duration(seconds: 2));
      return (lat: position.latitude, lng: position.longitude);
    } on TimeoutException {
      final last = await _lastKnown();
      if (last != null) return last;
      throw const LocationException(
        _timeoutMessage,
        kind: LocationErrorKind.timeout,
      );
    } on LocationServiceDisabledException {
      throw const LocationException(
        _disabledMessage,
        kind: LocationErrorKind.serviceDisabled,
      );
    } on PermissionDeniedException {
      throw await _deniedError();
    } on LocationException {
      rethrow;
    } catch (error) {
      debugPrint('LocationService: gagal membaca lokasi: $error');
      final last = await _lastKnown();
      if (last != null) return last;
      throw const LocationException(_unavailableMessage);
    }
  }

  /// Membuka pengaturan aplikasi (Android/iOS) agar izin lokasi bisa diubah.
  /// false bila tidak didukung (mis. di web).
  Future<bool> openSettings() async {
    if (kIsWeb) return false;
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  /// Membuka pengaturan lokasi perangkat (Android: halaman Lokasi) agar
  /// layanan lokasi/GPS bisa diaktifkan; iOS tidak mengizinkannya sehingga
  /// yang terbuka adalah pengaturan aplikasi. false bila tidak didukung
  /// (mis. di web) atau gagal dibuka.
  Future<bool> openLocationSettings() async {
    if (kIsWeb) return false;
    try {
      return await Geolocator.openLocationSettings();
    } catch (error) {
      debugPrint('LocationService: pengaturan lokasi gagal dibuka: $error');
      return false;
    }
  }

  /// Memastikan layanan lokasi aktif dan izin diberikan. true bila (web)
  /// izin belum dijawab, sehingga pembacaan lokasi berikutnya yang
  /// memunculkan dialog izin browser.
  Future<bool> _ensurePermission() async {
    bool enabled;
    try {
      enabled = await Geolocator.isLocationServiceEnabled();
    } catch (error) {
      debugPrint('LocationService: cek layanan lokasi gagal: $error');
      throw const LocationException('Lokasi tidak tersedia di perangkat ini.');
    }
    if (!enabled) {
      throw const LocationException(
        _disabledMessage,
        kind: LocationErrorKind.serviceDisabled,
      );
    }

    LocationPermission permission;
    try {
      permission = await Geolocator.checkPermission();
    } catch (error) {
      debugPrint('LocationService: cek izin gagal: $error');
      // Beberapa browser tidak mendukung Permissions API: dialog izin
      // dimunculkan oleh pembacaan lokasi.
      if (kIsWeb) return true;
      throw const LocationException(_unavailableMessage);
    }

    if (kIsWeb) {
      switch (permission) {
        case LocationPermission.whileInUse:
        case LocationPermission.always:
          return false;
        case LocationPermission.deniedForever:
          throw LocationException(
            _deniedForeverMessage,
            kind: LocationErrorKind.deniedForever,
          );
        case LocationPermission.denied: // status "prompt": belum dijawab
        case LocationPermission.unableToDetermine: // tanpa Permissions API
          return true;
      }
    }

    if (permission == LocationPermission.denied) {
      try {
        permission = await Geolocator.requestPermission();
      } on PermissionRequestInProgressException {
        throw const LocationException(
          'Permintaan izin lokasi masih terbuka. Jawab dialog izin terlebih dahulu.',
          kind: LocationErrorKind.denied,
        );
      } catch (error) {
        debugPrint('LocationService: minta izin gagal: $error');
        throw LocationException(_deniedMessage, kind: LocationErrorKind.denied);
      }
    }

    switch (permission) {
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        return false;
      case LocationPermission.denied:
        throw LocationException(_deniedMessage, kind: LocationErrorKind.denied);
      case LocationPermission.deniedForever:
        throw LocationException(
          _deniedForeverMessage,
          kind: LocationErrorKind.deniedForever,
        );
      case LocationPermission.unableToDetermine:
        throw const LocationException(_unavailableMessage);
    }
  }

  /// Web, izin belum dijawab: pembacaan lokasi ini yang memunculkan dialog
  /// izin browser.
  ///
  /// Geolocator.requestPermission() di web (geolocator_web) hanyalah
  /// getCurrentPosition tanpa batas waktu yang mengubah SEMUA galat menjadi
  /// deniedForever, termasuk "lokasi tidak tersedia" setelah pengguna menekan
  /// Izinkan. Membaca lokasi langsung menjaga penyebab galat yang sebenarnya
  /// (ditolak, diblokir, tidak tersedia, waktu habis) dan cukup sekali jalan.
  ///
  /// Batas waktu: batas bawaan browser tidak bisa diandalkan (geolocator_web
  /// mengirim timeLimit dalam mikrodetik sebagai milidetik), dan batas 15 detik
  /// sejak awal akan memotong pengguna yang masih membaca dialog. Jadi selama
  /// dialog mungkin masih terbuka berlaku batas longgar [_promptTimeout];
  /// begitu Permissions API melaporkan izin diberikan, sisa waktunya menjadi
  /// batas normal [_timeout]. Browser yang tidak melaporkan status izin tetap
  /// memakai batas longgar.
  Future<Position> _readWithPrompt() {
    final completer = Completer<Position>();
    Timer? deadline;
    Timer? poll;
    var checking = false;

    void finish(void Function() complete) {
      if (completer.isCompleted) return;
      deadline?.cancel();
      poll?.cancel();
      complete();
    }

    unawaited(
      Future<Position>.sync(
        () => Geolocator.getCurrentPosition(locationSettings: _settings),
      ).then<void>(
        (position) => finish(() => completer.complete(position)),
        onError: (Object error, StackTrace stack) =>
            finish(() => completer.completeError(error, stack)),
      ),
    );

    deadline = Timer(
      _promptTimeout,
      () => finish(
        () => completer.completeError(
          const LocationException(
            _promptTimeoutMessage,
            kind: LocationErrorKind.timeout,
          ),
        ),
      ),
    );

    poll = Timer.periodic(_promptPollInterval, (_) async {
      if (checking || completer.isCompleted) return;
      checking = true;
      final status = await _permissionStatus();
      checking = false;
      if (completer.isCompleted) return;
      if (status == LocationPermission.whileInUse ||
          status == LocationPermission.always) {
        // Izin baru saja diberikan: mulai hitung batas normal 15 detik
        poll?.cancel();
        deadline?.cancel();
        deadline = Timer(
          _timeout,
          () => finish(
            () => completer.completeError(
              TimeoutException('Lokasi tidak didapat setelah izin.', _timeout),
            ),
          ),
        );
      } else if (status == null ||
          status == LocationPermission.unableToDetermine) {
        // Browser tidak melaporkan status izin: cukup batas longgar
        poll?.cancel();
      }
    });

    return completer.future;
  }

  /// Pembacaan lokasi ditolak: status izin dicek ulang agar pesannya tepat
  /// (ditolak/ditutup, diblokir, atau ditolak oleh sistem).
  Future<LocationException> _deniedError() async {
    switch (await _permissionStatus()) {
      case LocationPermission.deniedForever:
        return LocationException(
          _deniedForeverMessage,
          kind: LocationErrorKind.deniedForever,
        );
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        // Izin situs/aplikasi ada, tetapi sistem tetap menolak (mis. layanan
        // lokasi perangkat dimatikan untuk browser).
        return kIsWeb
            ? const LocationException(
                _webSystemBlockedMessage,
                kind: LocationErrorKind.serviceDisabled,
              )
            : const LocationException(_unavailableMessage);
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
      case null:
        return LocationException(
          _deniedMessage,
          kind: LocationErrorKind.denied,
        );
    }
  }

  /// Status izin saat ini; null bila tidak dapat dibaca.
  Future<LocationPermission?> _permissionStatus() async {
    try {
      return await Geolocator.checkPermission();
    } catch (_) {
      return null;
    }
  }

  /// Lokasi terakhir yang diketahui (bukan di web); null bila tidak ada.
  Future<({double lat, double lng})?> _lastKnown() async {
    if (kIsWeb) return null;
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last == null) return null;
      return (lat: last.latitude, lng: last.longitude);
    } catch (_) {
      return null;
    }
  }
}
