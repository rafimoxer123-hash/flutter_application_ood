import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';
import 'package:flutter_application_ood/features/home/views/home_page.dart';
import 'package:flutter_application_ood/features/home/views/notifikasi_page.dart';
import 'package:flutter_application_ood/features/home/views/main_tab_controller.dart';
import 'package:flutter_application_ood/features/home/views/widgets/app_bottom_nav.dart';
import 'package:flutter_application_ood/features/warung/views/warung_list_page.dart';
import 'package:flutter_application_ood/features/warung/views/detail_warung_page.dart';
import 'package:flutter_application_ood/features/warung/models/warung_model.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';
import 'package:flutter_application_ood/features/cart/views/shopping_cart_page.dart';
import 'package:flutter_application_ood/features/cart/views/address_modal.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/cart_manager.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';

class KategoriKulinerPage extends StatefulWidget {
  final String initialCategory;

  const KategoriKulinerPage({
    super.key,
    this.initialCategory = 'Jajanan Manis',
  });

  @override
  State<KategoriKulinerPage> createState() => _KategoriKulinerPageState();
}

class _KategoriKulinerPageState extends State<KategoriKulinerPage> {
  // Tab aktif pada Bottom Navigation Bar
  final int _currentNavIndex = 1;

  // Skema warna konsisten Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _bodyBackground = Color(0xFFF9F8F3);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE5E2D9);

  // Kategori terpilih
  late String _selectedCategory;
  final List<String> _categories = [
    'Makanan Berat',
    'Sate & Bakar',
    'Jajanan Manis',
    'Kopi & Minuman',
  ];

