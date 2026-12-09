import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/services/ai_api_service.dart';
import 'package:flutter_application_ood/features/warung/models/warung_model.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/cart_manager.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';

/// ============================================================================
/// MODEL & LOGIKA PENCARIAN CERDAS AI (SMART NATURAL LANGUAGE SEARCH)
/// ============================================================================

/// Hasil analisis filter pencarian cerdas berbasis AI
class AiSearchResult {
  final List<WarungModel> warungs;
  final String aiBadgeText;
  final String aiExplanation;

  /// true bila hasil berasal dari intensi (murah, sarapan, manis, kopi,
  /// pedas, ...), bukan pencarian kata kunci biasa
  final bool fromIntent;

  /// true bila hasil berasal dari layanan AI backend (mis. Gemini Flash)
  final bool fromExternalAi;

  AiSearchResult({
    required this.warungs,
    required this.aiBadgeText,
    required this.aiExplanation,
    this.fromIntent = true,
    this.fromExternalAi = false,
  });
}

/// Helper Layanan AI untuk melakukan inferensi bahasa alami (NLP Simulation)
class AiSearchHelper {
  /// Chip saran cepat bawaan Asisten AI
  static const List<String> aiSuggestionChips = [
    '✨ Sarapan Legendaris',
    '✨ Di Bawah 15rb',
    '✨ Cemilan Manis Sore',
    '✨ Kopi & Hangout',
    '✨ Pedas Gurih Mantap',
  ];

