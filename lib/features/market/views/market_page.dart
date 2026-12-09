import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_ood/core/maps/maps_config.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';
import 'package:flutter_application_ood/features/market/widgets/denah_pasar.dart';
import 'package:flutter_application_ood/features/warung/models/warung_model.dart';
import 'package:flutter_application_ood/features/warung/views/detail_warung_page.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// ============================================================================
/// MarketPage: lokasi Pasar Oro-Oro Dowo (Google Maps) dan denah lapak warung.
///
/// - Bagian "Lokasi Pasar": peta Google dengan penanda pasar. Bila peta belum
///   bisa dimuat (kunci API/penagihan belum aktif, server tidak terjangkau,
///   atau platform tidak didukung) tampil kartu statis berisi alamat dan
///   alasannya; tombol Google Maps & petunjuk arah tetap bisa dipakai.
/// - Bagian "Denah Lapak Warung": denah skematis dari data lapak toko.
///   [highlightWarungId] menonjolkan lapak warung tertentu.
/// - Bolak-balik denah ↔ detail warung memakai halaman yang sudah terbuka,
///   bukan menumpuk halaman baru (lihat [MarketPage.lihatDiDenah]).
/// ============================================================================
class MarketPage extends StatefulWidget {
  /// ID warung (toko backend) yang lapaknya ditonjolkan di denah.
  final int? highlightWarungId;

  const MarketPage({super.key, this.highlightWarungId});

  /// Tombol "Lihat di denah pasar" di halaman detail warung [warungId].
  ///
  /// Bila halaman [context] dibuka dari denah MarketPage yang tepat berada di
  /// bawahnya, halaman itu dipakai lagi: halaman [context] ditutup dan lapak
  /// [warungId] ditonjolkan di denah tersebut. Selain itu MarketPage baru
  /// dibuka. Dengan begitu "Lihat warung" ↔ "Lihat di denah pasar" tidak
  /// menumpuk halaman tanpa akhir, juga pada tumpukan halaman yang dipulihkan
  /// setelah browser di-refresh.
  static void lihatDiDenah(BuildContext context, {int? warungId}) =>
      _MarketPageState._lihatDiDenah(context, warungId);

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  // Skema warna Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _bodyBackground = Color(0xFFF9F8F3);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE2E0D8);

  /// Semua MarketPage yang sedang terbuka.
  static final Set<_MarketPageState> _terbuka = {};

  /// Rute detail warung yang dibuka dari denah -> MarketPage tepat di bawahnya.
  static final Expando<_MarketPageState> _detailDariDenah = Expando();

  /// Rute MarketPage yang dibuka lewat "Lihat di denah pasar" -> rute detail
  /// warung tepat di bawahnya beserta ID warungnya.
  static final Expando<({Route<dynamic> rute, int warungId})> _denahDariDetail =
      Expando();

  /// Warung yang sedang ditonjolkan; berubah saat kembali dari detail warung.
  int? _sorotanId;

  /// Rute halaman ini.
  ModalRoute<dynamic>? _rute;

  @override
  void initState() {
    super.initState();
    _sorotanId = widget.highlightWarungId;
    _terbuka.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rute = ModalRoute.of(context);
  }