  // Kunci foto tiap kartu menu favorit (satu per urutan kartu). Dipakai sebagai
  // titik awal animasi "terbang ke keranjang" saat kartunya diketuk.
  final Map<int, GlobalKey> _favPhotoKeys = {};

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  // Data dinamis berdasarkan kategori
  Map<String, dynamic> _getCategoryData(String category) {
    switch (category) {
      case 'Kopi & Minuman':
        return {
          'title': 'Kopi & Minuman',
          'icon': Icons.coffee_rounded,
          'count': '7 warung',
          'description': 'Kopi seduh, minuman segar, dan wedang.',
          'searchHint': 'Cari kopi, es dawet, atau warung...',
          'subFilters': ['Semua menu', 'Dingin', 'Hangat', 'Harga ▾'],
          'favTitle': 'Minuman favorit',
          'favSubtitle': 'Teman sarapan dan pelengkap makan siang.',
          'favorites': [
            {
              'name': 'Es Kopi Susu',
              'place': 'Kopi Pasar Pak Budi',
              'desc': 'Gelas · gula aren',
              'price': 12000,
              'tag': 'Terlaris',
              'image': 'https://images.unsplash.com/photo-1517256064527-09c73fc73e38?auto=format&fit=crop&w=400&q=80',
            },
            {
              'name': 'Es Dawet Gula Aren',
              'place': 'Dawet Ayu Bu Tini',
              'desc': 'Gelas · santan segar',
              'price': 8000,
              'tag': 'Favorit',
              'image': 'https://images.unsplash.com/photo-1551024709-8f23befc6f87?auto=format&fit=crop&w=400&q=80',
            },
          ],
          'warungTitle': 'Warung kopi & minuman',
          'warungSubtitle': '4 dari 7 warung · menu tersedia hari ini',
          'warungs': [
            {
              'name': 'Kopi Pasar Pak Budi',
              'rating': 4.9,
              'time': 'Siap 5–10 menit',
              'menu': 'Es kopi susu · Rp12.000',
              'tag': 'Kopi seduh segar',
              'image': 'https://images.unsplash.com/photo-1501339847302-ac426a4a7cbb?auto=format&fit=crop&w=400&q=80',
            },
            {
              'name': 'Dawet Ayu Bu Tini',
              'rating': 4.8,
              'time': 'Siap 5–10 menit',
              'menu': 'Es dawet gula aren · Rp8.000',
              'tag': 'Gula aren asli',
              'image': 'https://images.unsplash.com/photo-1551024709-8f23befc6f87?auto=format&fit=crop&w=400&q=80',
            },
            {
              'name': 'Es Jeruk Pak Slamet',
              'rating': 4.7,
              'time': 'Siap 5–10 menit',
              'menu': 'Es jeruk peras · Rp7.000',
              'tag': 'Jeruk peras segar',
              'image': 'https://images.unsplash.com/photo-1613478223719-2ab802602423?auto=format&fit=crop&w=400&q=80',
            },
            {
              'name': 'Wedang Rempah Bu Lastri',
              'rating': 4.8,
              'time': 'Siap 5–10 menit',
              'menu': 'Wedang jahe · Rp8.000',
              'tag': 'Hangat & berempah',
              'image': 'https://images.unsplash.com/photo-1544787219-7f47ccb76574?auto=format&fit=crop&w=400&q=80',
            },
          ],
          'moreText': 'Lihat 3 warung lainnya →',
          'bottomNotice':
              '☕ Pilih tingkat gula dan es saat menambahkan minuman.',
        };
      case 'Makanan Berat':
        return {
          'title': 'Makanan Berat',
          'icon': Icons.lunch_dining_rounded,
          'count': '16 warung',
          'description':
              'Aneka nasi ramesan, olahan daging, dan makanan kenyang pasar.',
          'searchHint': 'Cari nasi rames, pecel, rawon, atau warung...',
          'subFilters': ['Semua menu', 'Buka sekarang', 'Harga ▾'],
          'favTitle': 'Menu terlaris',
          'favSubtitle': 'Sajian porsi mantap khas pedagang pasar.',
          'favorites': [
            {
              'name': 'Nasi Ayam Kampung',
              'place': 'Nasi Buk Hj. Supina',
              'desc': 'Porsi · lalapan & sambal',
              'price': 25000,
              'tag': 'Terlaris',
              'image': 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=400&q=80',
            },
            {
              'name': 'Sego Liwet Bakar Ayam',
              'place': 'Sego Liwet Bakar Kemangi',
              'desc': 'Porsi · daun pisang',
              'price': 25000,
              'tag': 'Favorit',
              'image': 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=400&q=80',
            },
          ],
          'warungTitle': 'Warung makanan berat',
          'warungSubtitle': 'Pilihan warung legendaris Pasar Oro-Oro Dowo',
          'warungs': [
            {
              'name': 'Nasi Buk Hj. Supina',
              'rating': 4.9,
              'time': 'Siap 10–15 menit',
              'menu': 'Nasi campur buk · Rp25.000',
              'tag': 'Legendaris Malang',
              'image': 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?auto=format&fit=crop&w=400&q=80',
            },
            {
              'name': 'Sego Liwet Bakar Kemangi',
              'rating': 4.8,
              'time': 'Siap 10–15 menit',
              'menu': 'Sego liwet bakar · Rp25.000',
              'tag': 'Bakar rempah',
              'image': 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=400&q=80',
            },
          ],
          'moreText': 'Lihat 14 warung lainnya →',
          'bottomNotice':
              '🍲 Makanan disajikan hangat langsung saat pesanan dibuat.',
        };
      case 'Sate & Bakar':
        return {
          'title': 'Sate & Bakar',
          'icon': Icons.outdoor_grill_rounded,
          'count': '8 warung',
          'description': 'Sate ayam, kambing, dan aneka bakaran rempah.',
          'searchHint': 'Cari sate ayam, kambing, bakar bumbu...',
          'subFilters': ['Semua menu', 'Buka sekarang', 'Harga ▾'],
          'favTitle': 'Bakaran favorit',
          'favSubtitle': 'Aroma bakaran arang khas bumbu kacang.',
          'favorites': [
            {
              'name': 'Sate Ayam Bumbu Kacang',
              'place': 'Sate Mari Kerjo (Marjo)',
              'desc': '10 tusuk + lontong',
              'price': 20000,
              'tag': 'Terlaris',
              'image': 'https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=400&q=80',
            },
            {
              'name': 'Sate Kambing Muda',
              'place': 'Sate Mari Kerjo (Marjo)',
              'desc': '10 tusuk + sambal kecap',
              'price': 32000,
              'tag': 'Favorit',
              'image': 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?auto=format&fit=crop&w=400&q=80',
            },
          ],
          'warungTitle': 'Warung sate & bakar',
          'warungSubtitle': 'Pilihan sate dan bakaran terfavorit',
          'warungs': [
            {
              'name': 'Sate Mari Kerjo (Marjo)',
              'rating': 5.0,
              'time': 'Siap 15–20 menit',
              'menu': 'Sate ayam & kambing · Rp20.000',
              'tag': 'Bumbu kacang kental',
              'image': 'https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=400&q=80',
            },
          ],
          'moreText': 'Lihat 7 warung lainnya →',
          'bottomNotice': '🔥 Dibakar dengan arang batok kelapa pilihan.',
        };
      case 'Jajanan Manis':
      default:
        return {
          'title': 'Jajanan Manis',
          'icon': Icons.cake_rounded,
          'count': '16 warung',
          'description':
              'Aneka kue basah, jajanan pasar tradisional, dan camilan manis.',
          'searchHint': 'Cari klepon, lupis, kue basah, atau warung...',
          'subFilters': ['Semua menu', 'Buka sekarang', 'Harga ▾'],
          'favTitle': 'Menu favorit',
          'favSubtitle': 'Manis legit, cocok untuk camilan sore.',
          'favorites': [
            {
              'name': 'Klepon Pandan',
              'place': 'Jajanan Pasar Bu Ka',
              'desc': '10 pcs isi gula merah',
              'price': 12000,
              'tag': 'Terlaris',
              'image': 'https://images.unsplash.com/photo-1509440159596-0249088772ff?auto=format&fit=crop&w=400&q=80',
            },
            {
              'name': 'Lupis Ketan Kelapa',
              'place': 'Toko Kue Mbok Sum',
              'desc': 'Porsi saus gula merah',
              'price': 15000,
              'tag': 'Favorit',
              'image': 'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?auto=format&fit=crop&w=400&q=80',
            },
          ],
          'warungTitle': 'Warung jajanan manis',
          'warungSubtitle': '8 dari 16 warung · menu tersedia hari ini',
          'warungs': [
            {
              'name': 'Jajanan Pasar Bu Ka',
              'rating': 4.9,
              'time': 'Siap 10–15 menit',
              'menu': 'Klepon, lupis, cenil · Rp12.000',
              'tag': 'Kue tradisional',
              'image': 'https://images.unsplash.com/photo-1509440159596-0249088772ff?auto=format&fit=crop&w=400&q=80',
            },
            {
              'name': 'Toko Kue Mbok Sum',
              'rating': 4.8,
              'time': 'Siap 10–15 menit',
              'menu': 'Aneka kue basah & nagasari · Rp10.000',
              'tag': 'Resep legendaris',
              'image': 'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?auto=format&fit=crop&w=400&q=80',
            },
          ],
          'moreText': 'Lihat 8 warung lainnya →',
          'bottomNotice': '🍃 Jajanan dibuat segar setiap hari. Waktu siap tiap warung berbeda.',
        };
    }
  }