  /// Logika Penyaringan Pintar berbasis AI
  /// Menganalisis kata kunci pengguna, mencocokkan intensi (budget, waktu, rasa)
  static AiSearchResult filterWarungs({
    required String query,
    required List<WarungModel> allWarungs,
  }) {
    final cleanQuery = query.replaceAll('✨', '').toLowerCase().trim();

    if (cleanQuery.isEmpty) {
      return AiSearchResult(
        warungs: allWarungs,
        aiBadgeText: 'Semua Warung Aktif',
        aiExplanation:
            'Menampilkan seluruh ${allWarungs.length} warung kuliner aktif di Pasar Oro-Oro Dowo.',
        fromIntent: false,
      );
    }

    // 1. INTENSI: Menu Hemat / Di Bawah 15rb / Murah
    // TODO: [AI Model/API Connection] Integrasi ke Gemini API: gemini-1.5-flash untuk intent parsing
    if (cleanQuery.contains('15') ||
        cleanQuery.contains('murah') ||
        cleanQuery.contains('hemat') ||
        cleanQuery.contains('terjangkau')) {
      final matched = allWarungs.where((w) {
        return w.menus.any((m) => m.price <= 15000);
      }).toList();

      return AiSearchResult(
        warungs: matched,
        aiBadgeText: 'Pilihan hemat (< Rp15.000)',
        aiExplanation:
            'Ditemukan ${matched.length} warung dengan pilihan menu di bawah Rp15.000.',
      );
    }

    // 2. INTENSI: Sarapan Legendaris / Pagi Hari
    if (cleanQuery.contains('sarapan') ||
        cleanQuery.contains('pagi') ||
        cleanQuery.contains('legendaris')) {
      final matched = allWarungs.where((w) {
        final hours = w.openingHours.toLowerCase();
        return hours.contains('06.') ||
            hours.contains('07.') ||
            w.name.contains('Buk') ||
            w.name.contains('Liwet');
      }).toList();

      return AiSearchResult(
        warungs: matched,
        aiBadgeText: 'Pilihan sarapan legendaris',
        aiExplanation: matched.isEmpty
            ? 'Tidak ditemukan warung sarapan yang cocok.'
            : 'Warung dengan jam buka pagi atau menu sarapan ditampilkan lebih dulu.',
      );
    }

    // 3. INTENSI: Cemilan Manis Sore / Jajanan Pasar Tradisional
    if (cleanQuery.contains('manis') ||
        cleanQuery.contains('cemil') ||
        cleanQuery.contains('kue') ||
        cleanQuery.contains('sore') ||
        cleanQuery.contains('klepon')) {
      final matched = allWarungs.where((w) {
        return w.hasCategory('Jajanan Manis') ||
            w.menus.any(
              (m) =>
                  m.name.toLowerCase().contains('klepon') ||
                  m.name.toLowerCase().contains('teh') ||
                  m.name.toLowerCase().contains('manis'),
            );
      }).toList();

      return AiSearchResult(
        warungs: matched,
        aiBadgeText: 'Pilihan cemilan manis',
        aiExplanation: matched.isEmpty
            ? 'Tidak ditemukan warung dengan jajanan manis yang cocok.'
            : 'Warung dengan jajanan manis tradisional ditampilkan lebih dulu.',
      );
    }

    // 4. INTENSI: Kopi & Hangout / Nongkrong / Minuman Segar
    if (cleanQuery.contains('kopi') ||
        cleanQuery.contains('hangout') ||
        cleanQuery.contains('nongkrong') ||
        cleanQuery.contains('minum') ||
        cleanQuery.contains('segar')) {
      final matched = allWarungs.where((w) {
        return w.hasCategory('Kopi & Minuman') ||
            w.menus.any(
              (m) =>
                  m.name.toLowerCase().contains('kopi') ||
                  m.name.toLowerCase().contains('teh') ||
                  m.name.toLowerCase().contains('es'),
            );
      }).toList();

      return AiSearchResult(
        warungs: matched,
        aiBadgeText: 'Pilihan kopi & nongkrong',
        aiExplanation: matched.isEmpty
            ? 'Tidak ditemukan warung kopi atau minuman segar yang cocok.'
            : 'Warung kopi dan minuman segar ditampilkan lebih dulu.',
      );
    }

    // 5. INTENSI: Pedas Gurih Mantap / Makanan Berat
    if (cleanQuery.contains('pedas') ||
        cleanQuery.contains('gurih') ||
        cleanQuery.contains('mantap') ||
        cleanQuery.contains('sate') ||
        cleanQuery.contains('bakar')) {
      final matched = allWarungs.where((w) {
        return w.hasCategory('Makanan Berat') ||
            w.hasCategory('Sate & Bakar') ||
            w.menus.any(
              (m) =>
                  m.name.toLowerCase().contains('bakar') ||
                  m.name.toLowerCase().contains('sambal') ||
                  m.name.toLowerCase().contains('sate'),
            );
      }).toList();

      return AiSearchResult(
        warungs: matched,
        aiBadgeText: 'Pilihan pedas & gurih',
        aiExplanation: matched.isEmpty
            ? 'Tidak ditemukan warung dengan menu bakar, sate, atau sambal yang cocok.'
            : 'Warung dengan menu bakar, sate, dan sambal ditampilkan lebih dulu.',
      );
    }

    // 6. Pencarian Fleksibel / Keyword Search (Warung, Menu, Deskripsi)
    final matched = allWarungs.where((w) {
      final matchName = w.name.toLowerCase().contains(cleanQuery);
      final matchCat = w.category.toLowerCase().contains(cleanQuery);
      final matchMenu = w.menus.any(
        (m) =>
            m.name.toLowerCase().contains(cleanQuery) ||
            m.description.toLowerCase().contains(cleanQuery),
      );
      return matchName || matchCat || matchMenu;
    }).toList();

    return AiSearchResult(
      warungs: matched,
      aiBadgeText: 'Hasil pencarian: "$query"',
      aiExplanation: matched.isNotEmpty
          ? 'Ditemukan ${matched.length} warung yang cocok dengan kata kunci.'
          : 'Tidak ada warung yang cocok persis. Coba kata kunci lain atau pilih saran cepat di atas.',
      fromIntent: false,
    );
  }