  @override
  void didUpdateWidget(MarketPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightWarungId != widget.highlightWarungId) {
      _sorotanId = widget.highlightWarungId;
    }
  }

  @override
  void dispose() {
    _terbuka.remove(this);
    super.dispose();
  }

  static void _lihatDiDenah(BuildContext context, int? warungId) {
    final navigator = Navigator.of(context);
    final rute = ModalRoute.of(context);
    final pasar = rute == null ? null : _tepatDiBawah(rute);
    if (pasar != null) {
      // Kembali ke denah yang sudah terbuka dan sorot warung ini di sana
      pasar._sorot(warungId);
      navigator.popUntil((r) => r == pasar._rute);
      return;
    }
    final ruteDenah = MaterialPageRoute<void>(
      builder: (_) => MarketPage(highlightWarungId: warungId),
    );
    if (rute != null && warungId != null) {
      _denahDariDetail[ruteDenah] = (rute: rute, warungId: warungId);
    }
    navigator.push(ruteDenah);
  }

  /// MarketPage yang rutenya tepat di bawah [rute], atau null.
  static _MarketPageState? _tepatDiBawah(Route<dynamic> rute) {
    final pembuka = _detailDariDenah[rute];
    if (pembuka != null && pembuka._terbukaDi(rute.navigator)) return pembuka;

    // Setelah browser di-refresh, PageMemory memulihkan tumpukan halaman
    // berurutan: denah tepat di bawah bila indeks pemulihannya satu lebih kecil
    final indeks = _indeksPulih(rute);
    if (indeks == null || indeks == 0) return null;
    for (final pasar in _terbuka) {
      if (pasar._terbukaDi(rute.navigator) &&
          _indeksPulih(pasar._rute) == indeks - 1) {
        return pasar;
      }
    }
    return null;
  }

  static int? _indeksPulih(Route<dynamic>? rute) {
    final args = rute?.settings.arguments;
    final indeks = args is Map ? args[PageMemory.restoreIndexKey] : null;
    return indeks is int ? indeks : null;
  }

  /// true bila halaman ini masih ada di tumpukan [navigator].
  bool _terbukaDi(NavigatorState? navigator) {
    final rute = _rute;
    return mounted &&
        navigator != null &&
        rute != null &&
        rute.isActive &&
        rute.navigator == navigator;
  }

  void _sorot(int? warungId) {
    if (!mounted || _sorotanId == warungId) return;
    setState(() => _sorotanId = warungId);
  }

  /// "Lihat warung" dari denah.
  void _bukaWarung(WarungModel warung) {
    final navigator = Navigator.of(context);
    final rute = _rute;
    final asal = rute == null ? null : _denahDariDetail[rute];
    if (asal != null &&
        warung.id == asal.warungId &&
        asal.rute.isActive &&
        asal.rute.navigator == navigator) {
      // Denah ini dibuka dari detail warung yang sama: kembali ke sana saja
      navigator.popUntil((r) => r == asal.rute);
      return;
    }
    final ruteDetail = MaterialPageRoute<void>(
      builder: (_) => DetailWarungPage(warung: warung),
    );
    _detailDariDenah[ruteDetail] = this;
    navigator.push(ruteDetail);
  }

  @override
  Widget build(BuildContext context) {
    // Diingat agar setelah browser di-refresh halaman ini dibuka kembali
    return RememberPage(
      name: PageNames.market,
      args: {'highlight': _sorotanId},
      child: Scaffold(
        backgroundColor: _bodyBackground,
        appBar: AppBar(
          backgroundColor: _bodyBackground,
          foregroundColor: _textColorDark,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            'Peta & Denah Pasar',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          centerTitle: false,
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Center(
              child: ConstrainedBox(
                // Di web desktop isi tidak melebar sampai tepi layar
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildJudulBagian(
                      'Lokasi Pasar',
                      'Semua warung kuliner berjualan di dalam pasar ini.',
                    ),
                    const SizedBox(height: 12),
                    const _LokasiPasarCard(),
                    const SizedBox(height: 28),
                    _buildJudulBagian(
                      'Denah Lapak Warung',
                      'Ketuk lapak hijau untuk melihat warung di dalamnya.',
                    ),
                    const SizedBox(height: 10),
                    _buildCatatanDenah(),
                    const SizedBox(height: 12),
                    DenahPasar(
                      highlightWarungId: _sorotanId,
                      onBukaWarung: _bukaWarung,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildJudulBagian(String judul, String subjudul) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        judul,
        style: GoogleFonts.plusJakartaSans(
          color: _primaryGreen,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        subjudul,
        style: GoogleFonts.plusJakartaSans(
          color: _textColorMuted,
          fontSize: 12,
          height: 1.4,
        ),
      ),
    ],
  );

  Widget _buildCatatanDenah() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: const Color(0xFFF1EFE7),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: _borderColor),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 16,
          color: _textColorMuted,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Denah skematis berdasarkan data lapak — bukan skala sebenarnya.',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Kartu "Lokasi Pasar": peta (atau kartu statis), alamat, jam buka, dan
/// tombol ke Google Maps.
class _LokasiPasarCard extends StatefulWidget {
  const _LokasiPasarCard();

  @override
  State<_LokasiPasarCard> createState() => _LokasiPasarCardState();
}

class _LokasiPasarCardState extends State<_LokasiPasarCard> {
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _accentOrange = Color(0xFFDE8A36);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE2E0D8);
  static const Color _latarPeta = Color(0xFFEDEBE3);

  static const double _tinggiPeta = 220;
  static const String _jamOperasional = '05.00–17.00';
  static const MarkerId _penandaPasar = MarkerId('pasar-oro-oro-dowo');

  /// Peta di dalam halaman yang bisa digulir: di Android, geser di atas peta
  /// menggerakkan peta (bukan halaman). Di web dipakai gestur "cooperative".
  static final Set<Factory<OneSequenceGestureRecognizer>> _gesturPeta = {
    Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
  };

  final MapsConfig _maps = MapsConfig.instance;
  GoogleMapController? _controller;

  /// Lokasi pasar saat kamera peta terakhir diarahkan.
  MarketInfo? _pasarDiPeta;
  bool _memeriksa = false;

  @override
  void initState() {
    super.initState();
    _maps.addListener(_onMapsBerubah);
    _memeriksa = true;
    _periksaPeta();
  }

  @override
  void dispose() {
    _maps.removeListener(_onMapsBerubah);
    _controller = null;
    super.dispose();
  }

  /// Menyiapkan Google Maps (konfigurasi server + script di web).
  Future<void> _periksaPeta() async {
    if (!_memeriksa) setState(() => _memeriksa = true);
    try {
      await _maps.ensureReady();
    } catch (error) {
      debugPrint('MarketPage: peta gagal disiapkan: $error');
    }
    if (!mounted) return;
    setState(() => _memeriksa = false);
  }

  void _onMapsBerubah() {
    if (!mounted) return;
    if (!_maps.mapsReady) {
      // Peta diganti kartu statis (mis. Google menolak kunci API)
      _controller = null;
      _pasarDiPeta = null;
    } else {
      // Lokasi pasar dari server bisa datang setelah peta dibuat
      final pasar = _maps.market;
      final controller = _controller;
      if (controller != null && pasar != _pasarDiPeta) {
        _pasarDiPeta = pasar;
        unawaited(
          controller
              .moveCamera(CameraUpdate.newLatLng(LatLng(pasar.lat, pasar.lng)))
              .catchError((Object error) {
                debugPrint('MarketPage: kamera peta gagal dipindah: $error');
              }),
        );
      }
    }
    setState(() {});
  }

  void _petaDibuat(GoogleMapController controller) {
    _controller = controller;
    _pasarDiPeta = _maps.market;
    // Tampilkan nama & alamat pasar di atas penanda setelah peta siap
    Future<void>.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted || !identical(_controller, controller)) return;
      try {
        await controller.showMarkerInfoWindow(_penandaPasar);
      } catch (error) {
        debugPrint('MarketPage: info penanda gagal ditampilkan: $error');
      }
    });
  }

  Future<void> _bukaTautan(Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    var berhasil = false;
    try {
      berhasil = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('MarketPage: gagal membuka $uri: $error');
    }
    if (!berhasil) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Google Maps tidak dapat dibuka di perangkat ini.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pasar = _maps.market;
    final Widget areaPeta;
    if (_maps.mapsReady) {
      areaPeta = _buildPeta(pasar);
    } else if (_memeriksa) {
      areaPeta = _buildMemuatPeta();
    } else {
      areaPeta = _buildPetaTidakTersedia(
        _maps.unavailableReason ?? 'Peta belum dapat ditampilkan saat ini.',
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
            child: areaPeta,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pasar.name,
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                _buildBarisInfo(Icons.location_on_outlined, pasar.address),
                const SizedBox(height: 6),
                _buildBarisInfo(
                  Icons.access_time_rounded,
                  'Jam operasional pasar: $_jamOperasional',
                ),
                const SizedBox(height: 14),
                _buildTombol(pasar),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeta(MarketInfo pasar) {
    final titik = LatLng(pasar.lat, pasar.lng);
    return SizedBox(
      height: _tinggiPeta,
      child: GoogleMap(
        initialCameraPosition: CameraPosition(target: titik, zoom: 16.5),
        markers: {
          Marker(
            markerId: _penandaPasar,
            position: titik,
            infoWindow: InfoWindow(title: pasar.name, snippet: pasar.address),
          ),
        },
        onMapCreated: _petaDibuat,
        gestureRecognizers: _gesturPeta,
        webGestureHandling: WebGestureHandling.cooperative,
        myLocationButtonEnabled: false,
        mapToolbarEnabled: false,
        compassEnabled: false,
        zoomControlsEnabled: true,
      ),
    );
  }

  Widget _buildMemuatPeta() => Container(
    height: _tinggiPeta,
    color: _latarPeta,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: _primaryGreen,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Memuat peta...',
          style: GoogleFonts.plusJakartaSans(
            color: _textColorMuted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  /// Pengganti peta bila Google Maps belum bisa ditampilkan.
  Widget _buildPetaTidakTersedia(String alasan) => Container(
    color: _latarPeta,
    padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
    child: Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.place_rounded,
            color: _accentOrange,
            size: 28,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Peta belum dapat ditampilkan',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            color: _textColorDark,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          alasan,
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            color: _textColorMuted,
            fontSize: 11.5,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Alamat di bawah tetap bisa dibuka lewat Google Maps.',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            color: _textColorMuted,
            fontSize: 11.5,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: _periksaPeta,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('Coba lagi'),
          style: TextButton.styleFrom(
            foregroundColor: _primaryGreen,
            textStyle: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildBarisInfo(IconData ikon, String teks) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Icon(ikon, size: 16, color: _textColorMuted),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          teks,
          style: GoogleFonts.plusJakartaSans(
            color: _textColorDark,
            fontSize: 12.5,
            height: 1.4,
          ),
        ),
      ),
    ],
  );

  Widget _buildTombol(MarketInfo pasar) {
    final gayaTeks = GoogleFonts.plusJakartaSans(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
    );
    final bentuk = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );

    final tombolArah = PressableScale(
      pressedScale: 0.96,
      child: ElevatedButton.icon(
        onPressed: () => _bukaTautan(pasar.directionsUri),
        icon: const Icon(Icons.directions_rounded, size: 18),
        label: const Text('Petunjuk arah'),
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: gayaTeks,
          shape: bentuk,
        ),
      ),
    );
    final tombolBuka = PressableScale(
      pressedScale: 0.96,
      child: OutlinedButton.icon(
        onPressed: () => _bukaTautan(pasar.googleMapsUri),
        icon: const Icon(Icons.map_outlined, size: 18),
        label: const Text('Buka di Google Maps'),
        style: OutlinedButton.styleFrom(
          foregroundColor: _primaryGreen,
          side: const BorderSide(color: _borderColor),
          textStyle: gayaTeks,
          shape: bentuk,
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Layar sempit: tombol bertumpuk agar teks tidak terpotong
        if (constraints.maxWidth < 400) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 44, child: tombolArah),
              const SizedBox(height: 8),
              SizedBox(height: 44, child: tombolBuka),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: SizedBox(height: 44, child: tombolBuka)),
            const SizedBox(width: 10),
            Expanded(child: SizedBox(height: 44, child: tombolArah)),
          ],
        );
      },
    );
  }
}