  // Mengganti jumlah, menu favorit, dan daftar warung dengan data toko dari
  // WarungRepository (backend), sehingga sama dengan toko di web admin.
  // Teks deskripsi kategori tetap memakai teks bawaan di atas.
  Map<String, dynamic> _withStoreData(Map<String, dynamic> data) {
    final repo = WarungRepository.instance;
    final list = repo.getWarungsByCategory(_selectedCategory);
    const maxShown = 4;

    // Menu warung yang masuk kategori terpilih (mis. hanya minuman di
    // "Kopi & Minuman"). Data contoh lokal tidak punya kategori per menu,
    // jadi semua menunya dipakai.
    List<WarungMenuItem> menusOf(WarungModel w) {
      if (!repo.loadedFromApi) return w.menus;
      return w.menus
          .where(
            (m) =>
                WarungRepository.appCategoryOf(m.description) ==
                _selectedCategory,
          )
          .toList();
    }

    final favorites = <Map<String, dynamic>>[];
    for (final w in list) {
      for (final m in menusOf(w)) {
        if (favorites.length >= 2) break;
        favorites.add({
          'name': m.name,
          'place': w.name,
          // ID backend agar menu bisa dipesan sungguhan ke warung
          'productId': m.productId,
          'warungId': w.id,
          'desc': m.description.isEmpty ? '1 porsi' : m.description,
          'price': m.price,
          'tag': favorites.isEmpty ? 'Terlaris' : 'Favorit',
          'image': m.imageUrl,
        });
      }
    }

    final warungs = list.take(maxShown).map((w) {
      final menus = menusOf(w);
      final menu = menus.isEmpty
          ? 'Menu belum tersedia'
          : '${menus.first.name} · ${_formatCurrency(menus.first.price)}';
      return {
        'name': w.name,
        'rating': w.ratingWithCount,
        'time': 'Buka ${w.openingHours}',
        'menu': menu,
        'tag': w.address,
        'image': w.heroImageUrl,
      };
    }).toList();

    final sisa = list.length - warungs.length;
    return {
      ...data,
      'count': repo.countLabel(_selectedCategory),
      'favorites': favorites,
      'warungs': warungs,
      'warungSubtitle': list.isEmpty
          ? 'Belum ada warung di kategori ini'
          : '${warungs.length} dari ${list.length} warung',
      'moreText': sisa > 0
          ? 'Lihat $sisa warung lainnya →'
          : 'Lihat semua warung →',
    };
  }

