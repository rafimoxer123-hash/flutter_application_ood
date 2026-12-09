import 'package:flutter/material.dart';

/// ============================================================================
/// Konten halaman "Tentang Pasar Oro-Oro Dowo".
///
/// Semua fakta di sini sudah dicek silang dengan sumber publik (lihat
/// [TentangPasarContent.sumber]). Jangan menambah fakta baru tanpa sumber;
/// setiap [FaktaPasar] menyimpan nomor sumber yang mendukungnya.
/// ============================================================================

/// Tingkat keyakinan atas sebuah fakta berdasarkan kesepakatan sumber.
enum TingkatKeyakinan { tinggi, sedang }

/// Cara sebuah bagian ditampilkan di halaman.
enum GayaBagian {
  /// Paragraf biasa (boleh berlabel tahun).
  paragraf,

  /// Garis waktu vertikal memakai label [FaktaPasar.tahun].
  garisWaktu,

  /// Daftar berikon ([FaktaPasar.ikon]).
  daftarIkon,
}

/// Satu butir fakta beserta nomor sumbernya.
@immutable
class FaktaPasar {
  const FaktaPasar({
    required this.teks,
    required this.sumber,
    this.tahun,
    this.ikon,
    this.keyakinan = TingkatKeyakinan.tinggi,
  });

  final String teks;

  /// Nomor sumber di [TentangPasarContent.sumber].
  final List<int> sumber;

  /// Label waktu (mis. "2015" atau "1930-an"); null bila tidak bertanggal.
  final String? tahun;

  /// Ikon untuk bagian bergaya [GayaBagian.daftarIkon].
  final IconData? ikon;

  final TingkatKeyakinan keyakinan;
}

/// Satu bagian halaman (Sekilas, Sejarah, dst.).
@immutable
class BagianPasar {
  const BagianPasar({
    required this.id,
    required this.judul,
    required this.ikon,
    required this.gaya,
    required this.fakta,
  });

  final String id;
  final String judul;
  final IconData ikon;
  final GayaBagian gaya;
  final List<FaktaPasar> fakta;
}

/// Sumber publik yang dirujuk fakta.
@immutable
class SumberPasar {
  const SumberPasar({
    required this.id,
    required this.penerbit,
    required this.judul,
    required this.url,
    required this.tanggal,
  });

  final int id;
  final String penerbit;
  final String judul;
  final String url;
  final String tanggal;
}

/// Jam buka pasar beserta catatan ketidakpastiannya.
@immutable
class JamBukaPasar {
  const JamBukaPasar({required this.nilai, required this.catatan});

  final String nilai;
  final String catatan;
}

/// Foto berlisensi bebas dari Wikimedia Commons beserta data atribusinya
/// (judul berkas, fotografer, sumber, lisensi). Lisensi CC BY / CC BY-SA
/// mewajibkan nama fotografer, lisensi, dan tautan sumber tetap ditampilkan.
///
/// Salinan fotonya (lebar 960 px) disimpan di Cloudinary aplikasi dengan nama
/// [id]. Untuk mengunggah ulang, jalankan `npm run foto:tentang-pasar` di
/// backend web admin; daftar fotonya harus sama dengan di sini.
@immutable
class FotoPasar {
  const FotoPasar({
    required this.id,
    required this.berkas,
    required this.keterangan,
    required this.fotografer,
    required this.lisensi,
    required this.urlLisensi,
    required this.halaman,
    required this.rasio,
    this.tanggal,
    this.catatan,
    this.fokus = Alignment.center,
  });

  /// Alamat Cloudinary aplikasi dan folder foto Tentang Pasar.
  static const String _cloudinary =
      'https://res.cloudinary.com/yyfh1bi3/image/upload';
  static const String _folderCloudinary = 'pasar-oro-oro-dowo/tentang-pasar';

  /// Id foto, sekaligus nama berkasnya di Cloudinary.
  final String id;

  /// Nama berkas di Wikimedia Commons.
  final String berkas;

  /// Keterangan singkat yang tampil bersama foto.
  final String keterangan;

  final String fotografer;

  /// Nama singkat lisensi, mis. "CC BY 4.0".
  final String lisensi;
  final String urlLisensi;

  /// Halaman berkas di Wikimedia Commons (atribusi dan lisensi lengkap).
  final String halaman;

  /// Foto dari Cloudinary dengan lebar paling besar [lebar] px dan mutu JPEG
  /// yang diatur otomatis oleh Cloudinary.
  String _urlCloudinary(int lebar) =>
      '$_cloudinary/c_limit,q_auto,w_$lebar/$_folderCloudinary/$id.jpg';

  /// Gambar lebar 500 px untuk kartu dan kisi foto.
  String get urlKecil => _urlCloudinary(500);

  /// Gambar lebar 960 px untuk tampilan lebar dan layar penuh.
  String get urlBesar => _urlCloudinary(960);

  /// Rasio lebar : tinggi foto asli.
  final double rasio;

  /// Tanggal pemotretan; null bila tidak diketahui.
  final String? tanggal;

  /// Penjelasan tambahan untuk penampil layar penuh.
  final String? catatan;

  /// Titik fokus saat foto dipotong agar pas dengan bingkai.
  final Alignment fokus;

  /// Baris kredit singkat, mis. "Foto: Esdurian · CC BY 4.0".
  String get kredit => 'Foto: $fotografer · $lisensi';
}

abstract final class TentangPasarContent {
  static const String nama = 'Pasar Oro-Oro Dowo';

  static const String tagline =
      'Pasar rakyat sejak masa kolonial, kini percontohan dan tujuan wisata '
      'kuliner Kota Malang.';

  static const String alamat =
      'Jl. Guntur No. 20, Oro-Oro Dowo, Kec. Klojen, Kota Malang 65112';

  static const JamBukaPasar jamBuka = JamBukaPasar(
    nilai: 'Setiap hari, pagi hingga sekitar 17.00 WIB',
    catatan:
        'Jam buka dapat berbeda; umumnya pagi hingga siang/sore. Pada 2017 '
        'pengelola pasar menyebut 06.00–17.00 WIB. Situs wisata dan media '
        '2024–2026 mencantumkan buka mulai 05.00 atau 07.00 WIB, juga dengan '
        "jam tutup 17.00, dan keterangan 'setiap hari' berasal dari "
        'sumber-sumber tersebut. Belum ada pengumuman resmi terbaru dari '
        'pengelola atau Diskopindag. Banyak lapak sarapan dan jajanan sudah '
        'tutup sekitar pukul 11.00–13.00, dan pasar tidak buka 24 jam.',
  );