  /// Pencarian Cerdas melalui backend AI (`POST /api/public/ai/search`).
  /// Jika server AI tidak aktif/timeout, otomatis fallback ke [filterWarungs].
  static Future<AiSearchResult> filterWarungsWithAi({
    required String query,
    required List<WarungModel> allWarungs,
  }) async {
    final cleanQuery = query.replaceAll('✨', '').trim();
    if (cleanQuery.isEmpty) {
      return filterWarungs(query: query, allWarungs: allWarungs);
    }

    try {
      final apiResult = await AiApiService.instance.searchWarungs(
        query: cleanQuery,
      );
      final byId = <int, WarungModel>{
        for (final w in allWarungs)
          if (w.id != null) w.id!: w,
      };
      final matched = <WarungModel>[];
      for (final id in apiResult.warungIds) {
        final w = byId[id];
        if (w != null && !matched.contains(w)) {
          matched.add(w);
        }
      }

      return AiSearchResult(
        warungs: matched,
        aiBadgeText: apiResult.aiBadgeText,
        aiExplanation: apiResult.aiExplanation,
        fromIntent: true,
        fromExternalAi: true,
      );
    } catch (_) {
      // Fallback aman ke penyaringan lokal jika backend AI belum tersedia
      return filterWarungs(query: query, allWarungs: allWarungs);
    }
  }
}

/// ============================================================================
/// WIDGET MODAL ASISTEN AI KULINER: "BINGUNG MAU MAKAN APA?"
/// ============================================================================

void showAiCulinaryAssistantModal(
  BuildContext context, {
  VoidCallback? onOpenCart,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _AiCulinaryAssistantDialog(onOpenCart: onOpenCart),
  );
}

class _AiCulinaryAssistantDialog extends StatefulWidget {
  final VoidCallback? onOpenCart;
  const _AiCulinaryAssistantDialog({this.onOpenCart});

  @override
  State<_AiCulinaryAssistantDialog> createState() =>
      _AiCulinaryAssistantDialogState();
}