  // Format harga Rupiah
  String _formatCurrency(int amount) {
    final formatted = amount.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp$formatted';
  }

  @override
  Widget build(BuildContext context) {
    final catData = _withStoreData(_getCategoryData(_selectedCategory));
    final List favorites = catData['favorites'] as List;
    final List warungs = catData['warungs'] as List;

    return RememberPage(
      name: PageNames.kategoriKuliner,
      // Kategori yang sedang dipilih, agar refresh membuka kategori yang sama
      args: {'category': _selectedCategory},
      child: Scaffold(
        backgroundColor: _bodyBackground,
        body: SafeArea(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ==========================================
                // 1. TOP BAR (Brand Logo & 3 Ikon Aksi)
                // ==========================================
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Brand Logo
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _primaryGreen,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Transform.rotate(
                                angle: -0.2,
                                child: const Icon(
                                  Icons.eco_rounded,
                                  color: Color(0xFF86EFAC),
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                'Pasar Oro-Oro Dowo',
                                style: GoogleFonts.plusJakartaSans(
                                  color: _textColorDark,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // 3 Tombol Top Bar
                      Row(
                        children: [
                          _buildTopCircleButton(
                            icon: Icons.notifications_active_outlined,
                            iconColor: const Color(0xFFD97706),
                            // Navigasi ke Halaman Notifikasi
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const NotifikasiPage(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                          _buildTopCircleButton(
                            icon: Icons.shopping_basket_outlined,
                            iconColor: const Color(0xFF78716C),
                            // Navigasi ke Halaman Keranjang
                            onTap: () {
                              MainTabController.switchTab(2);
                              Navigator.pop(context);
                            },
                          ),
                          const SizedBox(width: 8),
                          _buildTopCircleButton(
                            icon: Icons.person_outline_rounded,
                            iconColor: const Color(0xFF2563EB),
                            // Navigasi ke Halaman Akun / Profil
                            onTap: () {
                              MainTabController.switchTab(3);
                              Navigator.pop(context);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // ==========================================
                // 2. BARIS ALAMAT PENGIRIMAN
                // ==========================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AnimatedBuilder(
                    animation: UserProfileManager.instance,
                    builder: (context, _) {
                      return TapSurface(
                        onTap: () => showDeliveryAddressModal(
                          context,
                          currentAddress: UserProfileManager.instance.address,
                          onAddressSelected: (newAddress) {
                            UserProfileManager.instance.updateAddress(
                              newAddress,
                            );
                          },
                        ),
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: const BorderSide(color: _borderColor),
                        pressedScale: 0.98,
                        child: Padding(
                          // Jarak isi semula 12 x 8, ditambah 1 px tebal garis
                          // tepi (dulu ditambahkan otomatis oleh Container)
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 9,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: Color(0xFFDC2626),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Dikirim ke ',
                                style: GoogleFonts.plusJakartaSans(
                                  color: _textColorMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  '${UserProfileManager.instance.address} ▾',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: _textColorDark,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 12),

                // ==========================================
                // 3. HEADER HIJAU GELAP KATEGORI KULINER
                // ==========================================
                Container(
                  color: _primaryGreen,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Tautan Balik ke Beranda
                      InkWell(
                        // Navigasi kembali ke Beranda
                        onTap: () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          } else {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const HomePage(),
                              ),
                            );
                          }
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.arrow_back_ios_new,
                              size: 11,
                              color: Color(0xFFBACBC2),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Beranda / Kategori kuliner',
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFFBACBC2),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Judul & Ikon Badge
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            catData['title'],
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0x33FFFFFF),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              catData['icon'] as IconData,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),

                      // Keterangan Jumlah Warung
                      RichText(
                        text: TextSpan(
                          text: '${catData['count']} · ',
                          style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF86EFAC),
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                          children: [
                            TextSpan(
                              text: catData['description'],
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white70,
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ==========================================
                // 4. CHIP PILIHAN 4 KATEGORI UTAMA
                // ==========================================
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: _categories.map((cat) {
                      final isSelected = _selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: TapSurface(
                          // Ganti kategori kuliner
                          onTap: () {
                            setState(() {
                              _selectedCategory = cat;
                            });
                          },
                          color: isSelected ? _primaryGreen : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            // Garis tepi tetap digambar di sini (bukan oleh
                            // TapSurface) supaya warnanya langsung berganti
                            // saat kategori dipilih, seperti sebelumnya
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? _primaryGreen
                                    : _borderColor,
                              ),
                            ),
                            child: Text(
                              cat,
                              style: GoogleFonts.plusJakartaSans(
                                color: isSelected
                                    ? Colors.white
                                    : _textColorDark,
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 12),

                // ==========================================
                // 5. SEARCH BAR PENCARIAN MENU / KULINER
                // ==========================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor),
                    ),
                    child: TextField(
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        color: _textColorDark,
                      ),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(
                          Icons.search,
                          color: Color(0xFF9CA3AF),
                          size: 19,
                        ),
                        hintText: catData['searchHint'],
                        hintStyle: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF9CA3AF),
                          fontSize: 12,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // ==========================================
                // 6. FILTER TAMBAHAN (Semua Menu, Buka, Harga)
                // ==========================================
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: (catData['subFilters'] as List<String>).map((
                      filter,
                    ) {
                      final isFirst = filter == catData['subFilters'][0];
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isFirst
                                ? const Color(0xFFF3EFE6)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Text(
                            filter,
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorDark,
                              fontSize: 11.5,
                              fontWeight: isFirst
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 18),

                // ==========================================
                // 7. SECTION: MENU FAVORIT
                // ==========================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        catData['favTitle'],
                        style: GoogleFonts.plusJakartaSans(
                          color: _textColorDark,
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        catData['favSubtitle'],
                        style: GoogleFonts.plusJakartaSans(
                          color: _textColorMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Grid 2 Menu Favorit
                      Row(
                        children: List.generate(favorites.length, (index) {
                          final fav = favorites[index];
                          // Kunci foto kartu ini: titik awal animasi terbang
                          // ke keranjang saat kartunya diketuk
                          final photoKey = _favPhotoKeys.putIfAbsent(
                            index,
                            () => GlobalKey(),
                          );
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: index == 0 ? 8.0 : 0.0,
                                left: index == 1 ? 8.0 : 0.0,
                              ),
                              // Kartu mengecil sedikit saat ditekan
                              child: PressableScale(
                                pressedScale: 0.97,
                                child: Material(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  child: InkWell(
                                    // Aksi saat kartu menu favorit ditekan
                                    onTap: () {
                                      _showAddedSnackBar(
                                        fav,
                                        flyFrom: photoKey.currentContext,
                                      );
                                    },
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: _borderColor),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          // Foto dengan Badge Terlaris / Favorit
                                          Stack(
                                            children: [
                                              ClipRRect(
                                                key: photoKey,
                                                borderRadius:
                                                    const BorderRadius.vertical(
                                                      top: Radius.circular(11),
                                                    ),
                                                child: SizedBox(
                                                  height: 100,
                                                  width: double.infinity,
                                                  child: Image.network(
                                                    fav['image'],
                                                    fit: BoxFit.cover,
                                                    errorBuilder:
                                                        (
                                                          context,
                                                          error,
                                                          stackTrace,
                                                        ) => Container(
                                                          color: Colors
                                                              .grey
                                                              .shade200,
                                                          child: const Icon(
                                                            Icons.restaurant,
                                                            color: Colors.grey,
                                                          ),
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                top: 6,
                                                left: 6,
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    fav['tag'],
                                                    style:
                                                        GoogleFonts.plusJakartaSans(
                                                          color: _primaryGreen,
                                                          fontSize: 9.5,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),

                                          Padding(
                                            padding: const EdgeInsets.all(10),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  fav['name'],
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        color: _textColorDark,
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${fav['place']} · ${fav['desc']}',
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        color: _textColorMuted,
                                                        fontSize: 10,
                                                      ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 8),

                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Text(
                                                      _formatCurrency(
                                                        fav['price'],
                                                      ),
                                                      style:
                                                          GoogleFonts.plusJakartaSans(
                                                            color:
                                                                _textColorDark,
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                    ),
                                                    // Tombol Tambah (+): foto
                                                    // menu terbang dari tombol
                                                    // ini ke ikon Keranjang
                                                    Builder(
                                                      builder: (buttonContext) => TapSurface(
                                                        // Tambah menu favorit ke keranjang
                                                        onTap: () {
                                                          _showAddedSnackBar(
                                                            fav,
                                                            flyFrom:
                                                                buttonContext,
                                                          );
                                                        },
                                                        color: _primaryGreen,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              6,
                                                            ),
                                                        pressedScale: 0.9,
                                                        child: const SizedBox(
                                                          width: 26,
                                                          height: 26,
                                                          child: Icon(
                                                            Icons.add,
                                                            color: Colors.white,
                                                            size: 16,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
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
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ==========================================
                // 8. SECTION: DAFTAR WARUNG
                // ==========================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            catData['warungTitle'],
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorDark,
                              fontSize: 16.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Terpopuler ▾',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        catData['warungSubtitle'],
                        style: GoogleFonts.plusJakartaSans(
                          color: _textColorMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Daftar Warung Terkait
                      ...List.generate(warungs.length, (index) {
                        final item = warungs[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          // Kartu mengecil sedikit saat ditekan
                          child: PressableScale(
                            pressedScale: 0.98,
                            child: Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                // Navigasi ke DetailWarungPage saat warung diklik
                                onTap: () {
                                  _navigateToDetailWarung(item['name']);
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: _borderColor),
                                  ),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: SizedBox(
                                          width: 68,
                                          height: 68,
                                          child: Image.network(
                                            item['image'],
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    Container(
                                                      color:
                                                          Colors.grey.shade200,
                                                      child: const Icon(
                                                        Icons.restaurant,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item['name'],
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                    color: _textColorDark,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.star_rounded,
                                                  size: 14,
                                                  color: Color(0xFFD97706),
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  item['rating'].toString(),
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        color: _textColorDark,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                ),
                                                Text(
                                                  ' · ${item['time']}',
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        color: _textColorMuted,
                                                        fontSize: 11,
                                                      ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              item['menu'],
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                    color: _textColorMuted,
                                                    fontSize: 11,
                                                  ),
                                            ),
                                            const SizedBox(height: 5),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFEF3C7),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                item['tag'],
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                      color: const Color(
                                                        0xFF92400E,
                                                      ),
                                                      fontSize: 9.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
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
                      }),

                      const SizedBox(height: 4),

                      // Tombol Lihat Warung Lainnya (mengecil sedikit saat
                      // ditekan)
                      PressableScale(
                        pressedScale: 0.98,
                        child: SizedBox(
                          width: double.infinity,
                          height: 40,
                          child: OutlinedButton(
                            // Navigasi ke WarungListPage
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const WarungListPage(),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: _borderColor),
                              backgroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              catData['moreText'],
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorDark,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ==========================================
                // 9. BANNER NOTIFIKASI BAWAH
                // ==========================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5EFE3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      catData['bottomNotice'],
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // ==========================================
                // 10. FOOTER PASAR
                // ==========================================
                Container(
                  color: const Color(0xFF0F261C),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '© Pasar Oro-Oro Dowo',
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white60,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        'Malang',
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white60,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // ==========================================
        // 11. BOTTOM NAVIGATION BAR
        // ==========================================
        bottomNavigationBar: AppBottomNav(
          currentIndex: _currentNavIndex,
          // Perpindahan antar tab (indeks logis, lihat AppBottomNav)
          onTap: (index) {
            MainTabController.switchTab(index);
            Navigator.pop(context);
          },
        ),
      ),
    );
  }

  // Notifikasi tambah ke keranjang.
  // [flyFrom] = konteks tombol "+" atau foto kartu yang diketuk; dari situ
  // foto menu terbang ke ikon Keranjang di navigasi bawah.
  void _showAddedSnackBar(Map<String, dynamic> fav, {BuildContext? flyFrom}) {
    final added = CartManager.instance.addItem(
      name: fav['name'] as String,
      price: fav['price'] as int,
      portion: (fav['desc'] ?? '1 porsi') as String,
      imageUrl: (fav['image'] ?? '') as String,
      warungName: (fav['place'] ?? 'Warung Kuliner') as String,
      quantity: 1,
      productId: fav['productId'] as int?,
      warungId: fav['warungId'] as int?,
    );
    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Menu ini tidak dapat ditambahkan ke keranjang.'),
        ),
      );
      return;
    }
    // Berhasil ditambahkan: foto menu terbang ke ikon Keranjang
    if (flyFrom != null) {
      CartFly.run(flyFrom, imageUrl: (fav['image'] ?? '') as String);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${fav['name']} ditambahkan ke keranjang'),
        action: SnackBarAction(
          label: 'Lihat',
          textColor: const Color(0xFFDE8A36),
          // Navigasi ke halaman keranjang
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ShoppingCartPage()),
            );
          },
        ),
        duration: const Duration(seconds: 2),
        // Snackbar bertombol aksi tidak hilang sendiri secara bawaan; tanpa
        // ini ia terus menutupi navigasi bawah
        persist: false,
      ),
    );
  }

  // Navigasi ke detail warung sesuai warung yang dipilih via Repository
  void _navigateToDetailWarung(String warungName) {
    final warung =
        WarungRepository.instance.getWarungByName(warungName) ??
        WarungModel(
          name: warungName,
          rating: 4.8,
          address: 'Pasar Oro-Oro Dowo',
          reviewsCount: 88,
          distance: 'Kuliner Pasar',
          openingHours: '06.00–16.00',
          priceRange: 'Rp 8.000–30.000',
          category: _selectedCategory,
          heroImageUrl: 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?auto=format&fit=crop&w=600&q=80',
          menus: const [
            WarungMenuItem(
              name: 'Menu Spesial',
              description: 'Pilihan menu khas warung pasar',
              price: 15000,
              imageUrl: 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=400&q=80',
            ),
          ],
        );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => DetailWarungPage(warung: warung)),
    );
  }

  // Helper Widget: Tombol Bulat Top Bar
  Widget _buildTopCircleButton({
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return TapSurface(
      onTap: onTap,
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: _borderColor)),
      child: SizedBox(
        width: 32,
        height: 32,
        child: Icon(icon, color: iconColor, size: 16),
      ),
    );
  }
}
