import 'package:flutter_application_ood/features/warung/models/warung_model.dart';

/// Posisi satu lapak hasil membaca teks lokasi toko, mis. "Blok A-12".
class LapakPosisi {
  /// Nama blok dalam huruf kapital, mis. "A", "AB", atau "A1" (blok berangka).
  final String blok;

  /// Nomor lapak di dalam blok (mulai dari 1).
  final int nomor;

  const LapakPosisi(this.blok, this.nomor);

  /// Nomor lapak tertinggi yang masih digambar di denah. Nomor yang lebih
  /// besar kemungkinan salah ketik, jadi warungnya masuk daftar
  /// "Belum ditandai di denah" agar denah tidak membengkak.
  static const int nomorMaksimum = 200;

  // ---------------------------------------------------------------------------
  // Pola teks lokasi, dicocokkan pada teks huruf kecil (lihat [_normalisasi]).
  // ---------------------------------------------------------------------------

  /// Pemisah antarbagian kode lapak: spasi, -, /, titik, titik dua, koma.
  static const String _pemisah = r'[\s\-/.:,]';

  /// Kata pembuka kode lapak: "Blok A-12" (juga "Blk"), "Lapak A-12",
  /// "Kios A-12", "Los A 12".
  static const String _kataPembuka = 'blok|blk|lapak|kios|los';
  static const String _kataKunci = '(?:$_kataPembuka)(?![a-z])';

  /// Penanda nomor lapak: "No", "No.", "Nomor", "Nomer", "Nmr", "Nr".
  static const String _penandaNomor = 'nomor|nomer|nmr|nr|no';

  /// Huruf blok sesudah kata kunci: 1–3 huruf, jadi "Blok Atas 12" tidak
  /// dibaca sebagai blok. Penanda nomor ("Blok No 12") dan kata pembuka
  /// ("Blok Los 12") bukan nama blok.
  static const String _hurufBlok =
      '(?!(?:$_penandaNomor|$_kataPembuka)(?![a-z]))([a-z]{1,3})(?![a-z])';

  /// Huruf blok tanpa kata kunci: hanya satu huruf ("A-12"), agar singkatan
  /// seperti "RT 05", "Lt 2", atau "No 12" tidak terbaca sebagai blok.
  static const String _hurufBlokTunggal = r'([a-z])(?![a-z])';

  /// Satu angka yang menempel pada huruf blok hanya termasuk nama blok bila
  /// sesudahnya ada pemisah lalu nomor lapak: "A1-12" dan "A1 No 12" = blok A1
  /// lapak 12. Tanpa pemisah, angkanya nomor lapak: "A12" = blok A lapak 12.
  static const String _angkaBlok = '(?:(\\d)(?=$_pemisah))?';

  /// Antara blok dan nomor lapak: pemisah, lalu boleh "Lapak"/"Kios" dan
  /// penanda nomor ("Blok A Lapak No. 12").
  static const String _antara =
      '$_pemisah*'
      '(?:(?:lapak|kios)(?![a-z])$_pemisah*)?'
      '(?:(?:$_penandaNomor)(?![a-z])$_pemisah*)?';

  /// Nomor lapak (seluruh deret angkanya).
  static const String _nomor = r'(\d{1,4})(?!\d)';

  /// Kode lapak yang diawali kata kunci, boleh di tengah teks
  /// ("Lantai 2 Blok B-5"). Grup: 1 huruf blok, 2 angka blok, 3 nomor lapak.
  static final RegExp _polaKataKunci = RegExp(
    '(?:^|[^a-z0-9])$_kataKunci$_pemisah*'
    '$_hurufBlok$_angkaBlok$_antara$_nomor',
  );

  /// Kode lapak tanpa kata kunci; harus berada di awal teks ("A-12").
  static final RegExp _polaTanpaKataKunci = RegExp(
    '^$_pemisah*$_hurufBlokTunggal$_angkaBlok$_antara$_nomor',
  );