  static const List<BagianPasar> bagian = [
    BagianPasar(
      id: 'sekilas',
      judul: 'Sekilas',
      ikon: Icons.info_outline_rounded,
      gaya: GayaBagian.paragraf,
      fakta: [
        FaktaPasar(
          teks:
              'Pasar Oro-Oro Dowo adalah pasar rakyat milik Pemerintah Kota '
              'Malang di Jalan Guntur No. 20, Kelurahan Oro-Oro Dowo, '
              'Kecamatan Klojen. Saat ini pasar berada di bawah pembinaan '
              'Dinas Koperasi, Perindustrian, dan Perdagangan (Diskopindag) '
              'Kota Malang.',
          sumber: [27, 19, 18, 36, 38],
        ),
        FaktaPasar(
          teks:
              'Pasar ini sudah ada sejak masa kolonial Belanda, sekitar awal '
              '1930-an, dan sebagian bangunan lamanya masih dipertahankan '
              'hingga sekarang.',
          sumber: [1, 3, 4, 8, 36, 54],
        ),
        FaktaPasar(
          teks:
              'Pasar ini direvitalisasi pada 2015–2016 dengan dana pemerintah '
              'pusat. Sejak itu pasar dijadikan percontohan, meraih sertifikat '
              'SNI Pasar Rakyat, dan dikenal bersih serta tertata. Kini pasar '
              'juga menjadi salah satu tujuan wisata kuliner di Kota Malang.',
          sumber: [5, 7, 15, 18, 50, 53, 34, 35],
        ),
      ],
    ),
    BagianPasar(
      id: 'sejarah',
      judul: 'Sejarah',
      ikon: Icons.history_edu_rounded,
      gaya: GayaBagian.garisWaktu,
      fakta: [
        FaktaPasar(
          tahun: '1914',
          teks:
              'Pada 1 April 1914 Malang resmi berstatus gemeente (kota praja) '
              'dengan pemerintahan kota sendiri. Tanggal ini kini diperingati '
              'sebagai hari jadi Kota Malang. Setelah itu wilayah kota ditata '
              'dan diperluas secara bertahap.',
          sumber: [9, 29, 6],
        ),
        FaktaPasar(
          teks:
              'Pada masa kolonial, kawasan Oro-oro Dowo berkembang menjadi '
              'permukiman. Hunian warga Eropa dibangun ke arah utara melewati '
              'Oro-oro Dowo. Kawasan sekitar Jalan Cerme, yang kini masuk '
              'Kelurahan Oro-Oro Dowo, dulu dikenal sebagai Bergenbuurt, '
              'lingkungan rumah warga Belanda. Pasar ini juga tidak jauh dari '
              'Jalan Ijen, kawasan hunian orang Eropa kala itu.',
          sumber: [10, 9, 12, 1],
        ),
        FaktaPasar(
          tahun: '1930-an',
          teks:
              'Pasar Oro-Oro Dowo didirikan pada masa kolonial Belanda, '
              'sekitar awal 1930-an. Media dan budayawan paling sering '
              'menyebut tahun 1932, tetapi belum ditemukan arsip yang '
              'memastikannya. Pada 2017 pengelola pasar hanya menyebut '
              "'tahun 1930-an' berdasarkan cerita orang-orang di pasar.",
          sumber: [1, 3, 4, 8, 36, 39],
        ),
        FaktaPasar(
          tahun: 's.d. 1934',
          teks:
              'Saat itu pasar-pasar lingkungan (buurtpassar) di Malang, '
              'termasuk di Oro-oro Dowo, dikelola pemerintah kota (gemeente). '
              'Menurut kajian sejarah, publikasi resmi kota '
              "'Stadsgemeente Malang 1914–1934' sudah mencatat pasar "
              'lingkungan di Oro-oro Dowo. Pasar dibangun dengan anggaran '
              'Dewan Kota dan petak dagangnya disewakan. Pedagang juga wajib '
              'membayar retribusi sesuai aturan kota.',
          sumber: [9, 10],
        ),
        FaktaPasar(
          tahun: '2015',
          teks:
              'Sebelum direvitalisasi, pasar ini sempat lesu. Bangunannya '
              'kumuh dan minim fasilitas, pengunjungnya sering hanya belasan '
              'orang, dan menjelang tengah hari banyak pedagang sudah pulang.',
          sumber: [2, 1, 16],
        ),
      ],
    ),
    BagianPasar(
      id: 'nama',
      judul: 'Asal-usul Nama',
      ikon: Icons.translate_rounded,
      gaya: GayaBagian.paragraf,
      fakta: [
        FaktaPasar(
          teks:
              'Pasar ini juga dikenal dengan nama Pasar Rakyat Oro-Oro Dowo. '
              'Namanya sama dengan kelurahan tempatnya berdiri, yaitu '
              'Kelurahan Oro-Oro Dowo di Kecamatan Klojen.',
          sumber: [52, 7, 36, 38],
        ),
        FaktaPasar(
          tahun: '1914',
          teks:
              'Nama Oro-oro Dowo sudah dipakai untuk kawasan ini sebelum pasar '
              'berdiri. Kajian sejarah yang merujuk sumber Belanda menyebut '
              'ruas jalan Oro-oro Dowo hingga Betek sekitar 1914 sudah berisi '
              'rumah-rumah dan sebuah pabrik es. Data penduduk pemerintah kota '
              'tahun 1938 juga mencantumkan Oro-oro Dowo sebagai salah satu '
              'wilayah. Artinya, pasar mengambil nama dari kawasan yang sudah '
              'ada.',
          sumber: [11, 10, 9],
        ),
        FaktaPasar(
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              "Secara bahasa, 'oro-oro' adalah lafal Jawa untuk ara-ara, yaitu "
              "tanah lapang luas yang tidak digarap. 'Dowo' (dawa) berarti "
              'panjang. Jadi, secara harfiah nama ini bisa dimaknai '
              "'tanah lapang yang panjang'. Namun, belum ditemukan sumber "
              'sejarah yang menjelaskan asal-usul nama kawasan ini secara '
              'khusus. Tafsiran lain yang beredar di internet, seperti '
              "'emas' atau 'berharga', tidak didukung sumber yang jelas.",
          sumber: [13, 14],
        ),
      ],
    ),
    BagianPasar(
      id: 'bangunan',
      judul: 'Bangunan',
      ikon: Icons.domain_rounded,
      gaya: GayaBagian.paragraf,
      fakta: [
        FaktaPasar(
          teks:
              'Pasar menempati lahan sekitar 3.400 m². Bangunan hasil '
              'revitalisasi terdiri atas dua lantai.',
          sumber: [1, 3, 4, 6, 7, 32],
        ),
        FaktaPasar(
          tahun: '2016–2017',
          teks:
              'Saat diresmikan, pasar tercatat menampung 251 pedagang yang '
              'tersebar di 71 kios dan 180 los.',
          sumber: [7, 1, 4],
        ),
        FaktaPasar(
          tahun: '2025',
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Pada 2025 pengelola pasar menyebut jumlah pedagang sekitar 180 '
              'orang.',
          sumber: [33],
        ),
        FaktaPasar(
          teks:
              'Sebagian bangunan lama sengaja dipertahankan. Pada 2017 masih '
              'ada sekitar 20 kios lama di deretan depan yang bergaya lama '
              'dengan fondasi batu besar. Seorang budayawan Malang '
              'menggambarkan ciri khasnya, yaitu dinding dari susunan batu dan '
              'tiang-tiang kayu penyangga atap.',
          sumber: [1, 36, 8],
        ),
        FaktaPasar(
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Budayawan tersebut menyebut pasar ini salah satu situs warisan '
              'kolonial yang kurang dikenal warga. Namun, belum ditemukan '
              'dokumen penetapan resminya sebagai cagar budaya.',
          sumber: [8],
        ),
        FaktaPasar(
          teks:
              'Lapak ditata per zona dagangan, misalnya sayur, buah, daging, '
              'ayam, ikan segar, kacang-kacangan, dan kuliner, dan setiap area '
              'diberi papan penunjuk. Kios di deretan depan banyak menjual '
              'kebutuhan pokok, sedangkan barang basah seperti ikan dan sayur '
              'ada di bagian dalam.',
          sumber: [1, 16, 20, 52],
        ),
        FaktaPasar(
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Lorongnya lebar, meja lapaknya berlapis keramik, dan lantainya '
              'berupa ubin granit.',
          sumber: [16, 51],
        ),
      ],
    ),
    BagianPasar(
      id: 'revitalisasi',
      judul: 'Revitalisasi',
      ikon: Icons.auto_awesome_rounded,
      gaya: GayaBagian.garisWaktu,
      fakta: [
        FaktaPasar(
          tahun: '2015',
          teks:
              'Revitalisasi dimulai sekitar Agustus–September 2015 lewat kerja '
              'sama Kementerian Perdagangan dan Pemkot Malang. Biayanya '
              'sekitar Rp7 miliar dari dana Tugas Pembantuan pemerintah pusat, '
              'meski satu media menyebut sekitar Rp6 miliar. Oro-Oro Dowo '
              'menjadi pasar tradisional pertama di Kota Malang yang '
              'direvitalisasi dengan dana pusat.',
          sumber: [5, 7, 4, 3, 28, 29, 58, 30, 39],
        ),
        FaktaPasar(
          tahun: '2015',
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Selama pembangunan, pedagang berjualan di tempat penampungan '
              'sementara berupa lapak kayu dan tripleks di sekitar pasar, '
              'termasuk di kawasan Hutan Kota Malabar.',
          sumber: [28, 6],
        ),
        FaktaPasar(
          tahun: '2016',
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Pembangunan fisik berlangsung sekitar empat bulan. Pekerjaannya '
              'meliputi bangunan dua lantai, perbaikan atap, tambahan toilet, '
              'dan ruang ibu menyusui. Pedagang kembali menempati pasar pada '
              'akhir Januari 2016, dan wali kota saat itu meluncurkannya pada '
              '22 Januari 2016.',
          sumber: [6, 29],
        ),
        FaktaPasar(
          tahun: '2016',
          teks:
              'Pada 1 April 2016, bertepatan dengan HUT ke-102 Kota Malang, '
              'Menteri Perdagangan Thomas Trikasih Lembong meresmikan pasar '
              'ini. Ia menyebutnya percontohan bagi revitalisasi pasar '
              'tradisional di Indonesia.',
          sumber: [5, 7, 29, 30, 52],
        ),
        FaktaPasar(
          teks:
              'Revitalisasi tidak hanya menyentuh bangunan. Pengelola '
              'mendampingi pedagang agar meninggalkan kebiasaan lama, seperti '
              'membuang sampah sembarangan dan menghindari retribusi. '
              'Pembinaan berlanjut lewat program Sekolah Pasar Pedagang Cerdas '
              '(Sepasar Pedas) yang dijalankan Diskopindag sejak 2017.',
          sumber: [4, 57, 54, 51],
        ),
        FaktaPasar(
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Setelah revitalisasi, pasar kembali ramai. Pada 2017 pengelola '
              'menyebut jumlah pembeli pada jam ramai bisa mencapai sekitar '
              'seribu orang.',
          sumber: [2, 16],
        ),
        FaktaPasar(
          tahun: '2017–2018',
          teks:
              'Setelah pendampingan pada 2017, pasar ini memperoleh sertifikat '
              'SNI 8152:2015 Pasar Rakyat. Kementerian Perdagangan menyerahkan '
              'sertifikatnya pada 31 Januari 2018. Pada 2021 pasar ini masih '
              'menjadi satu-satunya pasar rakyat ber-SNI di Kota Malang.',
          sumber: [15, 16, 31, 18, 17],
        ),
        FaktaPasar(
          tahun: '2020',
          teks:
              'Saat pandemi COVID-19, Sekda Provinsi Jawa Timur menilai pasar '
              'ini bisa menjadi percontohan protokol kesehatan menuju normal '
              'baru. Pada Juni 2020 pasar ini ditetapkan sebagai Pasar Tangguh '
              'Semeru pertama di Kota Malang. Pasar dilengkapi tempat cuci '
              'tangan, bilik disinfektan, pengecekan suhu, dan sekat plastik '
              'di lapak, serta menerapkan jadwal ganjil-genap bagi pedagang.',
          sumber: [21, 23, 22],
        ),
        FaktaPasar(
          teks:
              'Konsep Oro-Oro Dowo kemudian dijadikan contoh. Pada 2017 '
              'fasilitasnya direncanakan diadopsi Pasar Klojen, dan '
              'revitalisasi berlanjut ke pasar rakyat lain di Malang. Pada '
              '2021 Dinas Kesehatan Kota Malang menjadikannya standar minimal '
              'program Pasar Sehat. Pada 2024 rombongan Pemkab Kudus datang '
              'untuk studi tiru.',
          sumber: [3, 31, 50, 51],
        ),
        FaktaPasar(
          tahun: '2024–2029',
          teks:
              'Sertifikat SNI pasar ini sudah diperpanjang untuk periode '
              '2024–2029, dan statusnya diverifikasi setiap tahun. Hingga '
              'akhir 2025, hanya dua pasar di Kota Malang yang berstatus SNI, '
              'yaitu Oro-Oro Dowo dan Pasar Kasin.',
          sumber: [18, 19, 20],
        ),
      ],
    ),
    BagianPasar(
      id: 'fasilitas',
      judul: 'Fasilitas',
      ikon: Icons.room_preferences_outlined,
      gaya: GayaBagian.daftarIkon,
      fakta: [
        FaktaPasar(
          ikon: Icons.family_restroom_rounded,
          teks:
              'Pasar ramah keluarga dan difabel. Tersedia ruang laktasi untuk '
              'ibu menyusui, area istirahat yang juga bisa dipakai para ayah '
              'untuk menjaga anak, serta jalur dan ruang bagi penyandang '
              'disabilitas.',
          sumber: [4, 5, 16, 51, 2],
        ),
        FaktaPasar(
          ikon: Icons.wc_rounded,
          teks:
              'Fasilitas umum meliputi toilet, musala, klinik kesehatan, dan '
              'kamera CCTV untuk pengamanan.',
          sumber: [5, 7, 16, 31, 2, 3],
        ),
        FaktaPasar(
          ikon: Icons.shopping_cart_outlined,
          teks:
              'Pembeli dapat memakai troli belanja dan timbangan yang '
              'disediakan untuk menimbang ulang belanjaan.',
          sumber: [5, 2, 16, 33, 52],
        ),
        FaktaPasar(
          ikon: Icons.qr_code_2_rounded,
          teks:
              'Sejak 2016 sebagian kios sudah melayani pembayaran nontunai. '
              'Kini lebih dari 90% pedagang menerima QRIS. Sebagian kecil '
              'pedagang, terutama yang lanjut usia, belum memakainya.',
          sumber: [5, 20, 33, 54],
        ),
        FaktaPasar(
          ikon: Icons.recycling_rounded,
          teks:
              'Petugas dan pedagang menjaga kebersihan pasar bersama-sama, dan '
              'sampahnya diolah dengan komposter.',
          sumber: [51, 50, 4, 31],
        ),
        FaktaPasar(
          ikon: Icons.smoke_free_rounded,
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Area pasar menerapkan larangan merokok (dilaporkan pada 2017).',
          sumber: [4],
        ),
        FaktaPasar(
          ikon: Icons.wifi_rounded,
          tahun: '2017–2018',
          teks:
              'Pada 2017–2018 pengelola juga menyediakan tempat duduk, layar '
              'televisi, dan Wi-Fi untuk pengunjung.',
          sumber: [2, 3, 31],
        ),
        FaktaPasar(
          ikon: Icons.science_outlined,
          tahun: '2019',
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Pada 2019 dilaporkan bahwa daging di pasar ini dipasok dari '
              'Rumah Potong Hewan milik Pemkot Malang dan dagangan diuji di '
              'laboratorium. Petugas BPOM juga rutin memeriksa kemungkinan '
              'bahan berbahaya.',
          sumber: [16],
        ),
        FaktaPasar(
          ikon: Icons.delivery_dining_rounded,
          tahun: '2020–2021',
          teks:
              'Saat pandemi, pasar ini menjadi lokasi uji coba belanja daring. '
              'Pembeli bisa memesan lewat WhatsApp, aplikasi E-Pasar, atau '
              'pasar digital hasil kerja sama dengan BRI. Pembayarannya lewat '
              'transfer, dan pesanan diantar kurir lokal.',
          sumber: [26, 24, 25],
        ),
      ],
    ),
    BagianPasar(
      id: 'kuliner',
      judul: 'Kuliner Khas',
      ikon: Icons.restaurant_rounded,
      gaya: GayaBagian.daftarIkon,
      fakta: [
        FaktaPasar(
          ikon: Icons.local_dining_rounded,
          teks:
              'Selain tempat belanja kebutuhan harian, pasar ini kini dikenal '
              'sebagai tujuan wisata kuliner. Diskopindag Kota Malang '
              'menyebutnya pusat wisata kuliner pasar yang pertama, sebelum '
              'Pasar Klojen. Pengunjungnya banyak dari kalangan anak muda dan '
              'wisatawan luar kota.',
          sumber: [34, 47, 35, 44],
        ),
        FaktaPasar(
          ikon: Icons.bakery_dining_rounded,
          teks:
              'Jajanan yang sering diulas antara lain kue lumpur kentang, '
              'onde-onde, bakso goreng, ote-ote, klepon, lupis, pukis, dan '
              'lumpia.',
          sumber: [39, 44, 46, 42, 43, 45],
        ),
        FaktaPasar(
          ikon: Icons.rice_bowl_rounded,
          teks:
              'Untuk sarapan tersedia gudeg, nasi pecel, nasi khas Madura, '
              'nasi liwet, dan aneka bubur, dengan pilihan minuman seperti '
              'dawet dan kopi.',
          sumber: [37, 40, 38],
        ),
        FaktaPasar(
          ikon: Icons.payments_outlined,
          teks:
              'Harga jajanan yang diberitakan pada 2023–2026 umumnya sekitar '
              'Rp3.000–Rp10.000 per buah. Harga dapat berubah sewaktu-waktu.',
          sumber: [39, 45, 42, 43],
        ),
        FaktaPasar(
          ikon: Icons.schedule_rounded,
          teks:
              'Lapak populer sering diantre, terutama pada akhir pekan. Banyak '
              'lapak sarapan dan jajanan hanya berjualan sampai sekitar pukul '
              '11.00–13.00, jadi sebaiknya datang pagi.',
          sumber: [39, 42, 43, 41, 48, 52],
        ),
        FaktaPasar(
          ikon: Icons.coffee_rounded,
          teks:
              'Beberapa kedai kopi kekinian juga hadir di dalam dan di sekitar '
              'pasar.',
          sumber: [44, 38, 37],
        ),
        FaktaPasar(
          ikon: Icons.verified_outlined,
          tahun: '2024',
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Pada November 2024, tujuh pelaku UMKM di pasar ini menerima '
              'sertifikat halal dari Diskopindag Kota Malang.',
          sumber: [49],
        ),
      ],
    ),
    BagianPasar(
      id: 'kunjungan',
      judul: 'Info Kunjungan',
      ikon: Icons.travel_explore_rounded,
      gaya: GayaBagian.daftarIkon,
      fakta: [
        FaktaPasar(
          ikon: Icons.location_on_outlined,
          teks:
              'Alamat: Jl. Guntur No. 20, Oro-Oro Dowo, Kec. Klojen, Kota '
              'Malang 65112.',
          sumber: [36, 37, 38, 20],
        ),
        FaktaPasar(
          ikon: Icons.park_outlined,
          teks:
              'Patokan: pasar berada tepat di samping Hutan Kota Malabar dan '
              'tidak jauh dari Jalan Ijen.',
          sumber: [56, 6, 1],
        ),
        FaktaPasar(
          ikon: Icons.directions_bus_outlined,
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Pasar berjarak sekitar 1,6 km dari Balai Kota Malang. Pasar '
              'bisa dicapai dengan kendaraan pribadi, ojek, taksi, atau '
              'angkot, salah satunya jalur LDG.',
          sumber: [38, 41],
        ),
        FaktaPasar(
          ikon: Icons.groups_outlined,
          teks:
              'Pasar paling ramai pada akhir pekan, libur panjang, dan musim '
              'Lebaran, termasuk oleh pengunjung dari luar kota. Datanglah '
              'pagi agar pilihan jajanan masih lengkap.',
          sumber: [33, 42, 48, 41, 43],
        ),
        FaktaPasar(
          ikon: Icons.account_balance_wallet_outlined,
          teks:
              'Sebagian besar pedagang menerima QRIS, tetapi tetap bawa uang '
              'tunai karena belum semua pedagang memakainya.',
          sumber: [20, 33, 54],
        ),
        FaktaPasar(
          ikon: Icons.alt_route_rounded,
          tahun: '2025',
          teks:
              'Sejak 1 Agustus 2025, Jalan Malabar dan Jalan Guntur di sekitar '
              'pasar diuji coba menjadi jalur satu arah, dan parkir motor '
              'serta mobil ikut ditata. Belum ditemukan kabar resmi apakah '
              'skema ini sudah dipermanenkan, jadi ikuti rambu dan arahan '
              'petugas di lokasi.',
          sumber: [55, 56],
        ),
        FaktaPasar(
          ikon: Icons.directions_walk_rounded,
          keyakinan: TingkatKeyakinan.sedang,
          teks:
              'Pasar ini dekat dengan kawasan Car Free Day Jalan Ijen. Pemkot '
              'Malang mendorong pengunjung CFD mampir ke pasar untuk wisata '
              'kuliner.',
          sumber: [55],
        ),
      ],
    ),
  ];

