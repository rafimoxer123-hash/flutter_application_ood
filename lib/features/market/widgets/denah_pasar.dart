import 'package:flutter/material.dart';
import 'package:flutter_application_ood/features/market/models/denah_pasar_data.dart';
import 'package:flutter_application_ood/features/warung/models/warung_model.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';
import 'package:flutter_application_ood/features/warung/views/detail_warung_page.dart';
import 'package:google_fonts/google_fonts.dart';

/// ============================================================================
/// DenahPasar: denah skematis lapak warung di Pasar Oro-Oro Dowo.
///
/// Disusun otomatis dari lokasi toko (mis. "Blok A-12") pada
/// [WarungRepository], jadi ikut berubah bila data warung diperbarui.
/// Setiap blok digambar sebagai kisi lapak 1..max(20, nomor tertinggi),
/// 5 lapak per baris dengan lorong di antara baris. Lapak terisi berwarna
/// hijau dan bisa diketuk untuk melihat warungnya. Bukan skala sebenarnya.
/// ============================================================================
class DenahPasar extends StatefulWidget {
  /// Warung yang ditonjolkan (bingkai oranye) dan digulir agar terlihat.
  final int? highlightWarungId;

  /// Dipanggil saat pembeli memilih "Lihat warung" (lembar lapak atau daftar
  /// "Belum ditandai di denah"). Bila null, [DetailWarungPage] dibuka dengan
  /// Navigator.push biasa.
  final ValueChanged<WarungModel>? onBukaWarung;

  const DenahPasar({super.key, this.highlightWarungId, this.onBukaWarung});

  @override
  State<DenahPasar> createState() => _DenahPasarState();
}

class _DenahPasarState extends State<DenahPasar> {
  // Skema warna Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _accentOrange = Color(0xFFDE8A36);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE2E0D8);
  static const Color _lapakKosong = Color(0xFFF1EFE7);
  static const Color _lantaiLorong = Color(0xFFECE8DC);

  static const int _lapakPerBaris = 5;
  static const double _jarakLapak = 6;
  static const double _tinggiLapak = 70;

  /// Kunci elemen warung yang ditonjolkan, untuk digulir agar terlihat.
  final GlobalKey _highlightKey = GlobalKey(debugLabel: 'lapak-dipilih');
  bool _sudahDigulir = false;

