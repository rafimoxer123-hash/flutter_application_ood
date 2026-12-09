import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_ood/core/maps/geo_service.dart';
import 'package:flutter_application_ood/core/maps/location_service.dart';
import 'package:flutter_application_ood/core/maps/maps_config.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/services/address_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

const Color _primaryGreen = Color(0xFF16392A);
const Color _background = Color(0xFFF9F8F3);
const Color _textDark = Color(0xFF1E232A);
const Color _textMuted = Color(0xFF78716C);
const Color _border = Color(0xFFE5E2D9);
const Color _softGreen = Color(0xFFF1F8F4);
const Color _warnBackground = Color(0xFFFFF7E6);
const Color _warnBorder = Color(0xFFF1D9A6);
const Color _warnText = Color(0xFF7A4E00);

enum _MapStatus { checking, ready, unavailable }

/// ============================================================================
/// AddressPickerPage: memilih alamat pengiriman lewat Google Maps.
///
/// - Pin tetap di tengah peta; saat peta berhenti digeser, alamat di titik pin
///   dicari (reverse geocode lewat backend) dan ditampilkan langsung. Tombol
///   simpan menunggu sampai alamat yang tampil milik posisi pin terbaru.
/// - Kolom pencarian di atas memakai saran alamat Google (lewat backend).
/// - Tombol "Lokasi saya" memindahkan peta ke lokasi perangkat.
/// - Web: kontrol yang melayang di atas peta dibungkus [PointerInterceptor]
///   agar klik/geseran padanya tidak diterima peta (HtmlElementView).
/// - Bila peta belum bisa dimuat (mis. kunci API belum diatur), halaman tetap
///   bisa dipakai: lokasi GPS, pencarian, atau mengetik alamat manual.
///
/// Hasil: teks alamat yang dipilih (Navigator.pop), null bila dibatalkan.
/// Alamat juga disimpan ke akun (bila login) dan ke [UserProfileManager].
/// ============================================================================
class AddressPickerPage extends StatefulWidget {
  const AddressPickerPage({super.key});

  /// Membuka pemilih alamat; mengembalikan teks alamat atau null bila batal.
  static Future<String?> open(BuildContext context) => Navigator.of(context)
      .push<String>(
        MaterialPageRoute<String>(builder: (_) => const AddressPickerPage()),
      );

  @override
  State<AddressPickerPage> createState() => _AddressPickerPageState();
}

class _AddressPickerPageState extends State<AddressPickerPage> {
  static const List<String> _labels = ['Rumah', 'Kantor', 'Kos', 'Lainnya'];
  static const String _otherLabel = 'Lainnya';
  static const double _zoom = 17;
  static const Duration _idleDelay = Duration(milliseconds: 400);
  static const Duration _searchDelay = Duration(milliseconds: 300);

  /// Cadangan bila peta tidak (atau terlambat) melaporkan kamera diam setelah
  /// tampil: alamat untuk titik awal tetap dicari.
  static const Duration _initialLookupDelay = Duration(seconds: 2);

  /// Geseran pin di bawah jarak ini (meter) tidak memicu pencarian ulang.
  static const double _minLookupDistance = 3;

  // Status peta ---------------------------------------------------------------
  _MapStatus _mapStatus = _MapStatus.checking;
  bool _mapSkipped = false;
  int _prepareSeq = 0;
  GoogleMapController? _mapController;
  CameraPosition? _initialCamera;
  bool _cameraMoving = false;
  Timer? _idleTimer;

  // Titik & alamat ------------------------------------------------------------
  /// Titik alamat yang dipilih: pusat peta, lokasi GPS, atau hasil pencarian.
  LatLng? _point;

  /// Titik yang pencarian alamatnya sudah selesai (alamat yang tampil milik
  /// titik ini), agar geseran kecil tidak memicu pencarian ulang.
  LatLng? _lookedUpPoint;

  /// Titik yang alamatnya sedang dicari (selama [_resolving]).
  LatLng? _resolvingPoint;
  int _lookupSeq = 0;
  bool _resolving = false;

  /// Mode peta: true sejak peta mulai digeser sampai alamat untuk posisi pin
  /// yang baru selesai dicari (atau geserannya terlalu kecil untuk dicari
  /// ulang). Selama itu alamat yang tampil masih milik titik lama, jadi
  /// tombol simpan dinonaktifkan.
  bool _lookupPending = false;

  /// Tujuan kamera yang diminta sebelum peta selesai dibuat.
  LatLng? _pendingCameraTarget;
  String? _resolveMessage;

  /// Alamat hasil pencarian titik bila pengguna sudah mengetik alamat sendiri
  /// (tidak menimpa ketikan; ditawarkan lewat tombol "Pakai").
  String? _suggestedAddress;
  String? _placeName;
  final TextEditingController _addressController = TextEditingController();
  bool _editingAddress = false;
  bool _addressTypedByUser = false;

  // Pencarian -----------------------------------------------------------------
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _searchTimer;
  String? _sessionToken;
  int _searchSeq = 0;
  bool _searching = false;
  bool _loadingPlace = false;
  List<PlaceSuggestion> _suggestions = const [];
  String? _searchMessage;

  bool _locating = false;

  // Formulir ------------------------------------------------------------------
  String _label = _labels.first;
  final TextEditingController _customLabelController = TextEditingController();
  final TextEditingController _detailController = TextEditingController();
  bool _saving = false;

  bool get _mapMode => _mapStatus == _MapStatus.ready;

