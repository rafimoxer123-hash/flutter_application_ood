import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_ood/features/market/data/tentang_pasar_content.dart';
import 'package:flutter_application_ood/features/market/views/widgets/foto_pasar_widgets.dart';

/// Lisensi yang dipakai foto beserta URL teks lisensinya.
const _lisensiDikenal = {
  'CC BY 4.0': 'https://creativecommons.org/licenses/by/4.0/',
  'CC BY-SA 4.0': 'https://creativecommons.org/licenses/by-sa/4.0/',
  'CC0': 'https://creativecommons.org/publicdomain/zero/1.0/',
};

void main() {
  final semua = TentangPasarContent.semuaFoto;

  test('setiap foto tampil tepat satu kali dan id-nya unik', () {
    final ids = [for (final foto in semua) foto.id];
    expect(ids.toSet(), hasLength(ids.length));
    final jumlahBagian = TentangPasarContent.fotoBagian.values.fold<int>(
      0,
      (total, daftar) => total + daftar.length,
    );
    expect(
      semua,
      hasLength(1 + TentangPasarContent.galeri.length + jumlahBagian),
    );
  });

  test('foto bagian hanya merujuk bagian yang ada', () {
    final idBagian = {for (final b in TentangPasarContent.bagian) b.id};
    expect(idBagian, containsAll(TentangPasarContent.fotoBagian.keys));
  });

  group('atribusi dan URL foto', () {
    for (final foto in TentangPasarContent.semuaFoto) {
      test(foto.id, () {
        expect(foto.keterangan.trim(), isNotEmpty);
        expect(foto.fotografer.trim(), isNotEmpty);
        expect(
          _lisensiDikenal[foto.lisensi],
          foto.urlLisensi,
          reason: 'lisensi tidak dikenal atau URL lisensinya salah',
        );
        expect(foto.rasio, inInclusiveRange(0.3, 3.0));

        final namaBerkas = foto.berkas.replaceAll(' ', '_');
        expect(
          foto.halaman,
          'https://commons.wikimedia.org/wiki/File:$namaBerkas',
        );

        // Salinan foto di Cloudinary aplikasi, sesuai skrip backend
        // `npm run foto:tentang-pasar` (folder dan nama berkas = id foto).
        expect(foto.id, matches(RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$')));
        const dasar = 'https://res.cloudinary.com/yyfh1bi3/image/upload';
        const folder = 'pasar-oro-oro-dowo/tentang-pasar';
        expect(
          foto.urlKecil,
          '$dasar/c_limit,q_auto,w_500/$folder/${foto.id}.jpg',
        );
        expect(
          foto.urlBesar,
          '$dasar/c_limit,q_auto,w_960/$folder/${foto.id}.jpg',
        );
      });
    }
  });

  test('kredit singkat memuat fotografer dan lisensi', () {
    expect(
      TentangPasarContent.fotoPintuMasuk.kredit,
      'Foto: Esdurian · CC BY 4.0',
    );
  });

  test('kredit gabungan dikelompokkan per lisensi tanpa nama ganda', () {
    final teks = kreditGabungan([
      TentangPasarContent.fotoSayur,
      TentangPasarContent.fotoJajanan,
      TentangPasarContent.fotoMingguPagi,
    ]);
    expect(
      teks,
      'Foto: Kanzcech (CC BY 4.0); Fishynila (CC0) · Wikimedia Commons',
    );
  });
}
