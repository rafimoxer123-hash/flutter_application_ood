import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_ood/features/market/models/denah_pasar_data.dart';
import 'package:flutter_application_ood/features/warung/models/warung_model.dart';

WarungModel _warung(String name, String address, {int? id}) => WarungModel(
  id: id,
  name: name,
  rating: 4.5,
  address: address,
  reviewsCount: 3,
  distance: 'Kuliner · $address',
  openingHours: '08.00 - 16.00',
  priceRange: 'Rp10.000 - Rp25.000',
  category: 'Umum',
  heroImageUrl: '',
  menus: const [],
);

/// Label hasil baca ("A-12"), atau null bila tidak dikenali.
String? _baca(String lokasi) => LapakPosisi.parse(lokasi)?.label;

void main() {
  group('LapakPosisi.parse: format yang dikenali', () {
    const dikenali = <String, String>{
      // Format utama dan variasi penulisan "Blok"
      'Blok A-12': 'A-12',
      'blok a 12': 'A-12',
      'BLOK A/12': 'A-12',
      'Blok A12': 'A-12',
      'Blok A.12': 'A-12',
      'Blok A:12': 'A-12',
      'Blok-A-12': 'A-12',
      'Blok A - 12': 'A-12',
      '  blok   a  -  12  ': 'A-12',
      'Blok A-12.': 'A-12',
      'Blok A, 12': 'A-12',
      // Tanda hubung dari keyboard ponsel / pengolah kata
      'Blok A\u{2013}12': 'A-12', // en dash
      'Blok A\u{2014}12': 'A-12', // em dash
      'Blok A\u{2212}12': 'A-12', // tanda minus
      'Blok A\u{FF0D}12': 'A-12', // tanda hubung lebar penuh
      'Blok A\u{00A0}12': 'A-12', // spasi tak terputus
      // Penanda nomor
      'Blok A No 12': 'A-12',
      'Blok A No. 12': 'A-12',
      'Blok A No.12': 'A-12',
      'Blok A no12': 'A-12',
      'Blok A Nomor 12': 'A-12',
      'Blok A Nomor12': 'A-12',
      'Blok A Nomer 12': 'A-12',
      'Blok A Nmr. 12': 'A-12',
      'Blok A Nr 12': 'A-12',
      'Blok A Lapak 12': 'A-12',
      'Blok A Lapak No 12': 'A-12',
      'Blok B No. 4': 'B-4',
      // Kata kunci lain dan teks di sekitarnya
      'Blk A-12': 'A-12',
      'Blk. A No. 12': 'A-12',
      'Lapak A-12': 'A-12',
      'lapak a12': 'A-12',
      'Lapak Blok A-12': 'A-12',
      'Kios A-12': 'A-12',
      'Kios Blok C 7': 'C-7',
      'Los B 5': 'B-5',
      'Los A No 3': 'A-3',
      'Pasar Oro-Oro Dowo Blok A-12': 'A-12',
      'Lantai 2 Blok B-5': 'B-5',
      'Blok A-12 Lantai 2': 'A-12',
      'Blok A No 12, dekat pintu masuk': 'A-12',
      'Blok A-12 dan A-13': 'A-12', // kode kedua tanpa kata kunci diabaikan
      'Blok A-12 atau blok a 12': 'A-12', // lapak yang sama ditulis dua kali
      // Tanpa kata kunci (blok satu huruf di awal teks)
      'A-12': 'A-12',
      'A12': 'A-12',
      'A 12': 'A-12',
      'a/12': 'A-12',
      'A No 12': 'A-12',
      'A-12 Lantai 2': 'A-12',
      'a-012': 'A-12',
      // Blok berangka: angka blok + pemisah + nomor lapak
      'Blok A1-12': 'A1-12',
      'Blok A1 No 12': 'A1-12',
      'Blok A1 Nomor 12': 'A1-12',
      'Blok A1/12': 'A1-12',
      'Blok A1 12': 'A1-12',
      'Blok AB1-12': 'AB1-12',
      'A1-12': 'A1-12',
      'A1 No 12': 'A1-12',
      // Angka yang menempel tanpa pemisah adalah nomor lapak
      'Blok A1': 'A-1',
      'A1': 'A-1',
      // Blok beberapa huruf (dengan kata kunci)
      'Blok AA-3': 'AA-3',
      'Blok abc 9': 'ABC-9',
      // Batas nomor lapak
      'Blok A-1': 'A-1',
      'Blok A-200': 'A-200',
    };

    for (final MapEntry(key: lokasi, value: label) in dikenali.entries) {
      test('"$lokasi" -> $label', () => expect(_baca(lokasi), label));
    }

    test('blok dan nomor terpisah dengan benar', () {
      final posisi = LapakPosisi.parse('Blok A1-12')!;
      expect(posisi.blok, 'A1');
      expect(posisi.nomor, 12);
      expect(posisi, const LapakPosisi('A1', 12));
      expect(posisi.hashCode, const LapakPosisi('A1', 12).hashCode);
      expect(posisi, isNot(const LapakPosisi('A', 1)));
      expect(LapakPosisi.parse('Blok A-12'), const LapakPosisi('A', 12));
    });
  });

  group('LapakPosisi.parse: tidak dikenali atau ambigu -> null', () {
    const tidakDikenali = <String>[
      // Kosong / tanpa kode lapak
      '',
      '   ',
      'Pasar Oro-Oro Dowo',
      'Jl. Guntur No. 12',
      'Jl. A. Yani No. 12',
      'A. Yani 12',
      // Huruf blok atau nomor lapak tidak ada
      'Blok A',
      'Blok 12',
      'Blok A No',
      'Blok A1 Nomor', // nomor lapak tidak ditulis
      'A',
      '12',
      'Lapak 12',
      'Kios 7',
      'No 12',
      'Blok No 12',
      'Lapak No 12 Blok A',
      // Bukan nama blok
      'Blok Atas 12', // lebih dari 3 huruf
      'Blok Los 12',
      'Blok Blk 12',
      'Blokade 12',
      'BlokA-12',
      // Tanpa kata kunci: hanya blok satu huruf di awal teks
      'AB-12',
      'RT 05',
      'Lt 2',
      '12 A',
      // Kode yang tidak utuh / lebih dari satu lapak
      'Blok A-12/13',
      'Blok A-12-13',
      'Blok A-1-12',
      'Blok A 1-12',
      'Blok A 12 13',
      'Blok A-12, 13',
      'Blok A-12B',
      'Blok A-12A',
      'Blok A-12 B',
      'Blok A-12/B',
      'Blok A-12 Nomor 3',
      'A-12 Blok B',
      'Blok A12-3',
      'A-12-13',
      'A12-13',
      'A 1 2',
      'Blok A-12 dan Blok B-3',
      'Blok A-12 / Blok B-3',
      // Nomor di luar jangkauan
      'Blok A-0',
      'Blok A-201',
      'Blok A-12345',
    ];

    for (final lokasi in tidakDikenali) {
      test('"$lokasi"', () => expect(LapakPosisi.parse(lokasi), isNull));
    }
  });

  group('LapakPosisi.bandingBlok', () {
    test('huruf lebih sedikit dulu, lalu abjad, lalu angka blok', () {
      final nama = ['AA', 'B', 'A2', 'A', 'AB1', 'A1', 'AB', 'Z']
        ..sort(LapakPosisi.bandingBlok);
      expect(nama, ['A', 'A1', 'A2', 'B', 'Z', 'AA', 'AB', 'AB1']);
    });
  });

  group('DenahPasarData', () {
    test('blok berangka tidak tercampur dengan lapak bernomor sama', () {
      final a1 = _warung('Depot A1', 'Blok A1-12');
      final a = _warung('Kedai A', 'Blok A-1');
      final data = DenahPasarData.dariWarung([a1, a]);

      expect(data.blok.map((b) => b.nama), ['A', 'A1']);
      expect(data.posisiDari(a1), const LapakPosisi('A1', 12));
      expect(data.posisiDari(a), const LapakPosisi('A', 1));
      expect(data.blok[0].warungDi(1), [a]);
      expect(data.blok[1].warungDi(12), [a1]);
      expect(data.tetanggaSelapak(a1), isEmpty);
      expect(data.tetanggaSelapak(a), isEmpty);
    });

    test('lokasi yang tidak dikenali masuk "belum ditandai", urut nama', () {
      final legenda = _warung('Warung Legenda', 'Blok A-12');
      final bakso = _warung('Bakso Pak Kumis', 'Pasar Oro-Oro Dowo');
      final ambigu = _warung('Aneka Jus', 'Blok A-12/13');
      final data = DenahPasarData.dariWarung([legenda, bakso, ambigu]);

      expect(data.belumDitandai, [ambigu, bakso]);
      expect(data.posisiDari(bakso), isNull);
      expect(data.posisiDari(ambigu), isNull);
      expect(data.blok.single.jumlahWarung, 1);
      expect(data.kosong, isFalse);
      expect(DenahPasarData.dariWarung(const []).kosong, isTrue);
    });

    test('urutan blok A, A1, B, AA dan jumlah lapak minimal 20', () {
      final data = DenahPasarData.dariWarung([
        _warung('W1', 'Blok AA-2'),
        _warung('W2', 'B-7'),
        _warung('W3', 'Blok A1 No 3'),
        _warung('W4', 'Blok A-25'),
      ]);
      expect(data.blok.map((b) => b.nama), ['A', 'A1', 'B', 'AA']);
      expect(data.blok.first.jumlahLapak, 25);
      expect(data.blok[1].jumlahLapak, DenahBlok.lapakMinimum);
    });

    test('lapak bersama: urut nama, warung yang dicari didahulukan', () {
      final pickmeup = _warung('pickmeup', 'Blok A-12', id: 1);
      final legenda = _warung('Warung Legenda', 'blok a 12', id: 2);
      final lain = _warung('Kedai Lain', 'Blok A-3', id: 3);
      final data = DenahPasarData.dariWarung([legenda, lain, pickmeup]);
      final blokA = data.blok.single;

      expect(blokA.warungDi(12), [pickmeup, legenda]);
      expect(blokA.warungDi(12, utamakan: legenda), [legenda, pickmeup]);
      expect(blokA.warungDi(12, utamakan: pickmeup), [pickmeup, legenda]);
      // Warung dari lapak lain tidak ikut masuk
      expect(blokA.warungDi(12, utamakan: lain), [pickmeup, legenda]);
      expect(blokA.warungDi(5, utamakan: legenda), isEmpty);
      expect(data.tetanggaSelapak(legenda), [pickmeup]);
      expect(data.tetanggaSelapak(pickmeup), [legenda]);
    });
  });
}