  @override
  void didUpdateWidget(DenahPasar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightWarungId != widget.highlightWarungId) {
      _sudahDigulir = false;
    }
  }

  /// Menggulir halaman (vertikal & horizontal) ke warung yang ditonjolkan,
  /// sekali saja setelah elemennya pertama kali tampil.
  void _jadwalkanGulirKeSorotan() {
    if (_sudahDigulir) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _sudahDigulir) return;
      final target = _highlightKey.currentContext;
      final kotak = target?.findRenderObject();
      // Belum pernah ditata (halaman tertutup halaman lain): coba lagi nanti
      if (target == null || kotak is! RenderBox || !kotak.hasSize) return;
      _sudahDigulir = true;
      Scrollable.ensureVisible(
        target,
        alignment: 0.5,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  WarungModel? _warungDisorot(List<WarungModel> warungs) {
    final id = widget.highlightWarungId;
    if (id == null) return null;
    for (final w in warungs) {
      if (w.id == id) return w;
    }
    return null;
  }

  /// Nama ringkas untuk kotak lapak: awalan "Warung " dibuang agar muat.
  static String _namaRingkas(String nama) {
    final ringkas = nama.trim().replaceFirst(
      RegExp(r'^warung\s+', caseSensitive: false),
      '',
    );
    return ringkas.isEmpty ? nama.trim() : ringkas;
  }

  void _bukaWarung(WarungModel warung) {
    final buka = widget.onBukaWarung;
    if (buka != null) {
      buka(warung);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailWarungPage(warung: warung)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = WarungRepository.instance;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final warungs = repo.getAllWarungs();
        if (warungs.isEmpty) return _buildStatusKosong(repo);

        final data = DenahPasarData.dariWarung(warungs);
        final disorot = _warungDisorot(warungs);
        // Digulir hanya saat halaman ini paling atas. Halaman yang dipulihkan
        // di bawah halaman lain (refresh browser) baru digulir saat tampil;
        // ketergantungan pada isCurrent membuat bagian ini dibangun ulang.
        final tampil = ModalRoute.isCurrentOf(context) ?? true;
        if (disorot != null && tampil) _jadwalkanGulirKeSorotan();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (repo.isLoading)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: _primaryGreen,
                  backgroundColor: _lapakKosong,
                ),
              )
            else if (repo.loadError != null)
              _buildPeringatanData(repo),
            if (disorot != null) ...[
              _buildInfoSorotan(data, disorot),
              const SizedBox(height: 12),
            ],
            _buildLegenda(adaSorotan: disorot != null),
            const SizedBox(height: 12),
            if (data.blok.isEmpty)
              _buildBelumAdaLapak()
            else
              _buildDenah(data, disorot),
            if (data.belumDitandai.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildBelumDitandai(data.belumDitandai, disorot),
            ],
          ],
        );
      },
    );
  }

  // ==========================================
  // STATUS: MEMUAT / GAGAL / KOSONG
  // ==========================================
  Widget _buildStatusKosong(WarungRepository repo) {
    final memuat =
        repo.isLoading || (repo.loadError == null && !repo.loadedFromApi);
    if (memuat) {
      return _kartuStatus(
        children: [
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: _primaryGreen,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Memuat data lapak warung...',
            textAlign: TextAlign.center,
            style: _teks(12.5, FontWeight.w600, _textColorMuted),
          ),
        ],
      );
    }

    final galat = repo.loadError;
    return _kartuStatus(
      children: [
        Icon(
          galat != null ? Icons.cloud_off_rounded : Icons.storefront_outlined,
          size: 38,
          color: Colors.grey,
        ),
        const SizedBox(height: 10),
        Text(
          galat ?? 'Belum ada warung yang terdaftar di pasar.',
          textAlign: TextAlign.center,
          style: _teks(12.5, FontWeight.w600, _textColorDark, height: 1.4),
        ),
        if (galat != null) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: repo.loadFromApi,
            child: Text(
              'Coba lagi',
              style: _teks(12.5, FontWeight.w700, _primaryGreen),
            ),
          ),
        ],
      ],
    );
  }

  Widget _kartuStatus({required List<Widget> children}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _borderColor),
    ),
    child: Column(mainAxisSize: MainAxisSize.min, children: children),
  );

  /// Data lama tetap ditampilkan, tetapi pembaruan terakhir gagal.
  Widget _buildPeringatanData(WarungRepository repo) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF7ED),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFFFED7AA)),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline_rounded, size: 16, color: _accentOrange),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Data lapak mungkin belum terbaru.',
            style: _teks(11.5, FontWeight.w600, _textColorDark),
          ),
        ),
        TextButton(
          onPressed: repo.loadFromApi,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            'Coba lagi',
            style: _teks(11.5, FontWeight.w700, _primaryGreen),
          ),
        ),
      ],
    ),
  );

  // ==========================================
  // INFO WARUNG YANG DICARI
  // ==========================================
  Widget _buildInfoSorotan(DenahPasarData data, WarungModel warung) {
    final posisi = data.posisiDari(warung);
    final tetangga = data.tetanggaSelapak(warung);
    final String pesan;
    if (posisi == null) {
      pesan =
          '${warung.name} belum ditandai di denah karena format lokasinya '
          'belum dikenali (tercatat: ${warung.address}; contoh: Blok A-12).';
    } else {
      final bersama = tetangga.isEmpty
          ? ''
          : ' bersama ${tetangga.map((w) => w.name).join(', ')}';
      pesan =
          '${warung.name} ada di lapak Blok ${posisi.blok} '
          'nomor ${posisi.nomor}$bersama.';
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _accentOrange.withValues(alpha: 0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.place_rounded, size: 18, color: _accentOrange),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              pesan,
              style: _teks(12, FontWeight.w600, _textColorDark, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // LEGENDA
  // ==========================================
  Widget _buildLegenda({required bool adaSorotan}) {
    Widget item(Widget contoh, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        contoh,
        const SizedBox(width: 6),
        Text(label, style: _teks(11, FontWeight.w600, _textColorMuted)),
      ],
    );

    Widget kotak(Color warna, {Color? bingkai, double tebal = 1}) => Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: warna,
        borderRadius: BorderRadius.circular(4),
        border: bingkai == null
            ? null
            : Border.all(color: bingkai, width: tebal),
      ),
    );

    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        item(kotak(_primaryGreen), 'Lapak terisi'),
        item(kotak(_lapakKosong, bingkai: _borderColor), 'Lapak kosong'),
        item(
          Container(
            width: 22,
            height: 10,
            decoration: BoxDecoration(
              color: _lantaiLorong,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          'Lorong',
        ),
        if (adaSorotan)
          item(
            kotak(_primaryGreen, bingkai: _accentOrange, tebal: 2.5),
            'Warung yang dicari',
          ),
      ],
    );
  }

  // ==========================================
  // DENAH (SEMUA BLOK)
  // ==========================================
  Widget _buildDenah(DenahPasarData data, WarungModel? disorot) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tersedia = constraints.maxWidth;
          // Lebar lapak menyesuaikan layar; di layar sempit (<300 px isi)
          // denah bisa digeser ke samping.
          final lebarLapak =
              ((tersedia - _jarakLapak * (_lapakPerBaris - 1)) / _lapakPerBaris)
                  .clamp(52.0, 96.0);
          final lebarDenah =
              lebarLapak * _lapakPerBaris + _jarakLapak * (_lapakPerBaris - 1);

          final isi = SizedBox(
            width: lebarDenah,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < data.blok.length; i++) ...[
                  if (i > 0) _buildLorong('Lorong utama', tinggi: 26),
                  _buildBlok(data.blok[i], lebarLapak, disorot),
                ],
                const SizedBox(height: 14),
                _buildPintuMasuk(),
              ],
            ),
          );

          // Batasi skala teks agar nama di kotak lapak tidak meluap
          final denah = MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: isi,
          );
          if (lebarDenah <= tersedia + 0.5) {
            return Center(child: denah);
          }
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: denah,
          );
        },
      ),
    );
  }

  Widget _buildBlok(DenahBlok blok, double lebarLapak, WarungModel? disorot) {
    final jumlah = blok.jumlahLapak;
    final jumlahBaris = (jumlah + _lapakPerBaris - 1) ~/ _lapakPerBaris;
    final terisi = blok.lapak.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Judul blok
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _primaryGreen,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Blok ${blok.nama}',
                  style: _teks(12, FontWeight.w800, Colors.white),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${blok.jumlahWarung} warung · $terisi dari $jumlah lapak terisi',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _teks(11, FontWeight.w600, _textColorMuted),
                ),
              ),
            ],
          ),
        ),
        for (var baris = 0; baris < jumlahBaris; baris++) ...[
          if (baris > 0) _buildLorong('Lorong'),
          Row(
            children: [
              for (var kolom = 0; kolom < _lapakPerBaris; kolom++) ...[
                if (kolom > 0) const SizedBox(width: _jarakLapak),
                _buildSelLapak(
                  blok,
                  baris * _lapakPerBaris + kolom + 1,
                  jumlah,
                  lebarLapak,
                  disorot,
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildLorong(String label, {double tinggi = 20}) => Container(
    height: tinggi,
    margin: const EdgeInsets.symmetric(vertical: 5),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: _lantaiLorong,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      label.toUpperCase(),
      style: _teks(
        8.5,
        FontWeight.w700,
        _textColorMuted,
      ).copyWith(letterSpacing: 2),
    ),
  );

  Widget _buildPintuMasuk() => Column(
    children: [
      const Icon(Icons.keyboard_arrow_up_rounded, color: _accentOrange),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _accentOrange),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.door_front_door_outlined,
              size: 16,
              color: _accentOrange,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Pintu masuk Jl. Guntur',
                overflow: TextOverflow.ellipsis,
                style: _teks(11.5, FontWeight.w800, _textColorDark),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  // ==========================================
  // SATU KOTAK LAPAK
  // ==========================================
  Widget _buildSelLapak(
    DenahBlok blok,
    int nomor,
    int jumlahLapak,
    double lebar,
    WarungModel? disorot,
  ) {
    // Sisa kotak di baris terakhir (di luar jumlah lapak) dibiarkan kosong
    if (nomor > jumlahLapak) {
      return SizedBox(width: lebar, height: _tinggiLapak);
    }

    // Warung yang dicari didahulukan: namanya tampil di kotak (+N untuk
    // warung lain) dan berada paling atas di lembar lapak
    final warungs = blok.warungDi(nomor, utamakan: disorot);
    if (warungs.isEmpty) {
      return Semantics(
        label: 'Lapak Blok ${blok.nama} nomor $nomor kosong',
        excludeSemantics: true,
        child: Container(
          width: lebar,
          height: _tinggiLapak,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _lapakKosong,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Text(
            '$nomor',
            style: _teks(11, FontWeight.w700, const Color(0xFFA8A29E)),
          ),
        ),
      );
    }

    final disorotDiSini = disorot != null && identical(warungs.first, disorot);
    final semuaNama = warungs.map((w) => w.name).join(', ');
    final lainnya = warungs.length - 1;
    void bukaLapak() => _tampilkanLapak(blok.nama, nomor, warungs);

    final kotak = Material(
      color: _primaryGreen,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: bukaLapak,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(5, 4, 5, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '$nomor',
                style: _teks(9.5, FontWeight.w700, const Color(0xB3FFFFFF)),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    _namaRingkas(warungs.first.name),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: _teks(
                      9.5,
                      FontWeight.w700,
                      Colors.white,
                      height: 1.15,
                    ),
                  ),
                ),
              ),
              if (lainnya > 0)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: _accentOrange,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '+$lainnya',
                      style: _teks(9, FontWeight.w800, _textColorDark),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      label: 'Lapak Blok ${blok.nama} nomor $nomor: $semuaNama',
      onTap: bukaLapak,
      excludeSemantics: true,
      child: Tooltip(
        message: semuaNama,
        excludeFromSemantics: true,
        child: Container(
          key: disorotDiSini ? _highlightKey : null,
          width: lebar,
          height: _tinggiLapak,
          decoration: disorotDiSini
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _accentOrange, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: _accentOrange.withValues(alpha: 0.45),
                      blurRadius: 10,
                    ),
                  ],
                )
              : null,
          padding: disorotDiSini ? const EdgeInsets.all(2) : EdgeInsets.zero,
          child: kotak,
        ),
      ),
    );
  }

  /// Lembar bawah berisi warung di satu lapak + tombol ke detail warung.
  void _tampilkanLapak(String blok, int nomor, List<WarungModel> warungs) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lapak Blok $blok nomor $nomor',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                warungs.length > 1
                    ? '${warungs.length} warung berbagi lapak ini'
                    : '1 warung di lapak ini',
                style: _teks(12, FontWeight.w500, _textColorMuted),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: warungs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _buildBarisWarung(
                    warungs[i],
                    onBuka: () {
                      Navigator.pop(sheetContext);
                      _bukaWarung(warungs[i]);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBarisWarung(WarungModel warung, {required VoidCallback onBuka}) {
    final disorot =
        widget.highlightWarungId != null &&
        warung.id == widget.highlightWarungId;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F8F3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: disorot ? _accentOrange : _borderColor,
          width: disorot ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 46,
              height: 46,
              child: warung.heroImageUrl.isEmpty
                  ? _gambarCadangan()
                  : Image.network(
                      warung.heroImageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _gambarCadangan(),
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  warung.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _teks(13, FontWeight.w800, _textColorDark),
                ),
                const SizedBox(height: 2),
                Text(
                  '${warung.category} · ★ ${warung.ratingLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _teks(11, FontWeight.w500, _textColorMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: onBuka,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryGreen,
              foregroundColor: Colors.white,
              elevation: 0,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Lihat warung',
              style: _teks(11.5, FontWeight.w700, Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _gambarCadangan() => Container(
    color: const Color(0xFFE7E5E4),
    child: const Icon(Icons.storefront_rounded, color: Colors.grey, size: 22),
  );

  // ==========================================
  // WARUNG TANPA NOMOR LAPAK
  // ==========================================
  Widget _buildBelumAdaLapak() => _kartuStatus(
    children: [
      const Icon(Icons.grid_off_rounded, size: 34, color: Colors.grey),
      const SizedBox(height: 10),
      Text(
        'Belum ada lokasi warung yang formatnya dikenali sebagai nomor lapak '
        '(contoh: Blok A-12), jadi denah belum bisa digambar.',
        textAlign: TextAlign.center,
        style: _teks(12, FontWeight.w600, _textColorDark, height: 1.4),
      ),
    ],
  );

  Widget _buildBelumDitandai(List<WarungModel> warungs, WarungModel? disorot) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Belum ditandai di denah',
            style: _teks(13.5, FontWeight.w800, _textColorDark),
          ),
          const SizedBox(height: 2),
          Text(
            'Format lokasi warung berikut belum dikenali '
            '(contoh: Blok A-12).',
            style: _teks(11, FontWeight.w500, _textColorMuted),
          ),
          const SizedBox(height: 4),
          for (final w in warungs)
            Container(
              key: identical(w, disorot) ? _highlightKey : null,
              margin: const EdgeInsets.symmetric(vertical: 2),
              decoration: identical(w, disorot)
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _accentOrange, width: 2),
                    )
                  : null,
              // Material sendiri agar efek ketuk ListTile terlihat di atas
              // latar putih kartu
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: const Icon(
                    Icons.storefront_outlined,
                    color: _primaryGreen,
                  ),
                  title: Text(
                    w.name,
                    style: _teks(12.5, FontWeight.w700, _textColorDark),
                  ),
                  subtitle: Text(
                    w.address,
                    style: _teks(11, FontWeight.w500, _textColorMuted),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: _textColorMuted,
                  ),
                  onTap: () => _bukaWarung(w),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static TextStyle _teks(
    double ukuran,
    FontWeight tebal,
    Color warna, {
    double? height,
  }) => GoogleFonts.plusJakartaSans(
    fontSize: ukuran,
    fontWeight: tebal,
    color: warna,
    height: height,
  );
}