  /// Yang boleh menyusul nomor lapak: akhir teks, atau kata keterangan
  /// ("Blok A-12 Lantai 2", "Blok A-12, dekat pintu"). Lanjutan lain berarti
  /// kodenya belum utuh atau ambigu, mis. "A-12/13", "A-12B", "A-1-12",
  /// "A-12 B", "A-12 Blok B", atau "A1 Nomor" (nomor lapaknya tidak ditulis).
  static final RegExp _ekor = RegExp(
    r'[\s,.]*$|[\s,.]+'
    '(?!(?:$_kataPembuka|$_penandaNomor)(?![a-z]))[a-z]{2}',
  );

  /// Semua jenis tanda hubung/minus Unicode (mis. en dash dari keyboard ponsel):
  /// U+2010..U+2015, tanda minus, serta tanda hubung kecil/lebar penuh.
  static final RegExp _tandaHubung = RegExp(
    '[\u{2010}-\u{2015}\u{2212}\u{FE58}\u{FE63}\u{FF0D}]',
  );

  static String _normalisasi(String teks) =>
      teks.toLowerCase().replaceAll(_tandaHubung, '-');

  /// Membaca posisi lapak dari teks lokasi; null bila formatnya tidak dikenali
  /// atau ambigu. Lebih baik warung masuk "Belum ditandai di denah" daripada
  /// digambar di lapak yang salah.
  ///
  /// Dikenali (huruf besar/kecil bebas; pemisah spasi, -, /, titik, en dash):
  /// - dengan kata kunci, di mana saja dalam teks: "Blok A-12", "blok a 12",
  ///   "Blok-A-12", "Blk. A-12", "Blok A No 12", "Blok A Nomor 12",
  ///   "Lapak A-12", "Kios A-12", "Los B 5", "Lantai 2 Blok B-5";
  /// - tanpa kata kunci, bila teks diawali kode berblok satu huruf: "A-12",
  ///   "A12", "A 12", "A No 12";
  /// - blok berangka: "Blok A1-12" dan "Blok A1 No 12" = blok A1 lapak 12.
  ///
  /// Tidak ditebak (null): "Blok A-12/13", "Blok A-1-12", "Blok A-12B",
  /// "A12-13", "Blok No 12", "AB-12" tanpa kata kunci, dua lapak berbeda
  /// dalam satu teks, serta nomor 0 atau di atas [nomorMaksimum].
  static LapakPosisi? parse(String lokasi) {
    final teks = _normalisasi(lokasi);
    LapakPosisi? hasil;
    for (final match in _polaKataKunci.allMatches(teks)) {
      final posisi = _dariMatch(teks, match);
      // Kode yang tidak utuh, atau dua lapak berbeda: jangan menebak
      if (posisi == null || (hasil != null && posisi != hasil)) return null;
      hasil = posisi;
    }
    if (hasil != null) return hasil;

    final match = _polaTanpaKataKunci.firstMatch(teks);
    return match == null ? null : _dariMatch(teks, match);
  }

  static LapakPosisi? _dariMatch(String teks, RegExpMatch match) {
    if (_ekor.matchAsPrefix(teks, match.end) == null) return null;
    final nomor = int.parse(match.group(3)!);
    if (nomor < 1 || nomor > nomorMaksimum) return null;
    final blok = '${match.group(1)!}${match.group(2) ?? ''}'.toUpperCase();
    return LapakPosisi(blok, nomor);
  }

  /// Urutan nama blok: A, A1, A2, B, ..., Z, lalu AA, AB, ... (huruf lebih
  /// sedikit lebih dulu, lalu abjad, lalu angka blok).
  static int bandingBlok(String a, String b) {
    final hurufA = a.replaceAll(_angka, '');
    final hurufB = b.replaceAll(_angka, '');
    final panjang = hurufA.length.compareTo(hurufB.length);
    if (panjang != 0) return panjang;
    final abjad = hurufA.compareTo(hurufB);
    // Angka blok hanya satu digit, jadi urutan teks = urutan angka
    return abjad != 0 ? abjad : a.compareTo(b);
  }

  static final RegExp _angka = RegExp(r'\d');

  /// Label singkat, mis. "A-12" atau "A1-12".
  String get label => '$blok-$nomor';

  @override
  bool operator ==(Object other) =>
      other is LapakPosisi && other.blok == blok && other.nomor == nomor;

  @override
  int get hashCode => Object.hash(blok, nomor);

  @override
  String toString() => 'LapakPosisi($label)';
}

