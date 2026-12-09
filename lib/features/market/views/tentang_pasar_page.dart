import 'package:flutter/material.dart';
import 'package:flutter_application_ood/core/maps/maps_config.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/features/home/views/home_page.dart';
import 'package:flutter_application_ood/features/market/data/tentang_pasar_content.dart';
import 'package:flutter_application_ood/features/market/views/market_page.dart';
import 'package:flutter_application_ood/features/market/views/widgets/foto_pasar_widgets.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

/// ============================================================================
/// TentangPasarPage: informasi tentang Pasar Oro-Oro Dowo (sejarah, asal-usul
/// nama, bangunan, revitalisasi, fasilitas, kuliner, dan info kunjungan).
///
/// - [isEmbedded] = true saat tampil sebagai tab "Pasar" di HomePage (tanpa
///   AppBar; bar navigasi milik HomePage). false saat dibuka sebagai halaman
///   sendiri (dengan AppBar & tombol kembali).
/// - Isi halaman diambil dari [TentangPasarContent]. Setiap fakta memiliki
///   penanda sumber [n]; mengetuknya menampilkan sumber dan tautannya.
/// - Foto dari Wikimedia Commons yang salinannya disimpan di Cloudinary
///   aplikasi (butuh internet), selalu disertai nama fotografer dan
///   lisensinya. Ketuk foto untuk membukanya di layar penuh.
/// ============================================================================
class TentangPasarPage extends StatefulWidget {
  const TentangPasarPage({super.key, this.isEmbedded = false});

  final bool isEmbedded;

  @override
  State<TentangPasarPage> createState() => _TentangPasarPageState();
}