  bool get _hasSearchPanel => _suggestions.isNotEmpty || _searchMessage != null;

  bool get _canSave =>
      !_saving &&
      !_resolving &&
      !_loadingPlace &&
      !_locating &&
      !(_mapMode && (_cameraMoving || _lookupPending)) &&
      _addressController.text.trim().isNotEmpty;

  LatLng get _marketPoint {
    final market = MapsConfig.instance.market;
    return LatLng(market.lat, market.lng);
  }

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocusChanged);
    MapsConfig.instance.addListener(_onMapsConfigChanged);
    unawaited(_prepareMaps());
  }

  @override
  void dispose() {
    MapsConfig.instance.removeListener(_onMapsConfigChanged);
    _searchFocus.removeListener(_onSearchFocusChanged);
    _idleTimer?.cancel();
    _searchTimer?.cancel();
    _addressController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    _customLabelController.dispose();
    _detailController.dispose();
    super.dispose();
  }

  // Persiapan peta ------------------------------------------------------------

  Future<void> _prepareMaps() async {
    final seq = ++_prepareSeq;
    if (_mapStatus != _MapStatus.checking) {
      setState(() {
        _mapStatus = _MapStatus.checking;
        _mapSkipped = false;
      });
    }

    var ready = false;
    try {
      ready = await MapsConfig.instance.ensureReady();
    } catch (error) {
      debugPrint('AddressPickerPage: peta gagal disiapkan: $error');
    }
    if (!mounted || seq != _prepareSeq) return;
    setState(() {
      if (ready) {
        _enterMapMode();
      } else {
        _enterManualMode();
      }
    });
    // Biasanya didahului onCameraIdle pertama, yang menggantikan jadwal ini
    if (ready && _lookupPending) _scheduleLookup(_initialLookupDelay);
  }

  /// Dipanggil di dalam setState.
  void _enterMapMode() {
    final profile = UserProfileManager.instance;
    var start = _point;
    if (start == null && profile.hasAddressLocation) {
      start = LatLng(profile.addressLat!, profile.addressLng!);
      if (_addressController.text.trim().isEmpty) {
        // Titik awal = alamat aktif: tampilkan teksnya tanpa mencari ulang
        _setAddressText(profile.address);
        _addressTypedByUser = false;
        _lookedUpPoint = start;
      }
    }
    start ??= _marketPoint;

    _point = start;
    _initialCamera = CameraPosition(target: start, zoom: _zoom);
    _mapController = null;
    _pendingCameraTarget = null;
    _idleTimer?.cancel();
    _cameraMoving = false;
    // Alamat yang tampil belum milik titik awal: simpan menunggu pencarian
    // pertama (saat kamera peta diam)
    _lookupPending = !_isNear(_lookedUpPoint, start);
    _editingAddress = _addressTypedByUser || _resolveMessage != null;
    _mapStatus = _MapStatus.ready;
  }

  /// Dipanggil di dalam setState.
  void _enterManualMode() {
    _idleTimer?.cancel();
    _mapController = null;
    _pendingCameraTarget = null;
    if (_lookupPending && !_resolving) {
      // Alamat untuk posisi pin terakhir belum dicari: pakai titik milik
      // alamat yang tampil agar teks dan koordinat tetap cocok
      _point = _lookedUpPoint;
    }
    _cameraMoving = false;
    _lookupPending = false;
    // Titik pusat peta tanpa alamat tidak berarti apa-apa bagi pengguna
    if (_addressController.text.trim().isEmpty) {
      _point = null;
      _lookedUpPoint = null;
    }
    _mapStatus = _MapStatus.unavailable;
  }

  void _useManualWithoutMap() {
    _prepareSeq++;
    setState(() {
      _mapSkipped = true;
      _enterManualMode();
    });
  }

  /// Google dapat menolak kunci setelah peta tampil (web): beralih ke mode
  /// tanpa peta agar halaman tetap bisa dipakai.
  void _onMapsConfigChanged() {
    if (!mounted || _mapStatus != _MapStatus.ready) return;
    final config = MapsConfig.instance;
    if (!config.mapsReady && config.unavailableReason != null) {
      setState(_enterManualMode);
    }
  }

  // Kamera & pencarian alamat di titik pin -------------------------------------

  void _onMapCreated(GoogleMapController controller) {
    if (!mounted || !_mapMode) return;
    _mapController = controller;
    final target = _pendingCameraTarget;
    if (target != null) {
      _pendingCameraTarget = null;
      unawaited(_moveCamera(target));
    }
  }

  /// Peta mulai/sedang digeser: alamat yang tampil belum tentu milik titik
  /// pin lagi. Pencarian yang masih berjalan untuk titik lama diabaikan dan
  /// tombol simpan menunggu alamat untuk posisi pin yang baru.
  void _onCameraMoveStarted() {
    if (!mounted || !_mapMode) return;
    _idleTimer?.cancel();
    if (_cameraMoving && _lookupPending && !_resolving) return;
    _lookupSeq++;
    setState(() {
      _cameraMoving = true;
      _lookupPending = true;
      _resolving = false;
      _resolvingPoint = null;
    });
  }

  void _onCameraMove(CameraPosition position) {
    if (!mounted || !_mapMode) return;
    _point = position.target;
    // Juga di sini, bila onCameraMoveStarted tidak terkirim
    _onCameraMoveStarted();
  }

  void _onCameraIdle() {
    if (!mounted || !_mapMode) return;
    setState(() {
      _cameraMoving = false;
      // Alamat dicocokkan dulu dengan posisi pin terakhir (dicari ulang, atau
      // tetap dipakai bila geserannya kecil) sebelum boleh disimpan
      _lookupPending = true;
    });
    _scheduleLookup();
  }

  /// Mencari alamat titik pin setelah [delay]; batal bila peta digeser lagi.
  void _scheduleLookup([Duration delay = _idleDelay]) {
    _idleTimer?.cancel();
    _idleTimer = Timer(delay, () {
      if (mounted && _mapMode && !_cameraMoving) unawaited(_lookupPin());
    });
  }

  Future<void> _lookupPin() async {
    final target = _point;
    if (target == null) {
      _settleLookup();
      return;
    }
    if (_resolving) {
      // Alamat untuk titik ini sedang dicari: tunggu hasilnya
      if (_isNear(_resolvingPoint, target)) return;
    } else if (_isNear(_lookedUpPoint, target)) {
      // Geseran terlalu kecil: alamat yang tampil masih milik titik pin
      _settleLookup();
      return;
    }
    await _resolveAddress(target);
  }

  /// Alamat yang tampil sudah milik posisi pin: tombol simpan boleh aktif.
  void _settleLookup() {
    if (mounted && _lookupPending) setState(() => _lookupPending = false);
  }

  Future<void> _resolveAddress(LatLng target) async {
    final seq = ++_lookupSeq;
    setState(() {
      _resolving = true;
      _resolvingPoint = target;
    });

    String? address;
    String? failure;
    try {
      final place = await GeoService.instance.reverseGeocode(
        target.latitude,
        target.longitude,
      );
      address = place.address;
    } on GeoException catch (error) {
      failure = error.message;
    } catch (error) {
      debugPrint('AddressPickerPage: reverse geocode gagal: $error');
      failure = 'Alamat untuk titik ini belum dapat dicari.';
    }
    // Diabaikan bila titik sudah berganti selama alamat dicari (peta digeser,
    // hasil pencarian dipilih, dsb.)
    if (!mounted || seq != _lookupSeq) return;

    setState(() {
      _resolving = false;
      _resolvingPoint = null;
      _lookedUpPoint = target;
      _lookupPending = false;
      _placeName = null;
      if (address != null) {
        _applyFoundAddress(address);
      } else {
        _resolveMessage = failure;
        _suggestedAddress = null;
        if (!_addressTypedByUser) {
          // Tetap bisa disimpan: koordinat sebagai teks, boleh dilengkapi
          _setAddressText(_coordinateText(target));
          _editingAddress = true;
        }
      }
    });
  }

  /// Dipanggil di dalam setState.
  void _applyFoundAddress(String address) {
    _resolveMessage = null;
    final typed = _addressController.text.trim();
    if (_addressTypedByUser && typed.isNotEmpty) {
      _suggestedAddress = address.trim() == typed ? null : address;
      return;
    }
    _suggestedAddress = null;
    _addressTypedByUser = false;
    _setAddressText(address);
    _editingAddress = false;
  }

  /// Membatalkan pencarian alamat titik yang sedang berjalan/terjadwal.
  /// Dipanggil di dalam setState, saat titik & alamat diatur langsung.
  void _cancelLookup() {
    _idleTimer?.cancel();
    _lookupSeq++;
    _resolving = false;
    _resolvingPoint = null;
    _lookupPending = false;
  }

  void _retryLookup() {
    final target = _point;
    if (target != null) unawaited(_resolveAddress(target));
  }

  void _useSuggestedAddress() {
    final suggested = _suggestedAddress;
    if (suggested == null) return;
    setState(() {
      _setAddressText(suggested);
      _addressTypedByUser = false;
      _suggestedAddress = null;
      _editingAddress = false;
    });
  }

  void _onAddressChanged(String value) {
    setState(() {
      _addressTypedByUser = value.trim().isNotEmpty;
      _placeName = null;
    });
  }

  void _setAddressText(String text) {
    _addressController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _moveCamera(LatLng target) async {
    final controller = _mapController;
    if (controller == null) {
      // Peta belum selesai dibuat: kamera dipindah di _onMapCreated
      _pendingCameraTarget = target;
      return;
    }
    try {
      await controller.animateCamera(CameraUpdate.newLatLngZoom(target, _zoom));
    } catch (error) {
      debugPrint('AddressPickerPage: kamera gagal dipindah: $error');
    }
  }

  void _clearPoint() {
    setState(() {
      _cancelLookup();
      _point = null;
      _lookedUpPoint = null;
      _suggestedAddress = null;
      _resolveMessage = null;
    });
  }

  // Pencarian alamat (autocomplete) ---------------------------------------------

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onSearchChanged(String value) {
    _searchTimer?.cancel();
    final query = value.trim();
    if (query.length < 2) {
      _searchSeq++;
      setState(() {
        _suggestions = const [];
        _searchMessage = null;
        _searching = false;
      });
      return;
    }
    // Satu token per sesi pencarian (berakhir saat detail tempat diambil)
    _sessionToken ??= GeoService.instance.newSessionToken();
    setState(() {});
    _searchTimer = Timer(_searchDelay, () {
      if (mounted) unawaited(_runAutocomplete(query));
    });
  }

  Future<void> _runAutocomplete(String query) async {
    final token = _sessionToken ??= GeoService.instance.newSessionToken();
    final bias = _point ?? _marketPoint;
    final seq = ++_searchSeq;
    setState(() {
      _searching = true;
      _searchMessage = null;
    });

    try {
      final results = await GeoService.instance.autocomplete(
        query,
        sessionToken: token,
        biasLat: bias.latitude,
        biasLng: bias.longitude,
      );
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _searching = false;
        _suggestions = results;
        _searchMessage = results.isEmpty
            ? 'Alamat tidak ditemukan. Coba kata kunci lain.'
            : null;
      });
    } catch (error) {
      if (!mounted || seq != _searchSeq) return;
      if (error is! GeoException) {
        debugPrint('AddressPickerPage: autocomplete gagal: $error');
      }
      setState(() {
        _searching = false;
        _suggestions = const [];
        _searchMessage = error is GeoException
            ? error.message
            : 'Pencarian alamat gagal. Coba lagi.';
      });
    }
  }

  void _clearSearch() {
    _searchTimer?.cancel();
    _searchSeq++;
    _searchController.clear();
    setState(() {
      _suggestions = const [];
      _searchMessage = null;
      _searching = false;
    });
  }

  /// Menutup pencarian (mis. peta ditekan atau "Lokasi saya"). Pencarian yang
  /// masih menunggu jeda atau sedang berjalan selalu dibatalkan, juga saat
  /// panel saran belum tampil, agar hasilnya tidak memunculkan panel (dan
  /// menyembunyikan kartu alamat) setelah pengguna beralih.
  void _dismissSearch() {
    if (!mounted) return;
    _searchFocus.unfocus();
    _searchTimer?.cancel();
    _searchSeq++;
    if (!_hasSearchPanel && !_searching) return;
    setState(() {
      _suggestions = const [];
      _searchMessage = null;
      _searching = false;
    });
  }

  Future<void> _selectSuggestion(PlaceSuggestion suggestion) async {
    if (_loadingPlace) return;
    final token = _sessionToken ?? GeoService.instance.newSessionToken();
    _sessionToken = null;
    _searchTimer?.cancel();
    _searchSeq++;
    _searchFocus.unfocus();
    setState(() {
      _suggestions = const [];
      _searchMessage = null;
      _searching = false;
      _loadingPlace = true;
    });

    try {
      final place = await GeoService.instance.placeDetails(
        suggestion.placeId,
        sessionToken: token,
      );
      if (!mounted) return;
      final target = LatLng(place.lat, place.lng);
      setState(() {
        _cancelLookup();
        _loadingPlace = false;
        _point = target;
        _lookedUpPoint = target;
        _placeName = _placeTitle(place, suggestion);
        _resolveMessage = null;
        _suggestedAddress = null;
        // Pilihan eksplisit dari pencarian menggantikan teks sebelumnya
        _addressTypedByUser = false;
        _setAddressText(place.address);
        _editingAddress = false;
        _searchController.clear();
      });
      if (_mapMode) await _moveCamera(target);
    } catch (error) {
      if (!mounted) return;
      if (error is! GeoException) {
        debugPrint('AddressPickerPage: detail tempat gagal: $error');
      }
      setState(() => _loadingPlace = false);
      _showSnack(
        error is GeoException
            ? error.message
            : 'Detail alamat belum dapat dimuat. Coba lagi.',
      );
    }
  }

  // Lokasi perangkat ------------------------------------------------------------

  Future<void> _useMyLocation() async {
    if (_locating) return;
    _dismissSearch();
    setState(() => _locating = true);
    try {
      final position = await LocationService.instance.current();
      if (!mounted) return;
      final target = LatLng(position.lat, position.lng);
      setState(() => _locating = false);
      if (_mapMode) {
        // Pin = pusat peta: alamat dicari otomatis saat kamera berhenti
        // (onCameraIdle). Bila peta belum selesai dibuat, kamera dipindah
        // begitu peta siap.
        await _moveCamera(target);
      } else {
        setState(() {
          _cancelLookup();
          _point = target;
        });
        await _resolveAddress(target);
      }
    } on LocationException catch (error) {
      if (!mounted) return;
      setState(() => _locating = false);
      _showSnack(error.message, action: _locationFixAction(error.kind));
    } catch (error) {
      debugPrint('AddressPickerPage: lokasi gagal: $error');
      if (!mounted) return;
      setState(() => _locating = false);
      _showSnack('Lokasi perangkat tidak dapat dibaca. Coba lagi.');
    }
  }

  /// Tombol pada pesan galat lokasi sesuai penyebabnya: layanan lokasi (GPS)
  /// mati -> pengaturan lokasi perangkat; izin ditolak/diblokir -> pengaturan
  /// aplikasi. Penyebab lain tidak terbantu halaman pengaturan. Web: izin
  /// diatur lewat ikon gembok browser, jadi tanpa tombol.
  SnackBarAction? _locationFixAction(LocationErrorKind kind) {
    if (kIsWeb) return null;
    final Future<bool> Function()? open = switch (kind) {
      LocationErrorKind.serviceDisabled =>
        LocationService.instance.openLocationSettings,
      LocationErrorKind.denied ||
      LocationErrorKind.deniedForever => LocationService.instance.openSettings,
      LocationErrorKind.timeout || LocationErrorKind.unavailable => null,
    };
    if (open == null) return null;
    return SnackBarAction(
      label: 'Pengaturan',
      textColor: Colors.white,
      onPressed: () => unawaited(_openLocationFix(open, kind)),
    );
  }

  Future<void> _openLocationFix(
    Future<bool> Function() open,
    LocationErrorKind kind,
  ) async {
    final opened = await open();
    if (opened || !mounted) return;
    _showSnack(
      kind == LocationErrorKind.serviceDisabled
          ? 'Pengaturan lokasi tidak dapat dibuka. Aktifkan lokasi (GPS) lewat '
                'pengaturan perangkat, lalu coba lagi.'
          : 'Pengaturan aplikasi tidak dapat dibuka. Izinkan akses lokasi lewat '
                'pengaturan perangkat, lalu coba lagi.',
    );
  }

  // Simpan ------------------------------------------------------------------------

  /// null bila nama alamat kustom terlalu pendek.
  String? _labelForSave() {
    if (_label != _otherLabel) return _label;
    final custom = AddressApiService.sanitizeText(
      _customLabelController.text,
      maxLength: AddressApiService.maxLabelLength,
    );
    if (custom.isEmpty) return _otherLabel;
    if (custom.length < 2) return null;
    return custom;
  }

  Future<void> _save() async {
    // Juga dicek di sini: tombol dari frame sebelumnya bisa masih ditekan
    // tepat saat peta mulai digeser
    if (!_canSave) return;
    FocusScope.of(context).unfocus();

    // Teks dibersihkan agar lolos validasi backend (alamat & pesanan)
    final address = AddressApiService.sanitizeText(
      _addressController.text,
      maxLength: AddressApiService.maxAlamatLength,
    );
    if (address.length < 5) {
      _showSnack(
        'Alamat terlalu pendek. Tulis minimal 5 karakter, mis. nama jalan '
        'dan nomor rumah.',
      );
      return;
    }
    final label = _labelForSave();
    if (label == null) {
      _showSnack('Nama alamat minimal 2 karakter (huruf atau angka).');
      return;
    }
    final detail = AddressApiService.sanitizeText(
      _detailController.text,
      maxLength: AddressApiService.maxDetailLength,
    );
    final point = _point;

    setState(() => _saving = true);
    var savedToAccount = false;
    if (AuthSession.instance.isAuthenticated) {
      String? failure;
      try {
        await AddressApiService.instance.add(
          label: label,
          alamat: address,
          detail: detail.isEmpty ? null : detail,
          lat: point?.latitude,
          lng: point?.longitude,
          utama: true,
        );
        savedToAccount = true;
      } on ApiException catch (error) {
        failure = error.message;
      } catch (error) {
        debugPrint('AddressPickerPage: simpan alamat gagal: $error');
        failure = 'Alamat belum dapat disimpan ke akun. Coba lagi nanti.';
      }
      if (!mounted) return;
      if (failure != null) {
        setState(() => _saving = false);
        final useAnyway = await _confirmUseWithoutSaving(failure);
        if (!mounted || !useAnyway) return;
      }
    }

    UserProfileManager.instance.updateAddressWithLocation(
      address,
      lat: point?.latitude,
      lng: point?.longitude,
      detail: detail,
    );
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop(address);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          savedToAccount
              ? 'Alamat disimpan ke akun dan dipakai untuk pengiriman.'
              : 'Alamat pengiriman diperbarui.',
        ),
        backgroundColor: _primaryGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<bool> _confirmUseWithoutSaving(String message) async {
    final result = await showDialog<bool>(
      context: context,
      // Web: PointerInterceptor menahan semua klik selama dialog terbuka agar
      // tidak diterima peta di bawahnya, termasuk klik di luar dialog. Jadi
      // dialog hanya ditutup lewat tombolnya (atau tombol kembali), sama di
      // semua platform.
      barrierDismissible: false,
      builder: (dialogContext) => PointerInterceptor(
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Alamat belum tersimpan',
            style: GoogleFonts.plusJakartaSans(
              color: _textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            '$message\n\nAlamat ini tetap bisa dipakai untuk pengiriman tanpa '
            'disimpan ke akun.',
            style: GoogleFonts.plusJakartaSans(
              color: _textDark,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Kembali',
                style: GoogleFonts.plusJakartaSans(
                  color: _textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryGreen,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Pakai tanpa menyimpan',
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return result ?? false;
  }

  void _showSnack(String message, {SnackBarAction? action}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: _textDark,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          action: action,
          // Snackbar bertombol tetap tampil sampai ditutup (bawaan Flutter):
          // sediakan tombol tutup agar tidak terus menutupi tombol simpan
          showCloseIcon: action != null,
          closeIconColor: Colors.white,
        ),
      );
  }

  // Tampilan ------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _primaryGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Pilih Lokasi Alamat',
          style: GoogleFonts.plusJakartaSans(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: switch (_mapStatus) {
        _MapStatus.checking => _buildChecking(),
        _MapStatus.ready => _buildMapLayout(context),
        _MapStatus.unavailable => _buildManualLayout(),
      },
    );
  }

  Widget _buildChecking() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: _primaryGreen),
            const SizedBox(height: 16),
            Text(
              'Menyiapkan peta...',
              style: GoogleFonts.plusJakartaSans(
                color: _textDark,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Bila peta lama dimuat, Anda tetap bisa mengisi alamat tanpa peta.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                color: _textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _useManualWithoutMap,
              child: Text(
                'Isi alamat tanpa peta',
                style: GoogleFonts.plusJakartaSans(
                  color: _primaryGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapLayout(BuildContext context) {
    // Kartu bawah disembunyikan selama pencarian aktif agar saran terlihat
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final hideCard = _hasSearchPanel || (_searchFocus.hasFocus && keyboardOpen);
    return LayoutBuilder(
      builder: (context, constraints) {
        return Column(
          children: [
            Expanded(child: _buildMapStack()),
            if (!hideCard)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * 0.6,
                ),
                child: _buildBottomCard(),
              ),
          ],
        );
      },
    );
  }

  Widget _buildMapStack() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final panelMaxHeight = math.max(120.0, constraints.maxHeight - 96);
        return Stack(
          children: [
            Positioned.fill(
              child: GoogleMap(
                initialCameraPosition:
                    _initialCamera ??
                    CameraPosition(target: _marketPoint, zoom: _zoom),
                onMapCreated: _onMapCreated,
                onCameraMoveStarted: _onCameraMoveStarted,
                onCameraMove: _onCameraMove,
                onCameraIdle: _onCameraIdle,
                onTap: (_) => _dismissSearch(),
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                mapToolbarEnabled: false,
                compassEnabled: false,
                rotateGesturesEnabled: false,
                tiltGesturesEnabled: false,
                webGestureHandling: WebGestureHandling.greedy,
                webCameraControlEnabled: false,
              ),
            ),
            // Pin tetap di tengah; ujung pin = titik alamat. Tidak menahan
            // klik agar peta tetap bisa digeser dari titik pin.
            Positioned.fill(
              child: IgnorePointer(
                child: Center(child: _CenterPin(lifted: _cameraMoving)),
              ),
            ),
            // Web: peta adalah elemen HTML yang menerima klik di area mana pun
            // di atasnya. PointerInterceptor menahan klik/geseran pada kontrol
            // di bawah ini agar tidak sampai ke peta (mis. onTap yang menutup
            // pencarian, atau peta ikut tergeser). Android: tanpa efek.
            Positioned(
              right: 12,
              bottom: 12,
              child: PointerInterceptor(child: _buildMyLocationButton()),
            ),
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: TextFieldTapRegion(
                child: PointerInterceptor(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSearchField(elevated: true),
                      if (_hasSearchPanel)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: panelMaxHeight,
                            ),
                            child: _buildSuggestionPanel(scrollable: true),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMyLocationButton() {
    return Material(
      color: Colors.white,
      elevation: 4,
      shadowColor: Colors.black26,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: _locating ? null : () => unawaited(_useMyLocation()),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_locating)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _primaryGreen,
                  ),
                )
              else
                const Icon(Icons.my_location, color: _primaryGreen, size: 18),
              const SizedBox(width: 6),
              Text(
                'Lokasi saya',
                style: GoogleFonts.plusJakartaSans(
                  color: _primaryGreen,
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomCard() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Geser peta agar pin tepat di lokasi pengantaran.',
                style: GoogleFonts.plusJakartaSans(
                  color: _textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              _buildAddressSection(),
              const SizedBox(height: 16),
              ..._buildFormFields(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildManualLayout() {
    final point = _point;
    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              _buildMapNotice(),
              const SizedBox(height: 16),
              Text('Cari alamat', style: _sectionStyle),
              const SizedBox(height: 8),
              TextFieldTapRegion(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSearchField(elevated: false),
                    if (_hasSearchPanel)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _buildSuggestionPanel(scrollable: false),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              PressableScale(
                pressedScale: 0.96,
                enabled: !_locating,
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: _locating
                        ? null
                        : () => unawaited(_useMyLocation()),
                    icon: _locating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _primaryGreen,
                            ),
                          )
                        : const Icon(
                            Icons.my_location,
                            size: 18,
                            color: _primaryGreen,
                          ),
                    label: Text(
                      _locating ? 'Mencari lokasi...' : 'Gunakan lokasi saya',
                      style: GoogleFonts.plusJakartaSans(
                        color: _primaryGreen,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: _primaryGreen),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
              if (point != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                  decoration: BoxDecoration(
                    color: _softGreen,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.gps_fixed,
                        size: 16,
                        color: _primaryGreen,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Titik lokasi: ${point.latitude.toStringAsFixed(6)}, '
                          '${point.longitude.toStringAsFixed(6)}',
                          style: GoogleFonts.plusJakartaSans(
                            color: _textDark,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Hapus titik lokasi',
                        onPressed: _clearPoint,
                        icon: const Icon(
                          Icons.close,
                          size: 16,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildAddressSection(),
                    const SizedBox(height: 16),
                    ..._buildFormFields(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMapNotice() {
    final title = _mapSkipped
        ? 'Mengisi alamat tanpa peta'
        : 'Peta belum dapat ditampilkan';
    final reason = _mapSkipped
        ? 'Anda memilih mengisi alamat tanpa peta.'
        : (MapsConfig.instance.unavailableReason ??
              'Peta Google Maps belum siap.');
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 6),
      decoration: BoxDecoration(
        color: _warnBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _warnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.map_outlined, color: _warnText, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        color: _warnText,
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reason,
                      style: GoogleFonts.plusJakartaSans(
                        color: _warnText,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Anda tetap bisa memakai lokasi saat ini, mencari alamat, '
                      'atau menulis alamat secara manual.',
                      style: GoogleFonts.plusJakartaSans(
                        color: _warnText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => unawaited(_prepareMaps()),
              icon: const Icon(Icons.refresh, size: 16, color: _warnText),
              label: Text(
                _mapSkipped ? 'Tampilkan peta' : 'Coba muat peta lagi',
                style: GoogleFonts.plusJakartaSans(
                  color: _warnText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField({required bool elevated}) {
    final busy = _searching || _loadingPlace;
    final hasText = _searchController.text.isNotEmpty;
    final radius = BorderRadius.circular(14);
    return Material(
      color: Colors.white,
      elevation: elevated ? 4 : 0,
      shadowColor: Colors.black26,
      borderRadius: radius,
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocus,
        onChanged: _onSearchChanged,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) {
          if (_suggestions.isNotEmpty) {
            unawaited(_selectSuggestion(_suggestions.first));
          }
        },
        style: GoogleFonts.plusJakartaSans(color: _textDark, fontSize: 13.5),
        decoration: InputDecoration(
          hintText: 'Cari jalan, gedung, atau tempat',
          hintStyle: GoogleFonts.plusJakartaSans(
            color: _textMuted,
            fontSize: 13,
          ),
          prefixIcon: const Icon(Icons.search, color: _primaryGreen),
          suffixIcon: busy
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _primaryGreen,
                    ),
                  ),
                )
              : hasText
              ? IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close, color: _textMuted, size: 18),
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: radius,
            borderSide: elevated
                ? BorderSide.none
                : const BorderSide(color: _border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: elevated
                ? BorderSide.none
                : const BorderSide(color: _border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: const BorderSide(color: _primaryGreen, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildSuggestionPanel({required bool scrollable}) {
    final message = _searchMessage;
    return Material(
      color: Colors.white,
      elevation: scrollable ? 4 : 0,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: scrollable ? BorderSide.none : const BorderSide(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: scrollable ? null : const NeverScrollableScrollPhysics(),
        children: [
          if (message != null)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: _textMuted, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          for (var i = 0; i < _suggestions.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: _border),
            _buildSuggestionTile(_suggestions[i]),
          ],
          if (_suggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Text(
                'Hasil pencarian dari Google Maps',
                textAlign: TextAlign.end,
                style: GoogleFonts.plusJakartaSans(
                  color: _textMuted,
                  fontSize: 10.5,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSuggestionTile(PlaceSuggestion suggestion) {
    return ListTile(
      dense: true,
      leading: const Icon(Icons.place_outlined, color: _primaryGreen),
      title: Text(
        suggestion.mainText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.plusJakartaSans(
          color: _textDark,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: suggestion.secondaryText.isEmpty
          ? null
          : Text(
              suggestion.secondaryText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                color: _textMuted,
                fontSize: 11.5,
              ),
            ),
      onTap: _loadingPlace
          ? null
          : () => unawaited(_selectSuggestion(suggestion)),
    );
  }

  Widget _buildAddressSection() {
    final showField = !_mapMode || _editingAddress;
    final text = _addressController.text.trim();
    final point = _point;
    final placeName = _placeName;
    // Peta sedang/baru digeser: alamat yang tampil belum tentu milik pin
    final pinChanging = _mapMode && (_cameraMoving || _lookupPending);
    // Pesan galat & saran alamat milik titik lama disembunyikan sampai
    // pencarian untuk titik sekarang selesai (atau dilewati)
    final hideHints = pinChanging || _resolving;
    final resolveMessage = hideHints ? null : _resolveMessage;
    final suggested = hideHints ? null : _suggestedAddress;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.location_on_rounded,
              color: _primaryGreen,
              size: 18,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _mapMode ? 'Alamat di titik pin' : 'Alamat lengkap',
                style: _sectionStyle,
              ),
            ),
            if (_mapMode && !_editingAddress && text.isNotEmpty)
              TextButton.icon(
                onPressed: () => setState(() => _editingAddress = true),
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: Text(
                  'Ubah teks',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: _primaryGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_resolving) ...[
          Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _primaryGreen,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Mencari alamat di titik ini...',
                style: GoogleFonts.plusJakartaSans(
                  color: _textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (showField)
          TextField(
            controller: _addressController,
            onChanged: _onAddressChanged,
            minLines: 2,
            maxLines: 3,
            maxLength: AddressApiService.maxAlamatLength,
            textCapitalization: TextCapitalization.sentences,
            style: GoogleFonts.plusJakartaSans(color: _textDark, fontSize: 13),
            decoration: _inputDecoration(
              'Tulis alamat lengkap: jalan, nomor rumah, RT/RW, kelurahan',
            ),
          )
        else
          AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: _resolving || pinChanging ? 0.45 : 1,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _softGreen,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _primaryGreen.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (placeName != null && placeName.isNotEmpty) ...[
                    Text(
                      placeName,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textDark,
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    text.isEmpty
                        ? 'Geser peta untuk menempatkan pin di lokasi Anda.'
                        : text,
                    style: GoogleFonts.plusJakartaSans(
                      color: text.isEmpty ? _textMuted : _textDark,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (resolveMessage != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
            decoration: BoxDecoration(
              color: _warnBackground,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _warnBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: _warnText, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$resolveMessage Tulis atau lengkapi alamat secara manual.',
                    style: GoogleFonts.plusJakartaSans(
                      color: _warnText,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (point != null)
                  TextButton(
                    // Titik dibaca saat ditekan (pin bisa sudah bergeser)
                    onPressed: _retryLookup,
                    style: TextButton.styleFrom(
                      foregroundColor: _warnText,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      'Coba lagi',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (suggested != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
            decoration: BoxDecoration(
              color: _softGreen,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.place_outlined,
                  color: _primaryGreen,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Alamat di titik ini: $suggested',
                    style: GoogleFonts.plusJakartaSans(
                      color: _textDark,
                      fontSize: 12,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _useSuggestedAddress,
                  style: TextButton.styleFrom(
                    foregroundColor: _primaryGreen,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    'Pakai',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _buildFormFields() {
    return [
      Text('Simpan sebagai', style: _sectionStyle),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final label in _labels)
            ChoiceChip(
              label: Text(label),
              avatar: Icon(
                _labelIcon(label),
                size: 16,
                color: _label == label ? Colors.white : _primaryGreen,
              ),
              selected: _label == label,
              showCheckmark: false,
              onSelected: (_) => setState(() => _label = label),
              selectedColor: _primaryGreen,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: _label == label ? _primaryGreen : _border,
              ),
              shape: const StadiumBorder(),
              labelStyle: GoogleFonts.plusJakartaSans(
                color: _label == label ? Colors.white : _textDark,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
      if (_label == _otherLabel) ...[
        const SizedBox(height: 10),
        TextField(
          controller: _customLabelController,
          maxLength: AddressApiService.maxLabelLength,
          textCapitalization: TextCapitalization.words,
          style: GoogleFonts.plusJakartaSans(color: _textDark, fontSize: 13),
          decoration: _inputDecoration('Nama alamat (mis. Rumah Nenek)'),
        ),
      ],
      const SizedBox(height: 14),
      Text('Patokan / detail', style: _sectionStyle),
      const SizedBox(height: 8),
      TextField(
        controller: _detailController,
        maxLength: AddressApiService.maxDetailLength,
        textCapitalization: TextCapitalization.sentences,
        style: GoogleFonts.plusJakartaSans(color: _textDark, fontSize: 13),
        decoration: _inputDecoration(
          'Mis. pagar hitam, lantai 2, samping masjid',
        ),
      ),
      const SizedBox(height: 16),
      PressableScale(
        pressedScale: 0.96,
        enabled: _canSave,
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _canSave ? () => unawaited(_save()) : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryGreen,
              disabledBackgroundColor: _primaryGreen.withValues(alpha: 0.4),
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    'Simpan alamat ini',
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
      ),
      if (!AuthSession.instance.isAuthenticated)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Anda belum masuk: alamat hanya dipakai di perangkat ini. Masuk ke '
            'akun agar alamat tersimpan untuk pesanan berikutnya.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              color: _textMuted,
              fontSize: 11.5,
            ),
          ),
        ),
    ];
  }

  TextStyle get _sectionStyle => GoogleFonts.plusJakartaSans(
    color: _textDark,
    fontSize: 12.5,
    fontWeight: FontWeight.bold,
  );

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.plusJakartaSans(color: _textMuted, fontSize: 12.5),
      counterText: '',
      filled: true,
      fillColor: _background,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _primaryGreen, width: 1.5),
      ),
    );
  }

  static IconData _labelIcon(String label) => switch (label) {
    'Rumah' => Icons.home_outlined,
    'Kantor' => Icons.work_outline,
    'Kos' => Icons.bed_outlined,
    _ => Icons.bookmark_border,
  };

  static String _coordinateText(LatLng point) =>
      'Titik lokasi ${point.latitude.toStringAsFixed(6)}, '
      '${point.longitude.toStringAsFixed(6)}';

  /// Nama tempat di kartu alamat. Detail tempat dari backend tidak berisi
  /// nama (agar ditagih sebagai Place Details Essentials, bukan Pro), jadi
  /// dipakai teks utama saran yang dipilih. null bila kosong atau sudah
  /// menjadi awal alamat.
  static String? _placeTitle(GeoPlace place, PlaceSuggestion suggestion) {
    final serverName = place.name?.trim() ?? '';
    final name = serverName.isNotEmpty
        ? serverName
        : suggestion.mainText.trim();
    if (name.isEmpty) return null;
    final address = place.address.trim().toLowerCase();
    return address.startsWith(name.toLowerCase()) ? null : name;
  }

  /// true bila [a] ada dan berjarak kurang dari [_minLookupDistance] dari
  /// [b] (pencarian alamat ulang tidak perlu).
  static bool _isNear(LatLng? a, LatLng b) =>
      a != null && _distanceMeters(a, b) < _minLookupDistance;

  /// Jarak perkiraan (meter) antara dua titik; cukup untuk jarak pendek.
  static double _distanceMeters(LatLng a, LatLng b) {
    const metersPerDegree = 111320.0;
    final meanLat = (a.latitude + b.latitude) / 2 * math.pi / 180;
    final dLat = (a.latitude - b.latitude) * metersPerDegree;
    final dLng =
        (a.longitude - b.longitude) * metersPerDegree * math.cos(meanLat);
    return math.sqrt(dLat * dLat + dLng * dLng);
  }
}

/// Pin di tengah peta. Ujung bawah ikon tepat di pusat widget (= pusat peta);
/// pin sedikit terangkat saat peta sedang digeser.
class _CenterPin extends StatelessWidget {
  const _CenterPin({required this.lifted});

  final bool lifted;

  static const double _size = 48;

  @override
  Widget build(BuildContext context) {
    // Ujung ikon location_on berada sekitar 2/24 tinggi ikon di atas dasarnya
    const tipInset = _size * 2 / 24;
    return SizedBox(
      width: _size,
      height: _size * 2,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: lifted ? 12 : 8,
            height: lifted ? 5 : 4,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: lifted ? 0.18 : 0.3),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            left: 0,
            right: 0,
            bottom: _size - tipInset + (lifted ? 10 : 0),
            child: const Icon(
              Icons.location_on,
              size: _size,
              color: _primaryGreen,
              shadows: [
                Shadow(
                  color: Color(0x40000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
