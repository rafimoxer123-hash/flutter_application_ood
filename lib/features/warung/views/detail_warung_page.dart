import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/core/services/store_rating_service.dart';
import 'package:flutter_application_ood/features/warung/views/detail_produk_page.dart';
import 'package:flutter_application_ood/features/market/views/market_page.dart';
import 'package:flutter_application_ood/features/warung/models/warung_model.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';
import 'package:flutter_application_ood/features/cart/views/shopping_cart_page.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/cart_manager.dart';
import 'package:flutter_application_ood/features/warung/viewmodels/favorite_manager.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';

class DetailWarungPage extends StatefulWidget {
  final WarungModel? warung;

  const DetailWarungPage({super.key, this.warung});

  @override
  State<DetailWarungPage> createState() => _DetailWarungPageState();
}

class _DetailWarungPageState extends State<DetailWarungPage> {
  // Filter kategori menu yang sedang dipilih
  int _selectedCategoryIndex = 0;
  final List<String> _categories = [
    'Semua Menu',
    'Makanan Utama',
    'Lauk',
    'Minuman',
    'Camilan',
  ];

  // Skema warna sesuai desain Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _bodyBackground = Color(0xFFF9F8F3);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE2E0D8);

  late WarungModel _warungData;

  @override
  void initState() {
    super.initState();
    // Bila tidak dikirim dari halaman sebelumnya, pakai warung pertama dari
    // backend. Tanpa data warung sama sekali, tampilkan pesan (bukan data contoh).
    final all = WarungRepository.instance.getAllWarungs();
    final warung = widget.warung ?? (all.isNotEmpty ? all.first : null);
    _missing = warung == null;
    _warungData = warung ?? _placeholder;
    _loadReviews();
  }

  bool _missing = false;

  static const _placeholder = WarungModel(
    name: '',
    rating: 0,
    address: '',
    reviewsCount: 0,
    distance: '',
    openingHours: '',
    priceRange: '',
    category: '',
    heroImageUrl: '',
    menus: [],
  );

