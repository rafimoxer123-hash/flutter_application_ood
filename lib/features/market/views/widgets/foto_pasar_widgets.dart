import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/services/external_link_service.dart';
import 'package:flutter_application_ood/features/market/data/tentang_pasar_content.dart';
import 'package:google_fonts/google_fonts.dart';

/// ============================================================================
/// Foto untuk halaman Tentang Pasar: gambar jaringan berplaceholder, galeri
/// mendatar, foto bagian, kisi foto, baris sumber foto, dan penampil layar
/// penuh (geser antarfoto, cubit atau ketuk dua kali untuk memperbesar).
///
/// Foto dimuat dari Cloudinary aplikasi (salinan foto Wikimedia Commons),
/// jadi butuh internet. Setiap foto tampil bersama nama fotografer dan
/// lisensinya, dan penampil layar penuh menautkan ke halaman berkas di
/// Wikimedia Commons serta teks lisensinya.
/// ============================================================================

const Color _hijau = Color(0xFF16392A);
const Color _teksGelap = Color(0xFF1E232A);
const Color _teksPudar = Color(0xFF78716C);
const Color _latarFoto = Color(0xFFE8EFEA);
const Color _jinggaMuda = Color(0xFFF3C58F);

/// Penyedia gambar untuk [url]. Selalu dibuat dengan cara yang sama agar
/// gambar yang sama memakai entri cache yang sama di halaman dan penampil.
ImageProvider _gambar(String url) => NetworkImage(url);

/// Tag Hero sebuah foto; unik per foto di satu halaman.
String _tagFoto(FotoPasar foto) => 'foto-pasar-${foto.id}';

bool _tanpaAnimasi(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

TextStyle _gaya({
  required double ukuran,
  Color warna = _teksGelap,
  FontWeight tebal = FontWeight.w400,
  double? tinggi,
}) => GoogleFonts.plusJakartaSans(
  color: warna,
  fontSize: ukuran,
  fontWeight: tebal,
  height: tinggi,
);

/// "Foto: A, B (CC BY 4.0); C (CC0) · Wikimedia Commons" untuk beberapa
/// foto sekaligus.
String kreditGabungan(List<FotoPasar> daftar) {
  final perLisensi = <String, Set<String>>{};
  for (final foto in daftar) {
    (perLisensi[foto.lisensi] ??= <String>{}).add(foto.fotografer);
  }
  final bagian = [
    for (final entri in perLisensi.entries)
      '${entri.value.join(', ')} (${entri.key})',
  ];
  return 'Foto: ${bagian.join('; ')} · Wikimedia Commons';
}

/// Membuka penampil layar penuh untuk [daftar], mulai dari foto ke-[indeks].
Future<void> bukaPenampilFoto(
  BuildContext context,
  List<FotoPasar> daftar,
  int indeks,
) {
  final tanpaAnimasi = _tanpaAnimasi(context);
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: tanpaAnimasi
          ? Duration.zero
          : const Duration(milliseconds: 300),
      reverseTransitionDuration: tanpaAnimasi
          ? Duration.zero
          : const Duration(milliseconds: 250),
      pageBuilder: (context, animation, secondaryAnimation) =>
          PenampilFotoPasar(daftar: daftar, indeksAwal: indeks),
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child,
          ),
    ),
  );
}

// ============================================================================
// GAMBAR
// ============================================================================

/// Foto pasar yang mengisi ruang induknya: latar lembut saat memuat, muncul
/// perlahan setelah termuat, dan pesan singkat bila gagal dimuat.
///
/// Versi 960 px dipakai bila tampilan butuh lebih dari ~600 piksel fisik;
/// selain itu versi 500 px.
class FotoJaringan extends StatelessWidget {
  const FotoJaringan({super.key, required this.foto, this.polos = false});

  final FotoPasar foto;

  /// true: tanpa latar memuat dan tanpa pesan gagal (mis. di atas gradien).
  final bool polos;