/// Satu blok di denah beserta warung yang menempati lapaknya.
class DenahBlok {
  /// Nama blok, mis. "A" atau "A1".
  final String nama;

  /// Nomor lapak -> warung yang menempatinya (bisa lebih dari satu).
  final Map<int, List<WarungModel>> lapak;

  const DenahBlok(this.nama, this.lapak);

  /// Jumlah lapak minimal yang digambar per blok.
  static const int lapakMinimum = 20;

  /// Lapak yang digambar: 1..max(20, nomor lapak tertinggi).
  int get jumlahLapak {
    var tertinggi = 0;
    for (final nomor in lapak.keys) {
      if (nomor > tertinggi) tertinggi = nomor;
    }
    return tertinggi > lapakMinimum ? tertinggi : lapakMinimum;
  }

  /// Jumlah warung di blok ini.
  int get jumlahWarung =>
      lapak.values.fold(0, (total, daftar) => total + daftar.length);

  /// Warung di lapak [nomor] (urut nama); kosong bila lapak belum terisi.
  /// Bila [utamakan] menempati lapak ini, warung itu diletakkan paling depan
  /// (mis. warung yang sedang dicari pada lapak bersama).
  List<WarungModel> warungDi(int nomor, {WarungModel? utamakan}) {
    final daftar = lapak[nomor] ?? const <WarungModel>[];
    if (utamakan == null ||
        daftar.isEmpty ||
        identical(daftar.first, utamakan) ||
        !daftar.any((w) => identical(w, utamakan))) {
      return daftar;
    }
    return List<WarungModel>.unmodifiable([
      utamakan,
      for (final w in daftar)
        if (!identical(w, utamakan)) w,
    ]);
  }
}

/// Data denah pasar yang disusun dari daftar warung.
class DenahPasarData {
  /// Blok yang memiliki minimal satu warung, urut A, A1, B, ..., AA, ...
  final List<DenahBlok> blok;

  /// Warung yang lokasinya tidak bisa dibaca sebagai blok + nomor lapak.
  final List<WarungModel> belumDitandai;

  /// Posisi lapak setiap warung (kunci: identitas objek warung).
  final Map<WarungModel, LapakPosisi> _posisi;

  const DenahPasarData._(this.blok, this.belumDitandai, this._posisi);

  factory DenahPasarData.dariWarung(List<WarungModel> warungs) {
    final perBlok = <String, Map<int, List<WarungModel>>>{};
    final belumDitandai = <WarungModel>[];
    final posisi = Map<WarungModel, LapakPosisi>.identity();

    for (final warung in warungs) {
      final lapak = LapakPosisi.parse(warung.address);
      if (lapak == null) {
        belumDitandai.add(warung);
        continue;
      }
      posisi[warung] = lapak;
      perBlok
          .putIfAbsent(lapak.blok, () => <int, List<WarungModel>>{})
          .putIfAbsent(lapak.nomor, () => <WarungModel>[])
          .add(warung);
    }

    int bandingNama(WarungModel a, WarungModel b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());

    final namaBlok = perBlok.keys.toList()..sort(LapakPosisi.bandingBlok);

    final daftarBlok = [
      for (final nama in namaBlok)
        DenahBlok(nama, {
          for (final entry in perBlok[nama]!.entries)
            entry.key: List<WarungModel>.unmodifiable(
              entry.value.toList()..sort(bandingNama),
            ),
        }),
    ];
    belumDitandai.sort(bandingNama);

    return DenahPasarData._(
      List.unmodifiable(daftarBlok),
      List.unmodifiable(belumDitandai),
      posisi,
    );
  }

  bool get kosong => blok.isEmpty && belumDitandai.isEmpty;

  /// Posisi lapak [warung]; null bila belum ditandai di denah.
  LapakPosisi? posisiDari(WarungModel warung) => _posisi[warung];

  /// Warung lain yang berbagi lapak dengan [warung].
  List<WarungModel> tetanggaSelapak(WarungModel warung) {
    final lapak = _posisi[warung];
    if (lapak == null) return const [];
    for (final b in blok) {
      if (b.nama != lapak.blok) continue;
      return b.warungDi(lapak.nomor).where((w) => w != warung).toList();
    }
    return const [];
  }
}