class _AiCulinaryAssistantDialogState
    extends State<_AiCulinaryAssistantDialog> {
  // Skema warna khas Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _accentOrange = Color(0xFFDE8A36);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE5E2D9);

  // Filter yang dipilih pengguna
  String _selectedBudget = '< Rp20.000';
  final List<String> _budgetOptions = [
    '< Rp15.000',
    '< Rp20.000',
    'Rp20.000 - Rp30.000',
    'Bebas',
  ];

  String _selectedTaste = 'Gurih & Kenyang';
  final List<String> _tasteOptions = [
    'Gurih & Kenyang',
    'Manis & Legit',
    'Segar & Dingin',
    'Pedas Rempah',
  ];

  // Catatan bebas opsional untuk prompt natural language ke Gemini Flash
  final TextEditingController _noteController = TextEditingController();

  // Status inferensi AI (Backend Gemini Flash + fallback lokal)
  bool _isLoading = false;
  bool _hasResult = false;
  bool _usedExternalAi = false;
  String _aiSourceLabel = 'Gemini Flash';
  String? _aiSummary;
  List<Map<String, dynamic>> _recommendations = [];

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  // Format mata uang Rupiah
  String _formatCurrency(int amount) {
    final formatted = amount.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp$formatted';
  }

  /// Menu dari toko asli yang cocok dengan [taste]:
  /// - Gurih & Kenyang → Makanan Berat (makanan utama, lauk)
  /// - Manis & Legit → Jajanan Manis (jajanan pasar)
  /// - Segar & Dingin → Kopi & Minuman
  /// - Pedas Rempah → menu bernama pedas/sambal/bakar/rawon/dst., atau
  ///   Makanan Berat bila tidak ada
  /// Diurutkan dari warung dengan rating tertinggi, maks. 4 menu.
  List<Map<String, dynamic>> _recommendFromStores(String taste) {
    final warungs = [...WarungRepository.instance.getAllWarungs()]
      ..sort((a, b) => b.rating.compareTo(a.rating));
    const pedas = [
      'pedas',
      'sambal',
      'balado',
      'rica',
      'geprek',
      'bakar',
      'rawon',
      'cabai',
      'setan',
    ];

    bool inCategory(WarungMenuItem m, String category) =>
        WarungRepository.appCategoryOf(m.description) == category;

    List<Map<String, dynamic>> pick(bool Function(WarungMenuItem) match) => [
      for (final w in warungs)
        for (final m in w.menus.where(match))
          {
            'name': m.name,
            'warung': w.name,
            'price': m.price,
            'image': m.imageUrl,
            // ID backend agar rekomendasi bisa dipesan ke warung
            'productId': m.productId,
            'warungId': w.id,
            'aiReason':
                '${m.description.isEmpty ? 'Menu' : m.description} dari ${w.name}'
                '${w.rating > 0 ? ' (rating ${w.ratingLabel})' : ''}, '
                'cocok untuk selera $taste.',
          },
    ].take(4).toList();

    switch (taste) {
      case 'Manis & Legit':
        return pick((m) => inCategory(m, 'Jajanan Manis'));
      case 'Segar & Dingin':
        return pick((m) => inCategory(m, 'Kopi & Minuman'));
      case 'Pedas Rempah':
        final spicy = pick(
          (m) => pedas.any((k) => m.name.toLowerCase().contains(k)),
        );
        return spicy.isNotEmpty
            ? spicy
            : pick((m) => inCategory(m, 'Makanan Berat'));
      default:
        return pick((m) => inCategory(m, 'Makanan Berat'));
    }
  }

  /// Cocokkan DTO rekomendasi dari backend AI dengan katalog asli [WarungRepository]
  /// agar foto, harga pasti, `productId`, dan `warungId` tetap valid saat dipesan.
  List<Map<String, dynamic>> _resolveRecommendations(
    List<AiMenuRecommendationDto> dtos,
  ) {
    final warungs = WarungRepository.instance.getAllWarungs();
    final resolved = <Map<String, dynamic>>[];

    for (final dto in dtos) {
      WarungModel? matchedWarung;
      WarungMenuItem? matchedMenu;

      if (dto.warungId != null) {
        for (final w in warungs) {
          if (w.id == dto.warungId) {
            matchedWarung = w;
            break;
          }
        }
      }

      if (dto.productId != null) {
        final searchScope =
            matchedWarung != null ? [matchedWarung] : warungs;
        for (final w in searchScope) {
          for (final m in w.menus) {
            if (m.productId == dto.productId) {
              matchedWarung = w;
              matchedMenu = m;
              break;
            }
          }
          if (matchedMenu != null) break;
        }
      }

      if (matchedMenu == null && dto.name != null) {
        final targetName = dto.name!.toLowerCase().trim();
        final searchScope =
            matchedWarung != null ? [matchedWarung] : warungs;
        for (final w in searchScope) {
          for (final m in w.menus) {
            if (m.name.toLowerCase().trim() == targetName) {
              matchedWarung = w;
              matchedMenu = m;
              break;
            }
          }
          if (matchedMenu != null) break;
        }
      }

      if (matchedWarung != null && matchedMenu != null) {
        resolved.add({
          'name': matchedMenu.name,
          'warung': matchedWarung.name,
          'price': matchedMenu.price,
          'image': matchedMenu.imageUrl,
          'productId': matchedMenu.productId,
          'warungId': matchedWarung.id,
          'aiReason': dto.aiReason,
        });
      }
    }

    return resolved;
  }

  List<Map<String, dynamic>> _filterLocalByBudget(
    List<Map<String, dynamic>> items,
  ) {
    return items.where((item) {
      final price = item['price'] as int;
      switch (_selectedBudget) {
        case '< Rp15.000':
          return price < 15000;
        case '< Rp20.000':
          return price < 20000;
        case 'Rp20.000 - Rp30.000':
          return price >= 20000 && price <= 30000;
        default:
          return true;
      }
    }).toList();
  }

  // Meminta rekomendasi ke AI backend (`POST /api/public/ai/recommend`),
  // dengan fallback otomatis ke penyaringan lokal jika server AI belum aktif.
  Future<void> _getAiRecommendations() async {
    setState(() {
      _isLoading = true;
      _hasResult = false;
      _aiSummary = null;
    });

    try {
      final response = await AiApiService.instance.recommendMenus(
        budget: _selectedBudget,
        taste: _selectedTaste,
        note: _noteController.text,
      );
      final resolved = _resolveRecommendations(response.recommendations);
      if (!mounted) return;

      if (resolved.isNotEmpty) {
        setState(() {
          _isLoading = false;
          _hasResult = true;
          _usedExternalAi = true;
          _aiSourceLabel = response.source;
          _aiSummary = response.summary;
          _recommendations = resolved;
        });
        return;
      }
    } catch (_) {
      // Fallback ke rekomendasi lokal di bawah
    }

    if (!mounted) return;
    final localResults = _filterLocalByBudget(
      _recommendFromStores(_selectedTaste),
    );
    setState(() {
      _isLoading = false;
      _hasResult = true;
      _usedExternalAi = false;
      _aiSourceLabel = 'Mode Lokal';
      _aiSummary = null;
      _recommendations = localResults;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 14,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle Bar Atas
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header Asisten AI
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF16392A), Color(0xFF2E6F53)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFF86EFAC),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Asisten Kuliner AI',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorDark,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _hasResult && !_usedExternalAi
                                  ? const Color(0xFFFEF3C7)
                                  : const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _hasResult ? _aiSourceLabel : 'Gemini Flash',
                              style: GoogleFonts.plusJakartaSans(
                                color: _hasResult && !_usedExternalAi
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFF15803D),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pilih anggaran, selera, atau tulis keinginanmu untuk rekomendasi AI.',
                        style: GoogleFonts.plusJakartaSans(
                          color: _textColorMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: _textColorMuted),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),

            const SizedBox(height: 18),
            const Divider(color: _borderColor, height: 1),
            const SizedBox(height: 16),

            // Bagian 1: Pilihan Budget
            Text(
              '1. Berapa anggaran (budget) makanmu?',
              style: GoogleFonts.plusJakartaSans(
                color: _textColorDark,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _budgetOptions.map((budget) {
                final isSelected = _selectedBudget == budget;
                return ChoiceChip(
                  label: Text(budget),
                  selected: isSelected,
                  selectedColor: _primaryGreen,
                  backgroundColor: const Color(0xFFF9FAFB),
                  labelStyle: GoogleFonts.plusJakartaSans(
                    color: isSelected ? Colors.white : _textColorDark,
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                  side: BorderSide(
                    color: isSelected ? _primaryGreen : _borderColor,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedBudget = budget;
                      });
                    }
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 16),

            // Bagian 2: Preferensi Rasa
            Text(
              '2. Ingin rasa kuliner yang seperti apa?',
              style: GoogleFonts.plusJakartaSans(
                color: _textColorDark,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _tasteOptions.map((taste) {
                final isSelected = _selectedTaste == taste;
                return ChoiceChip(
                  label: Text(taste),
                  selected: isSelected,
                  selectedColor: _primaryGreen,
                  backgroundColor: const Color(0xFFF9FAFB),
                  labelStyle: GoogleFonts.plusJakartaSans(
                    color: isSelected ? Colors.white : _textColorDark,
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                  side: BorderSide(
                    color: isSelected ? _primaryGreen : _borderColor,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedTaste = taste;
                      });
                    }
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 16),

            // Bagian 3: Catatan Tambahan Opsional (Natural Language)
            Text(
              '3. Ada keinginan khusus? (opsional)',
              style: GoogleFonts.plusJakartaSans(
                color: _textColorDark,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _noteController,
              textInputAction: TextInputAction.done,
              style: GoogleFonts.plusJakartaSans(
                color: _textColorDark,
                fontSize: 12.5,
              ),
              decoration: InputDecoration(
                hintText: 'Misal: lagi pengen yang hangat berkuah, tidak terlalu pedas...',
                hintStyle: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF9CA3AF),
                  fontSize: 11.5,
                ),
                filled: true,
                fillColor: const Color(0xFFF9FAFB),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _primaryGreen, width: 1.4),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Tombol Picu Rekomendasi AI
            PressableScale(
              pressedScale: 0.98,
              enabled: !_isLoading,
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _getAiRecommendations,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(
                          Icons.auto_awesome,
                          color: Colors.white,
                          size: 18,
                        ),
                  label: Text(
                    _isLoading
                        ? 'AI sedang menganalisis...'
                        : 'Carikan Rekomendasi AI',
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryGreen,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ),

            // Tampilan Hasil Rekomendasi AI
            if (_hasResult) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  const Icon(
                    Icons.stars_rounded,
                    color: _accentOrange,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _usedExternalAi
                          ? 'Rekomendasi AI untukmu:'
                          : 'Pilihan menu yang sesuai (mode lokal):',
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (_aiSummary != null && _aiSummary!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _aiSummary!,
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorMuted,
                    fontSize: 11.5,
                  ),
                ),
              ] else if (!_usedExternalAi) ...[
                const SizedBox(height: 4),
                Text(
                  'Endpoint AI backend belum aktif — menampilkan saringan lokal dari menu warung.',
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorMuted,
                    fontSize: 11,
                  ),
                ),
              ],
              const SizedBox(height: 12),

              if (_recommendations.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Tidak ada menu yang sesuai dengan anggaran ini. Coba pilih anggaran lain.',
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorMuted,
                      fontSize: 12,
                    ),
                  ),
                ),

              ..._recommendations.map((item) {
                // Konteks foto menu, diisi oleh Builder di sekeliling foto:
                // titik awal animasi terbang ke keranjang
                BuildContext? photoContext;
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9F8F3),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Builder(
                        builder: (photoCtx) {
                          photoContext = photoCtx;
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 65,
                              height: 65,
                              child: Image.network(
                                item['image']!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    Container(
                                      color: Colors.grey.shade200,
                                      child: const Icon(
                                        Icons.fastfood,
                                        color: Colors.grey,
                                      ),
                                    ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['name']!,
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorDark,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              item['warung']!,
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorMuted,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item['aiReason']!,
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFF374151),
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatCurrency(item['price'] as int),
                                  style: GoogleFonts.plusJakartaSans(
                                    color: _primaryGreen,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                PressableScale(
                                  pressedScale: 0.96,
                                  child: ElevatedButton(
                                    onPressed: () {
                                      // Tambahkan menu rekomendasi AI ke keranjang
                                      final added = CartManager.instance
                                          .addItem(
                                            name: item['name'] as String,
                                            price: item['price'] as int,
                                            imageUrl: item['image'] as String,
                                            warungName:
                                                item['warung'] as String,
                                            quantity: 1,
                                            productId:
                                                item['productId'] as int?,
                                            warungId: item['warungId'] as int?,
                                          );
                                      if (!added) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Data menu tidak valid dan belum dapat ditambahkan.',
                                                ),
                                              ),
                                            );
                                        return;
                                      }

                                      // Foto menu terbang ke ikon keranjang.
                                      // Posisi awalnya dicatat sebelum lembar
                                      // ini ditutup.
                                      final photo = photoContext;
                                      final from = photo == null
                                          ? null
                                          : CartFly.rectOf(photo);
                                      if (from != null) {
                                        CartFly.runFrom(
                                          context,
                                          from,
                                          imageUrl: item['image'] as String,
                                        );
                                      }

                                      Navigator.pop(context);

                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '${item['name']} berhasil ditambahkan ke keranjang!',
                                          ),
                                          backgroundColor: _primaryGreen,
                                          action: SnackBarAction(
                                            label: 'Lihat Keranjang',
                                            textColor: const Color(0xFF86EFAC),
                                            onPressed: () {
                                              if (widget.onOpenCart != null) {
                                                widget.onOpenCart!();
                                              }
                                            },
                                          ),
                                          // Bertombol aksi: tanpa ini tidak
                                          // hilang sendiri dan terus menutupi
                                          // navigasi bawah
                                          persist: false,
                                        ),
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _accentOrange,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: Text(
                                      '+ Langsung Pesan',
                                      style: GoogleFonts.plusJakartaSans(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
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
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