  @override
  Widget build(BuildContext context) {
    final tanpaAnimasi = _tanpaAnimasi(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final lebar = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 500.0;
        final url = lebar * dpr > 600 ? foto.urlBesar : foto.urlKecil;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (!polos) const _LatarMemuat(),
            Image(
              image: _gambar(url),
              fit: BoxFit.cover,
              alignment: foto.fokus,
              semanticLabel: foto.keterangan,
              // Saat ukuran berubah (mis. Hero), gambar lama tetap tampil
              // sampai gambar baru siap.
              gaplessPlayback: true,
              frameBuilder: (context, child, frame, sinkron) {
                if (sinkron) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: tanpaAnimasi
                      ? Duration.zero
                      : const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                  child: child,
                );
              },
              errorBuilder: (context, error, stackTrace) =>
                  polos ? const SizedBox.shrink() : const _FotoGagal(),
            ),
          ],
        );
      },
    );
  }
}

/// [FotoJaringan] yang bisa "terbang" ke penampil layar penuh.
class FotoPasarHero extends StatelessWidget {
  const FotoPasarHero({super.key, required this.foto, this.polos = false});

  final FotoPasar foto;
  final bool polos;

  @override
  Widget build(BuildContext context) => Hero(
    tag: _tagFoto(foto),
    child: FotoJaringan(foto: foto, polos: polos),
  );
}

class _LatarMemuat extends StatelessWidget {
  const _LatarMemuat();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: _latarFoto,
    child: Center(
      child: Icon(Icons.photo_outlined, color: Color(0xFFB9CBBF), size: 26),
    ),
  );
}

class _FotoGagal extends StatelessWidget {
  const _FotoGagal({this.gelap = false});

  /// true untuk latar hitam penampil layar penuh.
  final bool gelap;

  @override
  Widget build(BuildContext context) {
    final warna = gelap ? Colors.white70 : _teksPudar;
    return ColoredBox(
      color: gelap ? Colors.transparent : _latarFoto,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final ikon = Icon(Icons.cloud_off_rounded, color: warna, size: 22);
          // Ruang sempit (ubin kecil): cukup ikon
          if (constraints.maxWidth < 180 || constraints.maxHeight < 110) {
            return Center(child: ikon);
          }
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ikon,
                  const SizedBox(height: 6),
                  Text(
                    'Foto belum bisa dimuat.\nPeriksa koneksi internet.',
                    textAlign: TextAlign.center,
                    style: _gaya(ukuran: 11.5, warna: warna, tinggi: 1.4),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ============================================================================
// KARTU, FOTO BAGIAN, DAN KISI
// ============================================================================

/// Pembungkus foto yang bisa diketuk: efek tekan, riak, dan label pembaca
/// layar.
class _KetukFoto extends StatelessWidget {
  const _KetukFoto({
    required this.label,
    required this.onTap,
    required this.radius,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bentuk = BorderRadius.circular(radius);
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: PressableScale(
        pressedScale: 0.97,
        child: ClipRRect(
          borderRadius: bentuk,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              child,
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: onTap, borderRadius: bentuk),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gradien gelap di bagian bawah foto agar teks putih terbaca.
class _GradienBawah extends StatelessWidget {
  const _GradienBawah();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00000000), Color(0x00000000), Color(0xB3000000)],
        stops: [0, 0.4, 1],
      ),
    ),
  );
}

/// Ikon kecil penanda foto bisa diperbesar.
class _LencanaPerbesar extends StatelessWidget {
  const _LencanaPerbesar();

  @override
  Widget build(BuildContext context) => Container(
    width: 30,
    height: 30,
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.45),
      shape: BoxShape.circle,
    ),
    child: const Icon(
      Icons.zoom_out_map_rounded,
      color: Colors.white,
      size: 16,
    ),
  );
}

/// Galeri foto mendatar. Kartu boleh tampil melewati tepi konten agar terasa
/// bisa digeser; di web galeri juga bisa diseret dengan tetikus.
class GaleriFoto extends StatelessWidget {
  const GaleriFoto({super.key, required this.daftar, this.tinggi = 196});