class _TentangPasarPageState extends State<TentangPasarPage> {
  // Skema warna konsisten Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _greenLight = Color(0xFF2A5A43);
  static const Color _bodyBackground = Color(0xFFF9F8F3);
  static const Color _accentOrange = Color(0xFFDE8A36);
  static const Color _orangeDark = Color(0xFFB0661F);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE2E0D8);
  static const Color _greenTint = Color(0xFFE8EFEA);
  static const Color _orangeTint = Color(0xFFFBEEDF);

  /// Lebar maksimum konten agar tetap nyaman dibaca di layar lebar.
  static const double _lebarMaks = 720;

  static const String _idLokasi = 'lokasi';
  static const String _idSumber = 'sumber';

  /// Kunci tiap bagian untuk navigasi cepat (lompat ke bagian).
  late final Map<String, GlobalKey> _kunciBagian = {
    for (final bagian in TentangPasarContent.bagian) bagian.id: GlobalKey(),
    _idLokasi: GlobalKey(),
    _idSumber: GlobalKey(),
  };

  // Kembali ke halaman sebelumnya; bila tidak ada, buka Beranda
  void _goBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacement(
        MaterialPageRoute(builder: (context) => const HomePage()),
      );
    }
  }

  /// Membuka tautan di aplikasi/browser luar; tampilkan pesan bila gagal.
  Future<void> _bukaTautan(
    Uri uri, {
    String pesanGagal = 'Tautan tidak dapat dibuka di perangkat ini.',
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    var berhasil = false;
    try {
      berhasil = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('TentangPasarPage: gagal membuka $uri: $error');
    }
    if (!berhasil) {
      messenger.showSnackBar(SnackBar(content: Text(pesanGagal)));
    }
  }

  void _lompatKe(String id) {
    final target = _kunciBagian[id]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  void _bukaDenah() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MarketPage()),
    );
  }

  /// Lembar bawah berisi sumber-sumber untuk satu fakta.
  void _tampilkanSumber(List<int> ids, int disorot) {
    final daftar = [for (final id in ids) ?TentangPasarContent.sumberById[id]];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                daftar.length > 1 ? 'Sumber informasi ini' : 'Sumber',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Ketuk salah satu sumber untuk membukanya di browser.',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorMuted,
                  fontSize: 12.5,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                children: [
                  for (final sumber in daftar)
                    _buildBarisSumber(sumber, disorot: sumber.id == disorot),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bodyBackground,
      appBar: widget.isEmbedded
          ? null
          : AppBar(
              backgroundColor: _bodyBackground,
              foregroundColor: _textColorDark,
              elevation: 0,
              scrolledUnderElevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Kembali',
                onPressed: _goBack,
              ),
              title: Text(
                'Tentang Pasar',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              centerTitle: false,
            ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, widget.isEmbedded ? 16 : 4, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _lebarMaks),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHero(),
                  const SizedBox(height: 14),
                  _buildInfoCepat(),
                  const SizedBox(height: 20),
                  _buildGaleri(),
                  const SizedBox(height: 20),
                  _buildNavigasiBagian(),
                  const SizedBox(height: 14),
                  for (final bagian in TentangPasarContent.bagian) ...[
                    _buildBagian(bagian),
                    const SizedBox(height: 16),
                    // Kartu lokasi & denah tepat setelah Info Kunjungan
                    if (bagian.id == 'kunjungan') ...[
                      _buildLokasiDenah(),
                      const SizedBox(height: 16),
                    ],
                  ],
                  _buildDisclaimer(),
                  const SizedBox(height: 16),
                  _buildDaftarSumber(),
                  const SizedBox(height: 12),
                  _buildDaftarFoto(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // HERO: nama pasar, tagline, alamat, dan jam buka
  // ==========================================================================
  Widget _buildHero() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_primaryGreen, _greenLight],
          ),
        ),
        child: Stack(
          children: [
            // Foto suasana pasar sebagai latar. Gradien hijau di bawahnya
            // tetap terlihat selama foto dimuat atau bila gagal dimuat.
            // Tanpa Hero: foto yang "terbang" kembali akan sempat menutupi
            // judul kartu; penampil cukup muncul dengan efek pudar.
            const Positioned.fill(
              child: FotoJaringan(
                foto: TentangPasarContent.fotoUtama,
                polos: true,
              ),
            ),
            // Lapisan hijau agar teks putih tetap terbaca di atas foto
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x8C16392A),
                      Color(0xCC16392A),
                      Color(0xF216392A),
                    ],
                    stops: [0, 0.5, 1],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              // Material transparan agar efek ketuk di atas gradien terlihat
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _accentOrange,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'PASAR RAKYAT · KOTA MALANG',
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      TentangPasarContent.nama,
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 28,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      TentangPasarContent.tagline,
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                    const SizedBox(height: 14),
                    _buildBarisHero(
                      Icons.location_on_outlined,
                      TentangPasarContent.alamat,
                    ),
                    const SizedBox(height: 10),
                    _buildBarisHero(
                      Icons.schedule_rounded,
                      TentangPasarContent.jamBuka.nilai,
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 28),
                      child: _CatatanJamBuka(
                        catatan: TentangPasarContent.jamBuka.catatan,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _buildKreditFotoUtama(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kredit foto latar kartu utama; mengetuknya membuka foto utuh.
  Widget _buildKreditFotoUtama() {
    const foto = TentangPasarContent.fotoUtama;
    final warna = Colors.white.withValues(alpha: 0.78);
    return InkWell(
      onTap: () => bukaPenampilFoto(context, const [foto], 0),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.photo_camera_outlined, size: 14, color: warna),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                foto.kredit,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  color: warna,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 5),
            Icon(Icons.zoom_out_map_rounded, size: 14, color: warna),
          ],
        ),
      ),
    );
  }

  Widget _buildBarisHero(IconData ikon, String teks) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(ikon, size: 18, color: const Color(0xFFF3C58F)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            teks,
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontSize: 13.5,
              height: 1.45,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // INFO CEPAT: chip ringkas dari fakta terverifikasi
  // ==========================================================================
  Widget _buildInfoCepat() {
    const chip = <(IconData, String)>[
      (Icons.history_rounded, 'Sejak awal 1930-an'),
      (Icons.verified_outlined, 'SNI Pasar Rakyat'),
      (Icons.domain_rounded, '2 lantai · ±3.400 m²'),
      (Icons.qr_code_2_rounded, 'QRIS >90% pedagang'),
      (Icons.restaurant_rounded, 'Wisata kuliner'),
      (Icons.park_outlined, 'Samping Hutan Kota Malabar'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (ikon, label) in chip)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(ikon, size: 16, color: _primaryGreen),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ==========================================================================
  // GALERI: foto suasana pasar, geser mendatar
  // ==========================================================================
  Widget _buildGaleri() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildJudulBagian(Icons.photo_library_outlined, 'Suasana Pasar'),
        Padding(
          padding: const EdgeInsets.only(left: 50, top: 2),
          child: Text(
            'Geser untuk melihat foto lain, ketuk untuk memperbesar.',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const GaleriFoto(daftar: TentangPasarContent.galeri),
      ],
    );
  }

  // ==========================================================================
  // NAVIGASI BAGIAN: lompat cepat ke bagian tertentu
  // ==========================================================================
  Widget _buildNavigasiBagian() {
    final tujuan = <(String, String)>[
      for (final bagian in TentangPasarContent.bagian)
        (bagian.id, bagian.judul),
      (_idLokasi, 'Lokasi & Denah'),
      (_idSumber, 'Sumber'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (id, judul) in tujuan)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                label: Text(judul),
                onPressed: () => _lompatKe(id),
                backgroundColor: _greenTint,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                labelStyle: GoogleFonts.plusJakartaSans(
                  color: _primaryGreen,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================================================
  // BAGIAN KONTEN
  // ==========================================================================
  Widget _buildBagian(BagianPasar bagian) {
    final Widget isi = switch (bagian.gaya) {
      GayaBagian.garisWaktu => _buildGarisWaktu(bagian.fakta),
      GayaBagian.daftarIkon => _buildDaftarIkon(bagian.fakta),
      GayaBagian.paragraf => _buildParagraf(bagian.fakta),
    };
    final foto = TentangPasarContent.fotoBagian[bagian.id] ?? const [];
    return _Kartu(
      key: _kunciBagian[bagian.id],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildJudulBagian(bagian.ikon, bagian.judul),
          const SizedBox(height: 16),
          // Satu foto tampil lebar; beberapa foto tampil sebagai kisi
          if (foto.length == 1) ...[
            FotoBagian(foto: foto.single),
            const SizedBox(height: 18),
          ] else if (foto.length > 1) ...[
            KisiFoto(daftar: foto),
            const SizedBox(height: 18),
          ],
          isi,
        ],
      ),
    );
  }

  Widget _buildJudulBagian(IconData ikon, String judul) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: _greenTint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(ikon, color: _primaryGreen, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            judul,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildParagraf(List<FaktaPasar> fakta) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < fakta.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          if (fakta[i].tahun case final tahun?) ...[
            _buildLabelTahun(tahun),
            const SizedBox(height: 6),
          ],
          _buildTeksFakta(fakta[i]),
        ],
      ],
    );
  }

  /// Garis waktu vertikal. Garis digambar dengan Stack (bukan
  /// IntrinsicHeight) agar aman untuk teks yang memuat WidgetSpan.
  Widget _buildGarisWaktu(List<FaktaPasar> fakta) {
    const lebarRel = 18.0;
    const pusatTitik = 11.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < fakta.length; i++)
          Stack(
            children: [
              if (fakta.length > 1)
                Positioned(
                  left: lebarRel / 2 - 1,
                  top: i == 0 ? pusatTitik : 0,
                  bottom: i == fakta.length - 1 ? null : 0,
                  height: i == fakta.length - 1 ? pusatTitik : null,
                  child: Container(width: 2, color: _borderColor),
                ),
              Positioned(
                left: 0,
                top: pusatTitik - lebarRel / 2,
                child: _buildTitikGarisWaktu(fakta[i].tahun != null),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: lebarRel + 14,
                  bottom: i == fakta.length - 1 ? 0 : 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (fakta[i].tahun case final tahun?) ...[
                      _buildLabelTahun(tahun),
                      const SizedBox(height: 6),
                    ] else
                      const SizedBox(height: 2),
                    _buildTeksFakta(fakta[i]),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildTitikGarisWaktu(bool bertahun) {
    return SizedBox(
      width: 18,
      height: 18,
      child: Center(
        child: Container(
          width: bertahun ? 16 : 12,
          height: bertahun ? 16 : 12,
          decoration: BoxDecoration(
            color: bertahun ? _accentOrange : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: bertahun ? _orangeTint : _primaryGreen,
              width: bertahun ? 3 : 2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDaftarIkon(List<FaktaPasar> fakta) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < fakta.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, thickness: 1, color: Color(0xFFF0EEE8)),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _orangeTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  fakta[i].ikon ?? Icons.check_circle_outline_rounded,
                  color: _orangeDark,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (fakta[i].tahun case final tahun?) ...[
                      _buildLabelTahun(tahun),
                      const SizedBox(height: 6),
                    ],
                    _buildTeksFakta(fakta[i]),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildLabelTahun(String tahun) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: _orangeTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        tahun,
        style: GoogleFonts.plusJakartaSans(
          color: _orangeDark,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  /// Teks fakta + penanda sumber [n] kecil (mirip superskrip) di akhir.
  Widget _buildTeksFakta(FaktaPasar fakta) {
    final ids = [...fakta.sumber]..sort();
    return Text.rich(
      TextSpan(
        text: fakta.teks,
        children: [
          for (final id in ids) ...[
            // Spasi lebar-nol: memberi titik potong baris di antara penanda
            const TextSpan(text: '​'),
            WidgetSpan(
              alignment: PlaceholderAlignment.top,
              child: _PenandaSumber(
                id: id,
                onTap: () => _tampilkanSumber(ids, id),
              ),
            ),
          ],
        ],
      ),
      style: GoogleFonts.plusJakartaSans(
        color: _textColorDark,
        fontSize: 14,
        height: 1.6,
      ),
    );
  }

  // ==========================================================================
  // LOKASI & DENAH
  // ==========================================================================
  Widget _buildLokasiDenah() {
    final tombolDenah = PressableScale(
      pressedScale: 0.96,
      child: FilledButton.icon(
        onPressed: _bukaDenah,
        icon: const Icon(Icons.map_outlined, size: 18),
        label: const Text('Lihat denah & peta'),
        style: FilledButton.styleFrom(
          backgroundColor: _primaryGreen,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
    final tombolMaps = PressableScale(
      pressedScale: 0.96,
      child: OutlinedButton.icon(
        onPressed: () => _bukaTautan(
          MapsConfig.instance.market.googleMapsUri,
          pesanGagal: 'Google Maps tidak dapat dibuka di perangkat ini.',
        ),
        icon: const Icon(Icons.open_in_new_rounded, size: 18),
        label: const Text('Buka di Google Maps'),
        style: OutlinedButton.styleFrom(
          foregroundColor: _primaryGreen,
          minimumSize: const Size(0, 46),
          side: const BorderSide(color: _primaryGreen),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

    return _Kartu(
      key: _kunciBagian[_idLokasi],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildJudulBagian(Icons.map_rounded, 'Lokasi & Denah Pasar'),
          const SizedBox(height: 12),
          Text(
            'Lihat posisi pasar di peta beserta denah lapak warung di '
            'dalamnya, atau buka lokasinya langsung di Google Maps untuk '
            'petunjuk arah.',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 13.5,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              // Layar sempit: tombol ditumpuk agar tidak terpotong
              if (constraints.maxWidth < 420) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    tombolDenah,
                    const SizedBox(height: 10),
                    tombolMaps,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: tombolDenah),
                  const SizedBox(width: 12),
                  Expanded(child: tombolMaps),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // DISCLAIMER & DAFTAR SUMBER
  // ==========================================================================
  Widget _buildDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _orangeTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: _orangeDark, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Informasi di halaman ini dirangkum dari sumber publik (berita, '
              'jurnal, dan situs pemerintah) dan dapat berubah sewaktu-waktu. '
              'Jam buka, jumlah pedagang, harga, dan pengaturan lalu lintas '
              'sebaiknya dicek kembali di lokasi. Ketuk penanda [n] pada teks '
              'untuk melihat sumbernya.',
              style: GoogleFonts.plusJakartaSans(
                color: _textColorDark,
                fontSize: 12.5,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDaftarSumber() {
    final semua = TentangPasarContent.sumber;
    return _Kartu(
      key: _kunciBagian[_idSumber],
      padding: EdgeInsets.zero,
      child: Theme(
        // Hilangkan garis bawaan ExpansionTile
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          iconColor: _primaryGreen,
          collapsedIconColor: _primaryGreen,
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _greenTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.menu_book_rounded,
              color: _primaryGreen,
              size: 20,
            ),
          ),
          title: Text(
            'Sumber (${semua.length})',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            'Ketuk sumber untuk membuka tautannya',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 12,
            ),
          ),
          children: [for (final sumber in semua) _buildBarisSumber(sumber)],
        ),
      ),
    );
  }

  /// Atribusi semua foto (fotografer, lisensi, tautan ke Wikimedia Commons).
  Widget _buildDaftarFoto() {
    final semua = TentangPasarContent.semuaFoto;
    return _Kartu(
      padding: EdgeInsets.zero,
      child: Theme(
        // Hilangkan garis bawaan ExpansionTile
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          iconColor: _primaryGreen,
          collapsedIconColor: _primaryGreen,
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _greenTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.photo_library_outlined,
              color: _primaryGreen,
              size: 20,
            ),
          ),
          title: Text(
            'Sumber Foto (${semua.length})',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            'Wikimedia Commons · fotografer dan lisensi',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 12,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: Text(
                TentangPasarContent.catatanFoto,
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorMuted,
                  fontSize: 12.5,
                  height: 1.55,
                ),
              ),
            ),
            for (final foto in semua)
              BarisSumberFoto(
                foto: foto,
                onTap: () => _bukaTautan(Uri.parse(foto.halaman)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarisSumber(SumberPasar sumber, {bool disorot = false}) {
    final host = Uri.tryParse(sumber.url)?.host ?? '';
    return Material(
      color: disorot ? _greenTint : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _bukaTautan(Uri.parse(sumber.url)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: disorot ? _primaryGreen : _greenTint,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${sumber.id}',
                  style: GoogleFonts.plusJakartaSans(
                    color: disorot ? Colors.white : _primaryGreen,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sumber.judul,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${sumber.penerbit} · ${sumber.tanggal}',
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                    if (host.isNotEmpty)
                      Text(
                        host,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          color: _primaryGreen,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: _textColorMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu putih berbingkai; memakai Material agar efek ketuk terlihat.
class _Kartu extends StatelessWidget {
  const _Kartu({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _TentangPasarPageState._borderColor),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Penanda sumber kecil "[n]" yang bisa diketuk.
class _PenandaSumber extends StatelessWidget {
  const _PenandaSumber({required this.id, required this.onTap});

  final int id;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Sumber $id',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1.5),
          child: Text(
            '[$id]',
            style: GoogleFonts.plusJakartaSans(
              color: _TentangPasarPageState._greenLight,
              fontSize: 10,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Catatan jam buka yang bisa dibuka-tutup (jam buka belum dikonfirmasi
/// resmi oleh pengelola).
class _CatatanJamBuka extends StatefulWidget {
  const _CatatanJamBuka({required this.catatan});

  final String catatan;

  @override
  State<_CatatanJamBuka> createState() => _CatatanJamBukaState();
}

class _CatatanJamBukaState extends State<_CatatanJamBuka> {
  bool _terbuka = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _terbuka = !_terbuka),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _terbuka ? 'Sembunyikan catatan' : 'Jam buka dapat berbeda',
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFFF3C58F),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                      decorationColor: const Color(0xFFF3C58F),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  _terbuka
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: const Color(0xFFF3C58F),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: _terbuka
              ? Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.catatan,
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 12.5,
                      height: 1.55,
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