  Widget _buildMissing() => Scaffold(
    backgroundColor: _bodyBackground,
    appBar: AppBar(backgroundColor: _bodyBackground, elevation: 0),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Warung tidak ditemukan. Kembali lalu pilih warung dari daftar.',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            color: _textColorMuted,
            fontSize: 13,
          ),
        ),
      ),
    ),
  );

  // Ulasan pembeli untuk warung ini (hanya warung dari backend)
  StoreReviews? _reviews;
  bool _reviewsLoading = false;
  String? _reviewsError;

  Future<void> _loadReviews() async {
    final storeId = _warungData.id;
    if (storeId == null) return;
    setState(() {
      _reviewsLoading = true;
      _reviewsError = null;
    });
    try {
      final result = await StoreRatingService.instance.getReviews(storeId);
      if (!mounted) return;
      setState(() {
        _reviews = result;
        _reviewsLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _reviewsError = e.message;
        _reviewsLoading = false;
      });
    }
  }

  static const _namaBulan = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  String _formatDate(DateTime d) =>
      '${d.day} ${_namaBulan[d.month - 1]} ${d.year}';

  Widget _buildStars(int value, {double size = 14}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: List.generate(
      5,
      (i) => Icon(
        i < value ? Icons.star_rounded : Icons.star_outline_rounded,
        size: size,
        color: const Color(0xFFD97706),
      ),
    ),
  );

  Widget _buildReviewTile(StoreReview r) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: const Color(0xFFE8F0EA),
              child: Text(
                r.buyerName.isEmpty ? '?' : r.buyerName[0].toUpperCase(),
                style: GoogleFonts.plusJakartaSans(
                  color: _primaryGreen,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                r.buyerName,
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Text(
              _formatDate(r.updatedAt),
              style: GoogleFonts.plusJakartaSans(
                color: _textColorMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _buildStars(r.rating),
        if (r.comment.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            r.comment,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ],
      ],
    ),
  );

  // Bagian "Ulasan pembeli": 3 ulasan terbaru + tombol lihat semua
  Widget _buildReviewsSection() {
    final data = _reviews;
    Widget body;
    if (_reviewsLoading && data == null) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    } else if (_reviewsError != null && data == null) {
      body = TextButton(
        onPressed: _loadReviews,
        child: Text('Gagal memuat ulasan. Coba lagi'),
      );
    } else if (data == null || data.reviews.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'Belum ada ulasan. Jadilah yang pertama memberi rating!',
          style: GoogleFonts.plusJakartaSans(
            color: _textColorMuted,
            fontSize: 12.5,
          ),
        ),
      );
    } else {
      final shown = data.reviews.take(3).toList();
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: _borderColor),
            _buildReviewTile(shown[i]),
          ],
          if (data.reviews.length > shown.length)
            TextButton(
              onPressed: _openAllReviews,
              child: Text(
                'Lihat semua ${data.count} ulasan',
                style: GoogleFonts.plusJakartaSans(
                  color: _primaryGreen,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
            ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Ulasan pembeli',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (data != null && data.average != null) ...[
                const Icon(
                  Icons.star_rounded,
                  size: 16,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 2),
                Text(
                  '${data.average!.toStringAsFixed(1)} · ${data.count} ulasan',
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          body,
        ],
      ),
    );
  }

  void _openAllReviews() {
    final data = _reviews;
    if (data == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (sheetContext, controller) => ListView.separated(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          itemCount: data.reviews.length + 1,
          separatorBuilder: (_, i) => i == 0
              ? const SizedBox(height: 4)
              : const Divider(height: 1, color: _borderColor),
          itemBuilder: (_, i) {
            if (i == 0) {
              return Text(
                'Semua ulasan · ${_warungData.name}',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              );
            }
            return _buildReviewTile(data.reviews[i - 1]);
          },
        ),
      ),
    );
  }

  // Lembar "Beri rating": 1–5 bintang dan komentar opsional, dikirim ke backend.
  Future<void> _openRatingSheet() async {
    final storeId = _warungData.id;
    if (storeId == null) return;
    final messenger = ScaffoldMessenger.of(context);

    if (!AuthSession.instance.isAuthenticated) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Masuk ke akun dulu untuk memberi rating.'),
        ),
      );
      return;
    }

    // Isi awal dengan rating yang pernah diberikan (bila ada)
    MyStoreRating? existing;
    try {
      existing = await StoreRatingService.instance.getMyRating(storeId);
    } catch (_) {
      existing = null;
    }
    if (!mounted) return;

    var selected = existing?.rating ?? 0;
    var sending = false;
    String? error;
    final commentController = TextEditingController(
      text: existing?.comment ?? '',
    );

    final summary = await showModalBottomSheet<StoreRatingSummary>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          Future<void> submit() async {
            setSheetState(() {
              sending = true;
              error = null;
            });
            try {
              final result = await StoreRatingService.instance.submit(
                storeId: storeId,
                rating: selected,
                comment: commentController.text,
              );
              if (sheetContext.mounted) Navigator.pop(sheetContext, result);
            } on ApiException catch (e) {
              setSheetState(() {
                sending = false;
                error = e.message;
              });
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              20 + MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? 'Beri rating' : 'Ubah rating kamu',
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorDark,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _warungData.name,
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorMuted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    return IconButton(
                      tooltip: '${i + 1} bintang',
                      onPressed: sending
                          ? null
                          : () => setSheetState(() => selected = i + 1),
                      icon: Icon(
                        i < selected
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: const Color(0xFFD97706),
                        size: 34,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: commentController,
                  enabled: !sending,
                  maxLength: 300,
                  maxLines: 3,
                  minLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Ceritakan pengalamanmu (opsional)',
                    hintStyle: GoogleFonts.plusJakartaSans(fontSize: 12.5),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                if (error != null) ...[
                  Text(
                    error!,
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFFB91C1C),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                // Efek tekan hanya saat tombol aktif (sama dengan onPressed)
                PressableScale(
                  pressedScale: 0.98,
                  enabled: selected != 0 && !sending,
                  child: SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      onPressed: selected == 0 || sending ? null : submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              selected == 0
                                  ? 'Pilih jumlah bintang'
                                  : 'Kirim rating',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    commentController.dispose();

    if (summary == null || !mounted) return;
    final updated = WarungRepository.instance.updateRating(
      storeId,
      summary.average,
      summary.count,
    );
    setState(() {
      _warungData =
          updated ?? _warungData.withRating(summary.average, summary.count);
    });
    messenger.showSnackBar(
      const SnackBar(content: Text('Terima kasih! Rating kamu tersimpan.')),
    );
    _loadReviews();
  }

  String _formatCurrency(int amount) {
    return 'Rp ${amount.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_missing) return _buildMissing();
    // Diingat (id & nama warung) agar setelah browser di-refresh
    // halaman detail warung yang sama dibuka kembali.
    return RememberPage(
      name: PageNames.detailWarung,
      args: {'id': _warungData.id, 'name': _warungData.name},
      child: Scaffold(
        backgroundColor: _bodyBackground,
        appBar: AppBar(
          backgroundColor: _bodyBackground,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: _textColorDark),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            'Detail Warung & Menu',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          centerTitle: false,
          actions: [
            AnimatedBuilder(
              animation: FavoriteManager.instance,
              builder: (context, _) {
                final isFavorite = FavoriteManager.instance.isFavorite(
                  _warungData.name,
                );
                return IconButton(
                  tooltip: isFavorite
                      ? 'Hapus dari favorit'
                      : 'Simpan sebagai favorit',
                  icon: Icon(
                    isFavorite
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: isFavorite ? _primaryGreen : _textColorDark,
                  ),
                  onPressed: () =>
                      FavoriteManager.instance.toggleFavorite(_warungData.name),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined, color: _textColorDark),
              tooltip: 'Salin informasi warung',
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(
                    text: '${_warungData.name}\n${_warungData.address}',
                  ),
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Informasi warung disalin.')),
                );
              },
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ==========================================
                // 1. BANNER FOTO WARUNG & STATUS BUKA
                // ==========================================
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.network(
                          _warungData.heroImageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                                color: Colors.grey.shade300,
                                child: const Icon(
                                  Icons.restaurant,
                                  size: 50,
                                  color: Colors.grey,
                                ),
                              ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1A000000),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_circle,
                              color: Color(0xFF16A34A),
                              size: 14,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'BUKA SEKARANG',
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorDark,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // ==========================================
                // 2. KARTU INFORMASI WARUNG
                // ==========================================
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderColor),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x05000000),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              _warungData.name,
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorDark,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  color: Color(0xFFD97706),
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _warungData.ratingLabel,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: const Color(0xFF92400E),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      // Lokasi & ulasan
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: _textColorMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_warungData.address} • ${_warungData.reviewsCount > 0 ? '${_warungData.reviewsCount} ulasan' : _warungData.distance}',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),

                      // Posisi lapak warung di denah pasar. Bila halaman ini
                      // dibuka dari denah, kembali ke denah itu (tidak
                      // menumpuk MarketPage baru).
                      Padding(
                        padding: const EdgeInsets.only(left: 13, top: 2),
                        child: TextButton.icon(
                          onPressed: () => MarketPage.lihatDiDenah(
                            context,
                            warungId: _warungData.id,
                          ),
                          icon: const Icon(Icons.grid_view_rounded, size: 15),
                          label: Text(
                            'Lihat di denah pasar',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: _primaryGreen,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),

                      const SizedBox(height: 6),

                      // Jam buka & range harga
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            size: 15,
                            color: _textColorMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_warungData.openingHours}  •  ${_warungData.priceRange}',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),

                      // Beri rating (hanya untuk toko dari backend)
                      if (_warungData.id != null) ...[
                        const SizedBox(height: 12),
                        PressableScale(
                          pressedScale: 0.98,
                          child: SizedBox(
                            width: double.infinity,
                            height: 38,
                            child: OutlinedButton.icon(
                              onPressed: _openRatingSheet,
                              icon: const Icon(
                                Icons.star_outline_rounded,
                                size: 18,
                                color: Color(0xFFD97706),
                              ),
                              label: Text(
                                'Beri rating warung ini',
                                style: GoogleFonts.plusJakartaSans(
                                  color: _textColorDark,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: _borderColor),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Ulasan pembeli (warung dari backend)
                if (_warungData.id != null) ...[
                  const SizedBox(height: 12),
                  _buildReviewsSection(),
                ],

                const SizedBox(height: 18),

                // ==========================================
                // 3. FILTER KATEGORI MENU (CHIPS)
                // ==========================================
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: List.generate(_categories.length, (index) {
                      final isSelected = _selectedCategoryIndex == index;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        // TapSurface: riak terlihat di atas warna pil dan pil
                        // mengecil sedikit saat ditekan
                        child: TapSurface(
                          onTap: () {
                            setState(() {
                              _selectedCategoryIndex = index;
                            });
                          },
                          color: isSelected ? _primaryGreen : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: BorderSide(
                            color: isSelected ? _primaryGreen : _borderColor,
                          ),
                          child: Padding(
                            // 14/7 ditambah 1 px pengganti tebal garis tepi,
                            // yang kini digambar TapSurface tanpa menggeser isi
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 8,
                            ),
                            child: Text(
                              _categories[index],
                              style: GoogleFonts.plusJakartaSans(
                                color: isSelected
                                    ? Colors.white
                                    : _textColorDark,
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),

                const SizedBox(height: 20),

                // ==========================================
                // 4. DAFTAR MENU PILIHAN
                // ==========================================
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Menu pilihan',
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${_warungData.menus.length} menu tersedia',
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Item Kartu Menu
                ListView.separated(
                  itemCount: _warungData.menus.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final menu = _warungData.menus[index];
                    final card = Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        // Respons klik kartu menu makanan
                        onTap: () {
                          if (_warungData.name.contains('Sego Liwet')) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const DetailProdukPage(),
                              ),
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${menu.name} · ${_formatCurrency(menu.price)}',
                                ),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          }
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Foto Menu
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 72,
                                  height: 72,
                                  child: Image.network(
                                    menu.imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            Container(
                                              color: Colors.grey.shade200,
                                              child: const Icon(
                                                Icons.fastfood,
                                                color: Colors.grey,
                                              ),
                                            ),
                                  ),
                                ),
                              ),

                              const SizedBox(width: 14),

                              // Informasi Nama & Deskripsi
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      menu.name,
                                      style: GoogleFonts.plusJakartaSans(
                                        color: _textColorDark,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      menu.description,
                                      style: GoogleFonts.plusJakartaSans(
                                        color: _textColorMuted,
                                        fontSize: 11.5,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 8),
                                    // Harga
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _primaryGreen,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        _formatCurrency(menu.price),
                                        style: GoogleFonts.plusJakartaSans(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Tombol Tambah ke Keranjang (+)
                              Builder(
                                builder: (buttonContext) => TapSurface(
                                  onTap: () {
                                    final added = CartManager.instance.addItem(
                                      name: menu.name,
                                      price: menu.price,
                                      portion: '1 porsi',
                                      imageUrl: menu.imageUrl,
                                      warungName: _warungData.name,
                                      quantity: 1,
                                      // ID backend: pesanan dikirim ke warung
                                      productId: menu.productId,
                                      warungId: _warungData.id,
                                    );
                                    if (!added) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Data menu tidak valid dan belum dapat ditambahkan.',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    // Foto menu terbang dari tombol ini ke
                                    // tombol "Keranjang (N)" di bar bawah
                                    CartFly.run(
                                      buttonContext,
                                      imageUrl: menu.imageUrl,
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${menu.name} ditambahkan ke keranjang',
                                        ),
                                        action: SnackBarAction(
                                          label: 'Lihat',
                                          textColor: const Color(0xFFDE8A36),
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) =>
                                                    const ShoppingCartPage(),
                                              ),
                                            );
                                          },
                                        ),
                                        duration: const Duration(seconds: 2),
                                        // Snackbar bertombol aksi tidak hilang
                                        // sendiri secara bawaan; tanpa ini ia
                                        // terus menutupi bar keranjang
                                        persist: false,
                                      ),
                                    );
                                  },
                                  color: _primaryGreen,
                                  borderRadius: BorderRadius.circular(8),
                                  child: const SizedBox(
                                    width: 34,
                                    height: 34,
                                    child: Icon(
                                      Icons.add,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                    // Efek tekan: kartu mengecil sedikit lalu memantul kembali
                    return PressableScale(pressedScale: 0.98, child: card);
                  },
                ),

                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
        bottomNavigationBar: AnimatedBuilder(
          animation: CartManager.instance,
          builder: (context, _) {
            if (CartManager.instance.isEmpty) return const SizedBox.shrink();
            // Gaya teks tombol "Keranjang (N)": label dan angkanya memakai
            // gaya yang sama supaya tetap tampak sebagai satu teks
            final cartLabelStyle = GoogleFonts.plusJakartaSans(
              color: const Color(0xFF1E232A),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            );
            return Container(
              color: _primaryGreen,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total keranjang',
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFFBACBC2),
                          fontSize: 11,
                        ),
                      ),
                      // Nominal bergulir ke nilai baru saat keranjang berubah
                      RollingNumber(
                        value: CartManager.instance.subtotal,
                        format: (v) => _formatCurrency(v.toInt()),
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                        alignment: Alignment.centerLeft,
                      ),
                    ],
                  ),
                  // Tempat mendarat foto menu yang terbang dari tombol "+";
                  // tombol meletup kecil saat foto tiba
                  CartFlyTarget(
                    child: PressableScale(
                      pressedScale: 0.96,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const ShoppingCartPage(),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDE8A36),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        // Hanya angka N yang bergulir; label tetap diam
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Keranjang (', style: cartLabelStyle),
                            RollingNumber(
                              value: CartManager.instance.totalItems,
                              style: cartLabelStyle,
                            ),
                            Text(')', style: cartLabelStyle),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