  final List<FotoPasar> daftar;
  final double tinggi;

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context)
          .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
      child: SizedBox(
        height: tinggi,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: daftar.length,
          separatorBuilder: (context, index) => const SizedBox(width: 12),
          itemBuilder: (context, i) => KartuGaleriFoto(
            foto: daftar[i],
            tinggi: tinggi,
            onTap: () => bukaPenampilFoto(context, daftar, i),
          ),
        ),
      ),
    );
  }
}

/// Kartu foto galeri; lebarnya mengikuti rasio foto (dibatasi 3:4 s.d. 3:2).
class KartuGaleriFoto extends StatelessWidget {
  const KartuGaleriFoto({
    super.key,
    required this.foto,
    required this.tinggi,
    required this.onTap,
  });

  final FotoPasar foto;
  final double tinggi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: tinggi * foto.rasio.clamp(0.75, 1.5),
      height: tinggi,
      child: _KetukFoto(
        label: 'Perbesar foto: ${foto.keterangan}. ${foto.kredit}',
        onTap: onTap,
        radius: 16,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FotoPasarHero(foto: foto),
            const _GradienBawah(),
            Positioned(
              left: 12,
              right: 12,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    foto.keterangan,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _gaya(
                      ukuran: 12.5,
                      warna: Colors.white,
                      tebal: FontWeight.w700,
                      tinggi: 1.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    foto.kredit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _gaya(
                      ukuran: 10,
                      warna: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu foto selebar kartu bagian, dengan keterangan dan kredit di bawahnya.
/// Foto tegak dipotong menjadi 4:3, dan tingginya dibatasi di layar lebar.
class FotoBagian extends StatelessWidget {
  const FotoBagian({super.key, required this.foto});

  final FotoPasar foto;

  @override
  Widget build(BuildContext context) {
    final rasio = foto.rasio < 1.2 ? 4 / 3 : foto.rasio;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final tinggi = (constraints.maxWidth / rasio).clamp(120.0, 340.0);
            return SizedBox(
              height: tinggi,
              child: _KetukFoto(
                label: 'Perbesar foto: ${foto.keterangan}. ${foto.kredit}',
                onTap: () => bukaPenampilFoto(context, [foto], 0),
                radius: 14,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FotoPasarHero(foto: foto),
                    const Positioned(
                      top: 8,
                      right: 8,
                      child: _LencanaPerbesar(),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          foto.keterangan,
          style: _gaya(ukuran: 12.5, tebal: FontWeight.w600, tinggi: 1.45),
        ),
        const SizedBox(height: 2),
        Text(
          foto.kredit,
          style: _gaya(ukuran: 11, warna: _teksPudar, tinggi: 1.4),
        ),
      ],
    );
  }
}

/// Kisi foto persegi: 2 kolom di ponsel, 4 kolom di layar lebar, dengan satu
/// baris kredit gabungan di bawahnya.
class KisiFoto extends StatelessWidget {
  const KisiFoto({super.key, required this.daftar});

  final List<FotoPasar> daftar;

  @override
  Widget build(BuildContext context) {
    const jarak = 8.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final kolom = constraints.maxWidth >= 520 ? 4 : 2;
            return Column(
              children: [
                for (var awal = 0; awal < daftar.length; awal += kolom) ...[
                  if (awal > 0) const SizedBox(height: jarak),
                  Row(
                    children: [
                      for (var j = 0; j < kolom; j++) ...[
                        if (j > 0) const SizedBox(width: jarak),
                        Expanded(
                          child: awal + j < daftar.length
                              ? AspectRatio(
                                  aspectRatio: 1,
                                  child: _UbinFoto(
                                    foto: daftar[awal + j],
                                    onTap: () => bukaPenampilFoto(
                                      context,
                                      daftar,
                                      awal + j,
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          kreditGabungan(daftar),
          style: _gaya(ukuran: 11, warna: _teksPudar, tinggi: 1.45),
        ),
      ],
    );
  }
}

class _UbinFoto extends StatelessWidget {
  const _UbinFoto({required this.foto, required this.onTap});

  final FotoPasar foto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _KetukFoto(
      label: 'Perbesar foto: ${foto.keterangan}. ${foto.kredit}',
      onTap: onTap,
      radius: 12,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FotoPasarHero(foto: foto),
          const _GradienBawah(),
          Positioned(
            left: 9,
            right: 9,
            bottom: 8,
            child: Text(
              foto.keterangan,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _gaya(
                ukuran: 11.5,
                warna: Colors.white,
                tebal: FontWeight.w700,
                tinggi: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Baris atribusi satu foto untuk daftar sumber foto.
class BarisSumberFoto extends StatelessWidget {
  const BarisSumberFoto({super.key, required this.foto, required this.onTap});

  final FotoPasar foto;

  /// Biasanya membuka halaman berkas di Wikimedia Commons.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rincian = [foto.fotografer, foto.lisensi, ?foto.tanggal].join(' · ');
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: FotoJaringan(foto: foto),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      foto.keterangan,
                      style: _gaya(
                        ukuran: 13,
                        tebal: FontWeight.w700,
                        tinggi: 1.4,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      rincian,
                      style: _gaya(
                        ukuran: 11.5,
                        warna: _teksPudar,
                        tinggi: 1.4,
                      ),
                    ),
                    Text(
                      foto.berkas,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _gaya(
                        ukuran: 11.5,
                        warna: _hijau,
                        tebal: FontWeight.w600,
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
                  color: _teksPudar,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// PENAMPIL LAYAR PENUH
// ============================================================================

/// Penampil foto layar penuh: geser kiri-kanan antarfoto, cubit atau ketuk
/// dua kali untuk memperbesar, ketuk sekali untuk menyembunyikan keterangan.
/// Di web: tombol panah, tombol panah keyboard, dan Esc untuk menutup.
class PenampilFotoPasar extends StatefulWidget {
  const PenampilFotoPasar({
    super.key,
    required this.daftar,
    this.indeksAwal = 0,
  });

  final List<FotoPasar> daftar;
  final int indeksAwal;

  @override
  State<PenampilFotoPasar> createState() => _PenampilFotoPasarState();
}

class _PenampilFotoPasarState extends State<PenampilFotoPasar> {
  late final PageController _halaman = PageController(
    initialPage: widget.indeksAwal,
  );
  late int _indeks = widget.indeksAwal;
  bool _panelTampil = true;

  /// true saat foto diperbesar: geser halaman dikunci agar geseran
  /// menggerakkan foto, bukan berpindah foto.
  bool _diperbesar = false;

  @override
  void dispose() {
    _halaman.dispose();
    super.dispose();
  }

  void _tutup() => Navigator.of(context).maybePop();

  void _pindah(int arah) {
    final tujuan = _indeks + arah;
    if (tujuan < 0 || tujuan >= widget.daftar.length) return;
    if (_tanpaAnimasi(context)) {
      _halaman.jumpToPage(tujuan);
    } else {
      _halaman.animateToPage(
        tujuan,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _buka(String url) async {
    final messenger = ScaffoldMessenger.of(context);
    final berhasil = await ExternalLinkService.openWebLink(url);
    if (!berhasil) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Tautan tidak dapat dibuka di perangkat ini.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final foto = widget.daftar[_indeks];
    final jumlah = widget.daftar.length;
    final tombolSamping =
        jumlah > 1 && (kIsWeb || MediaQuery.sizeOf(context).width >= 600);
    final durasi = _tanpaAnimasi(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final gayaTombol = IconButton.styleFrom(
      backgroundColor: Colors.black.withValues(alpha: 0.45),
      foregroundColor: Colors.white,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): _tutup,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _pindah(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _pindah(1),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              children: [
                Positioned.fill(
                  child: PageView.builder(
                    controller: _halaman,
                    physics: _diperbesar
                        ? const NeverScrollableScrollPhysics()
                        : null,
                    itemCount: jumlah,
                    onPageChanged: (i) => setState(() {
                      _indeks = i;
                      _diperbesar = false;
                    }),
                    itemBuilder: (context, i) => _HalamanFoto(
                      foto: widget.daftar[i],
                      onKetuk: () =>
                          setState(() => _panelTampil = !_panelTampil),
                      onZoom: (besar) {
                        if (besar != _diperbesar) {
                          setState(() => _diperbesar = besar);
                        }
                      },
                    ),
                  ),
                ),
                // Bar atas: tombol tutup dan penghitung foto
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _Memudar(
                    tampil: _panelTampil,
                    durasi: durasi,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: _tutup,
                              tooltip: 'Tutup',
                              icon: const Icon(Icons.close_rounded),
                              style: gayaTombol,
                            ),
                            const Spacer(),
                            if (jumlah > 1)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${_indeks + 1} / $jumlah',
                                  style: _gaya(
                                    ukuran: 13,
                                    warna: Colors.white,
                                    tebal: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (tombolSamping && _indeks > 0)
                  Positioned(
                    left: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _Memudar(
                        tampil: _panelTampil,
                        durasi: durasi,
                        child: IconButton(
                          onPressed: () => _pindah(-1),
                          tooltip: 'Foto sebelumnya',
                          icon: const Icon(Icons.chevron_left_rounded),
                          iconSize: 30,
                          style: gayaTombol,
                        ),
                      ),
                    ),
                  ),
                if (tombolSamping && _indeks < jumlah - 1)
                  Positioned(
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _Memudar(
                        tampil: _panelTampil,
                        durasi: durasi,
                        child: IconButton(
                          onPressed: () => _pindah(1),
                          tooltip: 'Foto berikutnya',
                          icon: const Icon(Icons.chevron_right_rounded),
                          iconSize: 30,
                          style: gayaTombol,
                        ),
                      ),
                    ),
                  ),
                // Panel bawah: keterangan, kredit, dan tautan sumber
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _Memudar(
                    tampil: _panelTampil,
                    durasi: durasi,
                    child: _PanelKeterangan(foto: foto, onBuka: _buka),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Memudarkan [child] saat [tampil] false; selama tersembunyi, [child] tidak
/// bisa disentuh dan tidak dibacakan pembaca layar.
class _Memudar extends StatelessWidget {
  const _Memudar({
    required this.tampil,
    required this.durasi,
    required this.child,
  });

  final bool tampil;
  final Duration durasi;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !tampil,
    child: ExcludeSemantics(
      excluding: !tampil,
      child: AnimatedOpacity(
        opacity: tampil ? 1 : 0,
        duration: durasi,
        child: child,
      ),
    ),
  );
}

class _PanelKeterangan extends StatelessWidget {
  const _PanelKeterangan({required this.foto, required this.onBuka});

  final FotoPasar foto;
  final ValueChanged<String> onBuka;

  @override
  Widget build(BuildContext context) {
    final rincian = [foto.fotografer, ?foto.tanggal].join(' · ');
    final gayaTautan = TextButton.styleFrom(
      foregroundColor: _jinggaMuda,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      textStyle: _gaya(ukuran: 12.5, tebal: FontWeight.w700),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xCC000000), Color(0xE6000000)],
          stops: [0, 0.35, 1],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    foto.keterangan,
                    style: _gaya(
                      ukuran: 15.5,
                      warna: Colors.white,
                      tebal: FontWeight.w700,
                      tinggi: 1.35,
                    ),
                  ),
                  if (foto.catatan case final catatan?) ...[
                    const SizedBox(height: 6),
                    Text(
                      catatan,
                      style: _gaya(
                        ukuran: 12.5,
                        warna: Colors.white.withValues(alpha: 0.8),
                        tinggi: 1.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    'Foto: $rincian',
                    style: _gaya(
                      ukuran: 12.5,
                      warna: Colors.white.withValues(alpha: 0.8),
                      tinggi: 1.45,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Transform.translate(
                    // Sejajarkan teks tombol dengan teks di atasnya
                    offset: const Offset(-8, 0),
                    child: Wrap(
                      spacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: () => onBuka(foto.halaman),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text('Wikimedia Commons'),
                          style: gayaTautan,
                        ),
                        TextButton.icon(
                          onPressed: () => onBuka(foto.urlLisensi),
                          icon: const Icon(Icons.copyright_rounded, size: 16),
                          label: Text('Lisensi ${foto.lisensi}'),
                          style: gayaTautan,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Satu halaman penampil: foto utuh yang bisa diperbesar.
class _HalamanFoto extends StatefulWidget {
  const _HalamanFoto({
    required this.foto,
    required this.onKetuk,
    required this.onZoom,
  });

  final FotoPasar foto;
  final VoidCallback onKetuk;

  /// Dipanggil dengan true saat foto diperbesar, false saat kembali normal.
  final ValueChanged<bool> onZoom;

  @override
  State<_HalamanFoto> createState() => _HalamanFotoState();
}

class _HalamanFotoState extends State<_HalamanFoto>
    with SingleTickerProviderStateMixin {
  static const double _zoomKetukGanda = 2.5;

  final TransformationController _transformasi = TransformationController();
  late final AnimationController _animasi = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  )..addListener(_terapkanAnimasi);
  Animation<Matrix4>? _animasiMatriks;
  Offset _titikKetuk = Offset.zero;

  void _terapkanAnimasi() {
    final animasi = _animasiMatriks;
    if (animasi != null) _transformasi.value = animasi.value;
  }

  void _laporZoom() =>
      widget.onZoom(_transformasi.value.getMaxScaleOnAxis() > 1.01);

  /// Ketuk dua kali: perbesar di titik ketukan, atau kembali ke ukuran awal.
  void _ketukGanda() {
    final Matrix4 tujuan;
    if (_transformasi.value.getMaxScaleOnAxis() > 1.01) {
      tujuan = Matrix4.identity();
    } else {
      const z = _zoomKetukGanda;
      tujuan = Matrix4.diagonal3Values(z, z, 1)
        ..setTranslationRaw(
          -_titikKetuk.dx * (z - 1),
          -_titikKetuk.dy * (z - 1),
          0,
        );
    }
    if (_tanpaAnimasi(context)) {
      _transformasi.value = tujuan;
      _laporZoom();
      return;
    }
    _animasiMatriks = Matrix4Tween(
      begin: _transformasi.value,
      end: tujuan,
    ).animate(CurvedAnimation(parent: _animasi, curve: Curves.easeOutCubic));
    _animasi.forward(from: 0).whenCompleteOrCancel(_laporZoom);
  }

  @override
  void dispose() {
    _animasi.dispose();
    _transformasi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final foto = widget.foto;
    return GestureDetector(
      onTap: widget.onKetuk,
      onDoubleTapDown: (detail) => _titikKetuk = detail.localPosition,
      onDoubleTap: _ketukGanda,
      child: InteractiveViewer(
        transformationController: _transformasi,
        minScale: 1,
        maxScale: 4,
        onInteractionStart: (_) => _animasi.stop(),
        onInteractionEnd: (_) => _laporZoom(),
        child: Center(
          child: Hero(
            tag: _tagFoto(foto),
            child: AspectRatio(
              aspectRatio: foto.rasio,
              child: _GambarPenuh(foto: foto),
            ),
          ),
        ),
      ),
    );
  }
}

/// Foto utuh di penampil: versi 500 px tampil dulu (biasanya sudah ada di
/// cache dari kartu), lalu versi 960 px menimpanya setelah termuat.
class _GambarPenuh extends StatelessWidget {
  const _GambarPenuh({required this.foto});

  final FotoPasar foto;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image(
          image: _gambar(foto.urlKecil),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          frameBuilder: (context, child, frame, sinkron) {
            if (sinkron || frame != null) return child;
            return const Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white70,
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) =>
              const _FotoGagal(gelap: true),
        ),
        Image(
          image: _gambar(foto.urlBesar),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          semanticLabel: foto.keterangan,
          frameBuilder: (context, child, frame, sinkron) =>
              sinkron || frame != null ? child : const SizedBox.shrink(),
          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}