  // ==========================================================================
  // FOTO: semua dari Wikimedia Commons, berlisensi bebas. Salinannya disimpan
  // di Cloudinary aplikasi (lihat [FotoPasar]); halaman Commons tetap ditautkan
  // sebagai sumber dan atribusi.
  // ==========================================================================
  static const String _ccBy = 'CC BY 4.0';
  static const String _urlCcBy = 'https://creativecommons.org/licenses/by/4.0/';
  static const String _tanggalWikiMuda = '7 Desember 2025';

  /// Foto latar kartu utama di bagian atas halaman.
  static const FotoPasar fotoUtama = FotoPasar(
    id: 'lorong-kuliner',
    berkas: 'Pasar Oro-Oro Dowo 16 20251207.jpg',
    keterangan: 'Suasana lorong lapak makanan di dalam pasar',
    fotografer: 'Justayals',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-Oro_Dowo_16_20251207.jpg',
    rasio: 4032 / 2268,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoMingguPagi = FotoPasar(
    id: 'minggu-pagi',
    berkas: 'Pasar Oro-Oro Dowo 00 20251207.jpg',
    keterangan: 'Lorong pasar pada Minggu pagi',
    fotografer: 'Fishynila',
    lisensi: 'CC0',
    urlLisensi: 'https://creativecommons.org/publicdomain/zero/1.0/',
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-Oro_Dowo_00_20251207.jpg',
    rasio: 2250 / 4000,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoSayur = FotoPasar(
    id: 'lapak-sayur',
    berkas: 'Pasar Oro-Oro Dowo 02 20251207.jpg',
    keterangan: 'Lapak sayur dan bahan pangan segar',
    fotografer: 'Kanzcech',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-Oro_Dowo_02_20251207.jpg',
    rasio: 4000 / 2250,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoBuah = FotoPasar(
    id: 'lapak-buah',
    berkas: 'Pasar Oro-oro Dowo 35 20251217.jpg',
    keterangan: 'Lapak buah-buahan',
    fotografer: 'Rafliyan18',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-oro_Dowo_35_20251217.jpg',
    rasio: 5664 / 4248,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoTahuTelur = FotoPasar(
    id: 'warung-tahu-telur',
    berkas: 'Pasar Oro-Oro Dowo 03 20251207.jpg',
    keterangan: 'Warung tahu telur dan gudeg di dalam pasar',
    fotografer: 'Sizzling Tea',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-Oro_Dowo_03_20251207.jpg',
    rasio: 5664 / 4248,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoPasar2018 = FotoPasar(
    id: 'pasar-2018',
    berkas: 'Pasar Oro Oro Dowo 2.jpg',
    keterangan: 'Pasar Oro-Oro Dowo pada 2018',
    fotografer: 'Christophe95',
    lisensi: 'CC BY-SA 4.0',
    urlLisensi: 'https://creativecommons.org/licenses/by-sa/4.0/',
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro_Oro_Dowo_2.jpg',
    rasio: 3919 / 2939,
    tanggal: '8 November 2018',
  );

  static const FotoPasar fotoPosJaga = FotoPasar(
    id: 'pos-jaga-kitlv',
    berkas: 'Wachthuisje aan de Oro Oro-Dowo te Malang, KITLV 43018.tif',
    keterangan:
        'Foto lama pos jaga di Oro-oro Dowo, Malang (tanggal tidak diketahui)',
    fotografer: 'Anonim, koleksi KITLV',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Wachthuisje_aan_de_Oro_Oro-Dowo_te_Malang,_KITLV_43018.tif',
    rasio: 6756 / 5022,
    catatan:
        "Judul asli: 'Wachthuisje aan de Oro Oro-Dowo te Malang' (pos jaga "
        'di Oro-oro Dowo, Malang). Koleksi KITLV, Perpustakaan Universitas '
        'Leiden. Tanggal pemotretan tidak diketahui.',
  );

  static const FotoPasar fotoDalamPasar = FotoPasar(
    id: 'dalam-pasar',
    berkas: 'Pasar Oro-Oro Dowo 04 20251207.jpg',
    keterangan: 'Bagian dalam bangunan pasar',
    fotografer: 'Sizzling Tea',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-Oro_Dowo_04_20251207.jpg',
    rasio: 5664 / 4248,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoKueLumpur = FotoPasar(
    id: 'kue-lumpur',
    berkas: 'Pasar Oro-oro Dowo 21 20251207.jpg',
    keterangan: 'Kue lumpur',
    fotografer: 'Intannx6424',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-oro_Dowo_21_20251207.jpg',
    rasio: 3072 / 4096,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoBaksoGoreng = FotoPasar(
    id: 'bakso-goreng',
    berkas: 'Pasar Oro-Oro Dowo 17 20251207.jpg',
    keterangan: 'Penjual bakso goreng sedang memasak',
    fotografer: 'Mohan Kurnia',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-Oro_Dowo_17_20251207.jpg',
    rasio: 2592 / 1728,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoBikang = FotoPasar(
    id: 'bikang',
    berkas: 'Pasar Oro-Oro Dowo 19 20251207.jpg',
    keterangan: 'Penjual bikang menuang adonan',
    fotografer: 'Mandai Imut',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-Oro_Dowo_19_20251207.jpg',
    rasio: 3120 / 4160,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoJajanan = FotoPasar(
    id: 'lapak-jajanan',
    berkas: 'Pasar Oro-Oro Dowo 01 20251207.jpg',
    keterangan: 'Lapak jajanan pasar',
    fotografer: 'Kanzcech',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-Oro_Dowo_01_20251207.jpg',
    rasio: 2862 / 2250,
    tanggal: _tanggalWikiMuda,
  );

  static const FotoPasar fotoPintuMasuk = FotoPasar(
    id: 'pintu-masuk',
    berkas: 'Pasar Oro-Oro Dowo 08 20251207.jpg',
    keterangan: 'Pintu masuk Pasar Oro-Oro Dowo',
    fotografer: 'Esdurian',
    lisensi: _ccBy,
    urlLisensi: _urlCcBy,
    halaman: 'https://commons.wikimedia.org/wiki/File:Pasar_Oro-Oro_Dowo_08_20251207.jpg',
    rasio: 1200 / 1600,
    tanggal: _tanggalWikiMuda,
    // Papan nama pasar ada di bagian atas foto tegak ini
    fokus: Alignment(0, -0.8),
  );

  /// Galeri "Suasana Pasar" (geser mendatar).
  static const List<FotoPasar> galeri = [
    fotoMingguPagi,
    fotoSayur,
    fotoBuah,
    fotoTahuTelur,
    fotoPasar2018,
  ];

  /// Foto di dalam kartu bagian, per [BagianPasar.id]. Satu foto tampil
  /// lebar; beberapa foto tampil sebagai kisi.
  static const Map<String, List<FotoPasar>> fotoBagian = {
    'sejarah': [fotoPosJaga],
    'bangunan': [fotoDalamPasar],
    'kuliner': [fotoKueLumpur, fotoBaksoGoreng, fotoBikang, fotoJajanan],
    'kunjungan': [fotoPintuMasuk],
  };

  /// Semua foto sesuai urutan tampil, untuk daftar sumber foto.
  static final List<FotoPasar> semuaFoto = [
    fotoUtama,
    ...galeri,
    for (final b in bagian) ...?fotoBagian[b.id],
  ];

  /// Catatan pembuka daftar sumber foto.
  static const String catatanFoto =
      'Foto di halaman ini berasal dari Wikimedia Commons dan dipakai sesuai '
      'lisensinya masing-masing. Sebagian besar diambil pada 7 Desember 2025 '
      'dalam kegiatan WikiMuda x Universitas Brawijaya. Foto dapat terpotong '
      'agar pas dengan bingkai, dan foto di kartu paling atas diberi lapisan '
      'warna. Ketuk foto di halaman untuk melihat versi utuhnya.';

  static const List<SumberPasar> sumber = [
    SumberPasar(
      id: 1,
      penerbit: 'detikNews (Muhammad Aminudin)',
      judul:
          'Pasar Oro-Oro Dowo Malang, Pasar Tradisional Sejak Zaman Kolonial',
      url: 'https://news.detik.com/berita-jawa-timur/d-3581268/pasar-oro-oro-dowo-malang-pasar-tradisional-sejak-zaman-kolonial',
      tanggal: '2017-08-01',
    ),
    SumberPasar(
      id: 2,
      penerbit: 'detikNews (Muhammad Aminudin)',
      judul: 'Bersih dan Nyaman, Pasar Oro-Oro Dowo Ramai Dikunjungi',
      url: 'https://news.detik.com/berita-jawa-timur/d-3581537/bersih-dan-nyaman-pasar-oro-oro-dowo-ramai-dikunjungi',
      tanggal: '2017-08-01',
    ),
    SumberPasar(
      id: 3,
      penerbit: 'detikNews (Muhammad Aminudin)',
      judul: 'Fasilitas Modern Pasar Oro-Oro Dowo akan Diadopsi Pasar Klojen',
      url: 'https://news.detik.com/berita-jawa-timur/d-3582664/fasilitas-modern-pasar-oro-oro-dowo-akan-diadopsi-pasar-klojen',
      tanggal: '2017-08-02',
    ),
    SumberPasar(
      id: 4,
      penerbit: 'Republika Online',
      judul: 'Pasar di Malang Ini Ramah Ibu Menyusui dan Difabel',
      url: 'https://ekonomi.republika.co.id/berita/oxads1382/pasar-di-malang-ini-ramah-ibu-menyusui-dan-difabel',
      tanggal: '2017-10-04',
    ),
    SumberPasar(
      id: 5,
      penerbit: 'Republika Online',
      judul: 'Mendag Resmikan Pasar Tradisional Percontohan di Malang',
      url: 'https://news.republika.co.id/berita/o4yh6d280/mendag-resmikan-pasar-tradisional-percontohan-di-malang',
      tanggal: '2016-04-01',
    ),
    SumberPasar(
      id: 6,
      penerbit: 'Republika Online (sumber: Antara)',
      judul: 'Kota Malang Segera Miliki Pasar Oleh-Oleh',
      url: 'https://news.republika.co.id/berita/o0j91n284/kota-malang-segera-miliki-pasar-oleholeh',
      tanggal: '2016-01-06',
    ),
    SumberPasar(
      id: 7,
      penerbit: 'Republika Online',
      judul: 'Pemerintah Prioritaskan Revitalisasi 5.000 Pasar Tradisional',
      url: 'https://ekonomi.republika.co.id/berita/o4yly7382/pemerintah-prioritaskan-revitalisasi-5000-pasar-tradisional',
      tanggal: '2016-04-01',
    ),
    SumberPasar(
      id: 8,
      penerbit: 'Malang Post (M Abd Rahman Rozzi)',
      judul:
          'Di Kayutangan, Voluptaria Beberkan Cara Jaga Situs Heritage Kota '
          'Malang',
      url: 'https://malang-post.com/?p=40594',
      tanggal: '2023-04-01',
    ),
    SumberPasar(
      id: 9,
      penerbit:
          'Historia Madania: Jurnal Ilmu Sejarah Vol. 6 No. 1 (Choirunnisak & '
          'Hendra Afiyanto)',
      judul:
          'Gemeente Malang: Keruangan, Segregasi, dan Potensi Wilayah '
          '1914-1940',
      url: 'https://journal.uinsgd.ac.id/index.php/historia/article/download/18422/7218',
      tanggal: '2022',
    ),
    SumberPasar(
      id: 10,
      penerbit:
          'Repository Universitas Airlangga (skripsi Ilmu Sejarah, Purwaning '
          'Retnowati)',
      judul:
          'Perkembangan Kota Malang 1914-1940: Suatu Tinjauan Sosial-Ekonomi, '
          'Bab III',
      url: 'https://repository.unair.ac.id/129699/3/6.%20BAB%20III.pdf',
      tanggal: 'diunggah 2024',
    ),
    SumberPasar(
      id: 11,
      penerbit:
          'Repository Universitas Airlangga (skripsi Ilmu Sejarah, Purwaning '
          'Retnowati)',
      judul:
          'Perkembangan Kota Malang 1914-1940: Suatu Tinjauan Sosial-Ekonomi, '
          'Bab II',
      url: 'https://repository.unair.ac.id/129699/9/5.%20BAB%20II.pdf',
      tanggal: 'diunggah 2024',
    ),
    SumberPasar(
      id: 12,
      penerbit: 'detikJatim (Mira Rachmalia)',
      judul:
          '3 Taman Peninggalan Belanda di Malang yang Masih Eksis hingga Kini',
      url: 'https://www.detik.com/jatim/wisata/d-8189269/3-taman-peninggalan-belanda-di-malang-yang-masih-eksis-hingga-kini',
      tanggal: '2025-11-01',
    ),
    SumberPasar(
      id: 13,
      penerbit:
          'Wiktionary (mengutip Kamus Basa Jawa/Bausastra Jawa, Balai Bahasa '
          'Yogyakarta, 2011)',
      judul: 'ara-ara',
      url: 'https://en.wiktionary.org/wiki/ara-ara',
      tanggal: 'diakses 2026-12',
    ),
    SumberPasar(
      id: 14,
      penerbit:
          'Wiktionary (mengutip Kamus Basa Jawa/Bausastra Jawa, Balai Bahasa '
          'Yogyakarta, 2011)',
      judul: 'dawa (ꦢꦮ)',
      url: 'https://en.wiktionary.org/wiki/%EA%A6%A2%EA%A6%AE',
      tanggal: 'diakses 2026-12',
    ),
    SumberPasar(
      id: 15,
      penerbit: 'Okezone Economy',
      judul: 'Ada 6 Pasar Rakyat Baru Bersertifikat SNI',
      url: 'https://economy.okezone.com/read/2018/01/31/320/1852795/ada-6-pasar-rakyat-baru-bersertifikat-sni?page=all',
      tanggal: '2018-01-31',
    ),
    SumberPasar(
      id: 16,
      penerbit: 'Badan Standardisasi Nasional (menyadur VIVA)',
      judul:
          'Pasar Oro-oro Dowo, Satu-satunya Pasar Ber-SNI Bayarnya Non Tunai',
      url: 'https://bsn.go.id/main/berita/detail/10778/pasar-oro-oro-dowo-satu-satunya-pasar-ber-sni-bayarnya-non-tunai',
      tanggal: '2019-12-11',
    ),
    SumberPasar(
      id: 17,
      penerbit: 'JatimTIMES',
      judul:
          'Diskopindag Kota Malang Targetkan Pasar Kasin Ber-SNI Tahun Depan',
      url: 'https://jatimtimes.com/baca/254974/20211126/131200/privacy',
      tanggal: '2021-11-26',
    ),
    SumberPasar(
      id: 18,
      penerbit: 'Malang Post (Wulan Indriyani)',
      judul:
          'Baru Dua Pasar Tradisional yang Bersertifikasi SNI di Kota Malang',
      url: 'https://malang-post.com/?p=72160',
      tanggal: '2025-02-05',
    ),
    SumberPasar(
      id: 19,
      penerbit: 'JatimTIMES',
      judul:
          'Pemkot Malang Gaspol Standardisasi Pasar, Tiga Pasar Tradisional '
          'Dibidik Raih SNI 2026',
      url: 'https://jatimtimes.com/baca/352221/20251230/195800/privacy',
      tanggal: '2025-12-30',
    ),
    SumberPasar(
      id: 20,
      penerbit: 'Ketik.com',
      judul: '90 Persen Pedagang Pakai QRIS, Pasar Oro-Oro Dowo Berstandar SNI',
      url: 'https://ketik.com/malang/ekonomi-bisnis/90-persen-pedagang-pakai-qris-pasar-oro-oro-dowo-berstandar-sni',
      tanggal: '2026-07-22',
    ),
    SumberPasar(
      id: 21,
      penerbit: 'ANTARA News',
      judul:
          'Pasar Oro-Oro Dowo jadi percontohan menuju normal baru di Kota '
          'Malang',
      url: 'https://www.antaranews.com/berita/1526488/pasar-orooro-dowo-jadi-percontohan-menuju-normal-baru-di-kota-malang',
      tanggal: '2020-05-31',
    ),
    SumberPasar(
      id: 22,
      penerbit: 'JatimTIMES',
      judul: 'Pasar Oro-Oro Dowo, jadi Pasar Tangguh Semeru Pertama di Kota Malang',
      url: 'https://jatimtimes.com/baca/217573/20200629/133500/privacy',
      tanggal: '2020-06-29',
    ),
    SumberPasar(
      id: 23,
      penerbit: 'JatimTIMES',
      judul:
          'Diapresiasi, Pasar Oro-Oro Dowo Jadi Percontohan Penerapan Protokol '
          'Covid-19 di Jatim',
      url: 'https://jatimtimes.com/baca/215734/20200531/142800/privacy',
      tanggal: '2020-05-31',
    ),
    SumberPasar(
      id: 24,
      penerbit: 'JatimTIMES',
      judul: 'Ada E-Pasar, Belanja di Pasar Tradisional Semakin Mudah',
      url: 'https://jatimtimes.com/baca/217954/20200704/160200/privacy',
      tanggal: '2020-07-04',
    ),
    SumberPasar(
      id: 25,
      penerbit: 'detikFinance (Erika Dyah)',
      judul:
          'Pasar Digital Oro-Oro Dowo, Solusi Pedagang Tetap Strong Saat '
          'Pandemi',
      url: 'https://finance.detik.com/berita-ekonomi-bisnis/d-5490073/pasar-digital-oro-oro-dowo-solusi-pedagang-tetap-strong-saat-pandemi',
      tanggal: '2021-03-11',
    ),
    SumberPasar(
      id: 26,
      penerbit: 'JatimTIMES',
      judul:
          'Belanja Murah dan Mudah, Bisa Pesan Online di 7 Pasar Rakyat Kota '
          'Malang Ini!',
      url: 'https://jatimtimes.com/baca/216957/20200619/111400/privacy',
      tanggal: '2020-06-19',
    ),
    SumberPasar(
      id: 27,
      penerbit: 'JDIH Pemerintah Kota Malang',
      judul:
          'Peraturan Walikota Malang Nomor 79 Tahun 2016 tentang UPT Pasar '
          'pada Dinas Perdagangan',
      url: 'https://jdih.malangkota.go.id/laravel/storage/upload_file_hukum/PERWAL_079_TAHUN_2016_TENTANG_SO_DAN_TUSI_UPT_PASAR.pdf',
      tanggal: '2016-12-22',
    ),
    SumberPasar(
      id: 28,
      penerbit: 'Dwipa News',
      judul: 'Revitalisasi Pasar Oro-oro Dowo, Pedagang Mulai Berjualan di TPS',
      url: 'https://www.dwipanews.com/2015/09/revitalisasi-pasar-oro-oro-dowo-pedagang-mulai-berjualan-di-tps',
      tanggal: '2015-09-10',
    ),
    SumberPasar(
      id: 29,
      penerbit: 'Jurnalis Malang',
      judul: 'Menteri Perdagangan Resmikan Pasar Oro-Oro Dowo',
      url: 'https://jurnalismalang.com/index.php/2016/04/01/menteri-perdagangan-resmikan-pasar-oro-oro-dowo/',
      tanggal: '2016-04-01',
    ),
    SumberPasar(
      id: 30,
      penerbit: 'BangsaOnline',
      judul: 'Menteri Perdagangan Resmikan Pasar Oro-oro Dowo Malang',
      url: 'https://www.bangsaonline.com/berita/21189/menteri-perdagangan-resmikan-pasar-oro-oro-dowo-malang',
      tanggal: '2016-04-01',
    ),
    SumberPasar(
      id: 31,
      penerbit: 'SeputarMalang.com',
      judul:
          'Sensasi Belanja di Pasar Rakyat Oro Oro Dowo, Pasar Tradisional '
          'Nuansa Supermarket',
      url: 'https://seputarmalang.com/balaikota/sensasi-belanja-di-pasar-rakyat-oro-oro-dowo-pasar-tradisional-nuansa-supermarket/439/',
      tanggal: '2018-11-05',
    ),
    SumberPasar(
      id: 32,
      penerbit:
          'Atlantis Press (Advances in Economics, Business and Management '
          'Research vol. 64, PICEEBA-2 2018)',
      judul:
          'The Analysis of Market Retribution toward Local Income in Malang '
          '(Case Study in Oro-oro Dowo Market after Revitalization)',
      url: 'https://www.atlantis-press.com/article/125908011.pdf',
      tanggal: '2019',
    ),
    SumberPasar(
      id: 33,
      penerbit: 'Sekarangaja',
      judul: 'Semakin Ramai, Pasar Oro-Oro Dowo Tambah Trolley',
      url: 'https://sekarangaja.com/semakin-ramai-pasar-oro-oro-dowo-tambah-trolley/',
      tanggal: '2025-04-14',
    ),
    SumberPasar(
      id: 34,
      penerbit: 'JatimTIMES',
      judul:
          '5 Pasar Tradisional di Kota Malang Disulap Diskopindag Jadi '
          'Tongkrongan Anak Muda',
      url: 'https://jatimtimes.com/baca/324012/20241030/170800/privacy',
      tanggal: '2024-10-30',
    ),
    SumberPasar(
      id: 35,
      penerbit: 'Malang Post',
      judul:
          'Wali Kota Malang Ingin Pasar Tradisional Tiru Pasar Klojen dan Oro '
          'Oro Dowo',
      url: 'https://malang-post.com/?p=74800',
      tanggal: '2025-04-05',
    ),
    SumberPasar(
      id: 36,
      penerbit: 'Radar Malang (Jawa Pos), Aditya Novrian',
      judul:
          'Pasar Oro-Oro Dowo, Sentra Kuliner Kota Malang yang Penuh Sejarah',
      url: 'https://radarmalang.jawapos.com/berita-terbaru/815355786/pasar-oro-oro-dowo-sentra-kuliner-kota-malang-yang-penuh-sejarah',
      tanggal: '2024-11-27',
    ),
    SumberPasar(
      id: 37,
      penerbit: 'Radar Malang (Jawa Pos)',
      judul: 'Sarapan Tradisional di Pasar Rakyat Oro-Oro Dowo Malang',
      url: 'https://radarmalang.jawapos.com/wisata-kuliner/2407170033/sarapan-tradisional-di-pasar-rakyat-oro-oro-dowo-malang',
      tanggal: '2024-07-17',
    ),
    SumberPasar(
      id: 38,
      penerbit: 'Traveloka',
      judul: 'Jajal Wisata Kuliner Pasar Oro Oro Dowo yang Viral',
      url: 'https://www.traveloka.com/id-id/explore/destination/kuliner-pasar-oro-oro-dowo-acc/432220',
      tanggal: '2025-06-21',
    ),
    SumberPasar(
      id: 39,
      penerbit: 'JatimTIMES',
      judul: 'Intip 5 Rekomendasi Jajanan Legit Pasar Oro-Oro Dowo',
      url: 'https://jatimtimes.com/baca/296607/20230916/154900/privacy',
      tanggal: '2023-09-16',
    ),
    SumberPasar(
      id: 40,
      penerbit: 'JawaPos.com (Mohammad Maulana Iqbal)',
      judul:
          '9 Kuliner Legend yang Wajib Dicoba Saat di Pasar Oro-oro Dowo '
          'Malang',
      url: 'https://www.jawapos.com/kuliner/2605050137/9-kuliner-legend-yang-wajib-dicoba-saat-di-pasar-oro-oro-dowo-malang-dari-jajanaan-hingga-makanan',
      tanggal: '2026-05-05',
    ),
    SumberPasar(
      id: 41,
      penerbit: 'JawaPos.com (Mohammad Maulana Iqbal)',
      judul:
          'Berburu 9 Kuliner di Pasar Oro Oro Dowo Malang, Surga Jajanan '
          'Legendaris yang Viral',
      url: 'https://www.jawapos.com/kuliner/2610100041/berburu-9-kuliner-di-pasar-oro-oro-dowo-malang-surga-jajanan-legendaris-yang-viral',
      tanggal: '2026-10-10',
    ),
    SumberPasar(
      id: 42,
      penerbit: 'Disway Malang',
      judul:
          'Stand Bagoplek di Pasar Oro-Oro Dowo Malang Ramai Diserbu Pembeli '
          'dari Berbagai Kalangan',
      url: 'https://malang.disway.id/kulineran-pelesiran/read/14141/stand-bagoplek-di-pasar-oro-oro-dowo-malang-ramai-diserbu-pembeli-dari-berbagai-kalangan',
      tanggal: '2026-05-05',
    ),
    SumberPasar(
      id: 43,
      penerbit: 'JatimTIMES',
      judul: '5 Kuliner Hidden Gem di Malang, Tak Banyak yang Tahu!',
      url: 'https://jatimtimes.com/baca/351326/20251214/171700/privacy',
      tanggal: '2025-12-14',
    ),
    SumberPasar(
      id: 44,
      penerbit: 'Fimela',
      judul: 'Tren Pasar Tradisional yang Menjadi Pusat Kuliner Kekinian',
      url: 'https://www.fimela.com/food/read/6095990/tren-pasar-tradisional-yang-menjadi-pusat-kuliner-kekinian',
      tanggal: '2025-07-04',
    ),
    SumberPasar(
      id: 45,
      penerbit: 'JatimTIMES',
      judul:
          'Tak Tergerus Zaman, Jajanan Tradisional Lezat di Malang Ini Masih '
          'Banyak Penggemar',
      url: 'https://jatimtimes.com/baca/285132/20230308/203000/privacy',
      tanggal: '2023-03-09',
    ),
    SumberPasar(
      id: 46,
      penerbit: 'JawaPos.com (Ajilan Fauza Fathayanie)',
      judul:
          'Liburan ke Malang Wajib Mampir dan Cicipi 5 Jajanan Enak Sekaligus '
          'Murah Meriah di Pasar Oro-Oro Dowo Malang',
      url: 'https://www.jawapos.com/kuliner/2512110137/liburan-ke-malang-wajib-mampir-dan-cicipi-5-jajanan-enak-sekaligus-murah-meriah-di-pasar-oro-oro-dowo-malang',
      tanggal: '2025-12-11',
    ),
    SumberPasar(
      id: 47,
      penerbit: 'Malang Post',
      judul: 'Gen Z Mulai Migrasi, Tongkrongannya ke Pasar Tradisional',
      url: 'https://malang-post.com/?p=67529',
      tanggal: '2024-10-30',
    ),
    SumberPasar(
      id: 48,
      penerbit: 'Malang Post',
      judul: 'Jika Separuh Pasar Ber-SNI, Sumbang PAD Rp10 Miliar',
      url: 'https://malang-post.com/?p=66341',
      tanggal: '2024-10-10',
    ),
    SumberPasar(
      id: 49,
      penerbit: 'JatimTIMES',
      judul:
          'Pastikan Kenyamanan Pelanggan, 7 Pedagang di Pasar Oro-oro Dowo '
          'Terima Sertifikat Halal',
      url: 'https://jatimtimes.com/baca/324124/20241101/111300/privacy',
      tanggal: '2024-11-01',
    ),
    SumberPasar(
      id: 50,
      penerbit: 'JatimTIMES',
      judul: 'Wujudkan Pasar Sehat, Dinkes Kota Malang Jalin Kolaborasi',
      url: 'https://jatimtimes.com/baca/253768/20211110/160300/privacy',
      tanggal: '2021-11-10',
    ),
    SumberPasar(
      id: 51,
      penerbit:
          'UJDIH BPK Perwakilan Provinsi Jawa Tengah (catatan berita dari '
          'Suara Merdeka Muria, Zonanews, ISKNews)',
      judul:
          'Tiru Pasar Oro-Oro Dowo Malang, Dinas Perdagangan Kudus Rintis '
          'Program Pasar Bersih',
      url: 'https://jateng.bpk.go.id/wp-content/uploads/2024/08/124.pdf',
      tanggal: '2024-07-17',
    ),
    SumberPasar(
      id: 52,
      penerbit: 'TIMES Indonesia',
      judul:
          'Pasar Rakyat Oro-oro Dowo Malang, Simbol Transformasi Pasar '
          'Tradisional Menuju Modernitas',
      url: 'https://timesindonesia.co.id/ekonomi/529534/pasar-rakyat-orooro-dowo-malang-simbol-transformasi-pasar-tradisional-menuju-modernitas',
      tanggal: 'sekitar 2025-02-27 (tanggal tidak tercantum di halaman)',
    ),
    SumberPasar(
      id: 53,
      penerbit: 'TIMES Indonesia',
      judul: 'Melihat Dampak Besar Revitalisasi Pasar Rakyat Kota Malang',
      url: 'https://timesindonesia.co.id/peristiwa-daerah/450875/melihat-dampak-besar-revitalisasi-pasar-rakyat-kota-malang',
      tanggal: '2023-04-05',
    ),
    SumberPasar(
      id: 54,
      penerbit: 'Jurnal Respon Publik Vol. 19 No. 5 (Universitas Islam Malang)',
      judul:
          'Strategi Revitalisasi Pasar Tradisional dalam Upaya Pemberdayaan '
          'Pasar Oro-Oro Dowo Kota Malang',
      url:
          'https://jim.unisma.ac.id/index.php/rpp/article/download/27943/21186',
      tanggal: '2025',
    ),
    SumberPasar(
      id: 55,
      penerbit: 'JatimTIMES',
      judul:
          'Satu Arah di Pasar Oro-Oro Dowo Dapat Respons Positif Masyarakat, '
          'Wali Kota Malang: Kita Tata Terus',
      url: 'https://jatimtimes.com/baca/342901/20250802/150000/privacy',
      tanggal: '2025-08-02',
    ),
    SumberPasar(
      id: 56,
      penerbit: 'Malang Post (Iwan Kaconk)',
      judul:
          'Tata Arus Lalin di Pasar Oro-oro Dowo, Wali Kota Wahyu Nemu '
          'Pemikiran Baru',
      url: 'https://malang-post.com/?p=80303',
      tanggal: '2025-08-03',
    ),
    SumberPasar(
      id: 57,
      penerbit: 'JatimTIMES',
      judul:
          'Kota Malang Masuk Top 45 Inovasi Pelayanan Publik Sepasar Pedas '
          'Kemen PANRB',
      url: 'https://jatimtimes.com/baca/219778/20200729/194500/kota-malang-masuk-top-45-inovasi-pelayanan-publik-sepasar-pedas-kemen-panrb',
      tanggal: '2020-07-30',
    ),
    SumberPasar(
      id: 58,
      penerbit: 'MalangTIMES',
      judul:
          'Pasar Oro-Oro Dowo Jadi Percontohan, Keberlanjutan Pasar Rakyat '
          'Masih jadi Perhatian',
      url: 'https://malangtimes.com/baca/3331352498/20261024/174600/pasar-oro-oro-dowo-jadi-percontohan-keberlanjutan-pasar-rakyat-masih-jadi-perhatian',
      tanggal: '2026-10-24',
    ),
  ];

  /// Peta nomor -> sumber, untuk penanda [n] pada fakta.
  static final Map<int, SumberPasar> sumberById = {
    for (final s in sumber) s.id: s,
  };
}
