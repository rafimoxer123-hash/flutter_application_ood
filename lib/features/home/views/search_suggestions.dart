import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/features/warung/models/warung_model.dart';

/// Jenis saran pencarian (urutan = prioritas pada peringkat yang sama)
enum SuggestionKind { warung, menu, aiPick }

/// Satu saran pencarian: warung, atau menu milik sebuah warung.
class SearchSuggestion {
  final SuggestionKind kind;
  final String title;
  final String subtitle;
  final WarungModel warung;

  /// Posisi teks yang cocok di [title] (untuk ditebalkan); -1 bila cocok di tempat lain
  final int matchStart;
  final int matchLength;

  /// Peringkat: 0 = judul diawali kata kunci, 1 = salah satu kata diawali,
  /// 2 = mengandung kata kunci, 3 = cocok lewat kategori/lokasi,
  /// 4 = rekomendasi AI berdasarkan intensi (murah, sarapan, pedas, ...)
  final int rank;

  const SearchSuggestion({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.warung,
    required this.matchStart,
    required this.matchLength,
    required this.rank,
  });
}

/// ============================================================================
/// Saran pencarian langsung: dihitung ulang setiap kali satu huruf diketik.
/// Mencocokkan nama warung, nama menu, kategori, dan lokasi (tanpa beda huruf
/// besar/kecil), lalu mengurutkan yang paling relevan di atas.
/// ============================================================================
abstract final class SearchSuggestionEngine {
  /// Chip saran AI diawali "✨" — itu pencarian berbasis intensi, bukan kata kunci.
  static bool isAiChip(String query) => query.trimLeft().startsWith('✨');

  static String _rupiah(int n) =>
      'Rp${n.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';

  /// Alamat bawaan untuk toko tanpa lokasi (sama untuk semua toko, lihat
  /// WarungRepository) — tidak dipakai untuk mencocokkan lokasi.
  static const String defaultAddress = 'Pasar Oro-Oro Dowo';

  /// Kategori/lokasi baru dicocokkan mulai 2 huruf, kategori menu mulai 3
  /// huruf, dan hanya di awal kata — agar satu huruf tidak memunculkan semua
  /// warung dengan kategori umum seperti "Makanan Berat".
  static const int minCategoryQuery = 2;
  static const int minMenuCategoryQuery = 3;

  /// Huruf, tanda aksen terpisah (combining mark), atau angka
  static final RegExp _wordChar = RegExp(r'^[\p{L}\p{M}\p{N}]$', unicode: true);

  /// true bila [i] adalah awal kata di [text]: karakter sebelumnya bukan
  /// huruf/aksen/angka. Diperiksa per karakter Unicode (rune), jadi é —
  /// baik satu karakter maupun "e" + aksen terpisah — dan huruf di luar BMP
  /// tidak dianggap batas kata.
  static bool _isWordStart(String text, int i) {
    if (i == 0) return true;
    var start = i - 1;
    final unit = text.codeUnitAt(start);
    // Pasangan surrogate: ambil karakter utuhnya
    if (unit >= 0xDC00 && unit <= 0xDFFF && start > 0) {
      final high = text.codeUnitAt(start - 1);
      if (high >= 0xD800 && high <= 0xDBFF) start--;
    }
    return !_wordChar.hasMatch(text.substring(start, i));
  }

  /// Peringkat kecocokan [text] dengan [q] (huruf kecil), atau null bila tidak cocok.
  static ({int rank, int start})? _match(String text, String q) {
    final lower = text.toLowerCase();
    final index = lower.indexOf(q);
    if (index < 0) return null;
    if (index == 0) return (rank: 0, start: 0);
    // Diawali di awal salah satu kata (setelah spasi/tanda baca)
    for (var i = index; i >= 0; i = lower.indexOf(q, i + 1)) {
      if (_isWordStart(lower, i)) return (rank: 1, start: i);
    }
    return (rank: 2, start: index);
  }

  /// Cocok di awal teks atau di awal salah satu katanya
  static bool _matchesWordStart(String text, String q) {
    final m = _match(text, q);
    return m != null && m.rank <= 1;
  }

  /// [aiMatches]: warung hasil pencarian berbasis intensi (mis. "murah",
  /// "sarapan", "pedas") dari AiSearchHelper; ditambahkan di urutan terbawah
  /// dengan keterangan [aiLabel] bila belum muncul sebagai saran warung.
  static List<SearchSuggestion> build(
    String query,
    List<WarungModel> warungs, {
    int limit = 8,
    List<WarungModel> aiMatches = const [],
    String aiLabel = '',
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty || isAiChip(query)) return const [];

    final results = <SearchSuggestion>[];
    for (final w in warungs) {
      // Warung: nama, lalu kategori/lokasi
      final byName = _match(w.name, q);
      if (byName != null) {
        results.add(
          SearchSuggestion(
            kind: SuggestionKind.warung,
            title: w.name,
            subtitle: '${w.category} · ${w.address}',
            warung: w,
            matchStart: byName.start,
            matchLength: q.length,
            rank: byName.rank,
          ),
        );
      } else if (q.length >= minCategoryQuery) {
        final categories = {w.category, ...w.categories};
        final category = categories
            .where((c) => _matchesWordStart(c, q))
            .firstOrNull;
        final byPlace =
            w.address != defaultAddress && _matchesWordStart(w.address, q);
        if (category != null || byPlace) {
          results.add(
            SearchSuggestion(
              kind: SuggestionKind.warung,
              title: w.name,
              subtitle: category != null
                  ? 'Kategori $category'
                  : 'Lokasi ${w.address}',
              warung: w,
              matchStart: -1,
              matchLength: 0,
              rank: 3,
            ),
          );
        }
      }

      // Menu milik warung ini: nama menu, lalu kategori menunya
      for (final m in w.menus) {
        final byMenu = _match(m.name, q);
        if (byMenu != null) {
          results.add(
            SearchSuggestion(
              kind: SuggestionKind.menu,
              title: m.name,
              subtitle: '${w.name} · ${_rupiah(m.price)}',
              warung: w,
              matchStart: byMenu.start,
              matchLength: q.length,
              rank: byMenu.rank,
            ),
          );
        } else if (q.length >= minMenuCategoryQuery &&
            m.description.isNotEmpty &&
            _matchesWordStart(m.description, q)) {
          results.add(
            SearchSuggestion(
              kind: SuggestionKind.menu,
              title: m.name,
              subtitle: '${m.description} · ${w.name} · ${_rupiah(m.price)}',
              warung: w,
              matchStart: -1,
              matchLength: 0,
              rank: 3,
            ),
          );
        }
      }
    }

    // Rekomendasi AI (intensi) hanya bila tidak ada yang cocok lewat nama
    // warung/menu — intensi seperti "sate"/"pedas" mencakup hampir semua toko
    // "Makanan Berat", jadi tidak dipakai untuk menambah saran yang sudah ada.
    // Warung yang sudah tersaran (lewat warung atau menunya) tidak diulang.
    final hasDirectMatch = results.any((s) => s.rank <= 2);
    final suggested = {for (final s in results) s.warung};
    for (final w in hasDirectMatch ? const <WarungModel>[] : aiMatches) {
      if (suggested.contains(w)) continue;
      suggested.add(w);
      results.add(
        SearchSuggestion(
          kind: SuggestionKind.aiPick,
          title: w.name,
          subtitle: aiLabel.isEmpty ? 'Rekomendasi AI' : '✨ $aiLabel',
          warung: w,
          matchStart: -1,
          matchLength: 0,
          rank: 4,
        ),
      );
    }

    // Urutan pasti: peringkat, jenis (warung dulu), judul terpendek, lalu
    // urutan asli — List.sort tidak stabil untuk daftar panjang.
    final order = {for (var i = 0; i < results.length; i++) results[i]: i};
    results.sort((a, b) {
      final byRank = a.rank.compareTo(b.rank);
      if (byRank != 0) return byRank;
      final byKind = a.kind.index.compareTo(b.kind.index);
      if (byKind != 0) return byKind;
      final byLength = a.title.length.compareTo(b.title.length);
      if (byLength != 0) return byLength;
      return order[a]!.compareTo(order[b]!);
    });

    // Buang saran kembar (mis. dua produk bernama sama di satu warung),
    // simpan yang peringkatnya terbaik
    final seen = <String>{};
    final unique = <SearchSuggestion>[];
    for (final s in results) {
      final key =
          '${s.kind.index}|${identityHashCode(s.warung)}|${s.title.toLowerCase()}';
      if (seen.add(key)) unique.add(s);
    }
    return unique.take(limit).toList();
  }
}

/// Daftar saran yang tampil tepat di bawah kolom pencarian.
///
/// Saat daftar warung belum termuat ([isLoading]) atau gagal dimuat
/// ([loadError]), yang tampil adalah status itu — bukan "tidak ada yang cocok".
class SearchSuggestionList extends StatelessWidget {
  final String query;
  final List<SearchSuggestion> suggestions;
  final ValueChanged<SearchSuggestion> onSelected;
  final bool isLoading;
  final String? loadError;
  final VoidCallback? onRetry;

  const SearchSuggestionList({
    super.key,
    required this.query,
    required this.suggestions,
    required this.onSelected,
    this.isLoading = false,
    this.loadError,
    this.onRetry,
  });

  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE5E2D9);

  Widget _title(SearchSuggestion s) {
    final base = GoogleFonts.plusJakartaSans(
      color: _textColorDark,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    );
    if (s.matchStart < 0 || s.matchStart + s.matchLength > s.title.length) {
      return Text(
        s.title,
        style: base,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    final end = s.matchStart + s.matchLength;
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: s.title.substring(0, s.matchStart)),
          TextSpan(
            text: s.title.substring(s.matchStart, end),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: _primaryGreen,
            ),
          ),
          TextSpan(text: s.title.substring(end)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  static IconData _iconFor(SuggestionKind kind) => switch (kind) {
    SuggestionKind.warung => Icons.storefront_outlined,
    SuggestionKind.menu => Icons.restaurant_menu_rounded,
    SuggestionKind.aiPick => Icons.auto_awesome,
  };

  Widget _message(String text, {Widget? leading, Widget? action}) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
    child: Row(
      children: [
        if (leading != null) ...[leading, const SizedBox(width: 10)],
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 12.5,
            ),
          ),
        ),
        ?action,
      ],
    ),
  );

  Widget _body() {
    if (suggestions.isEmpty && isLoading) {
      return _message(
        'Memuat daftar warung…',
        leading: const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (suggestions.isEmpty && loadError != null) {
      return _message(
        loadError!,
        action: onRetry == null
            ? null
            : TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
      );
    }
    if (suggestions.isEmpty) {
      return _message(
        'Tidak ada warung atau menu yang cocok dengan "${query.trim()}".',
      );
    }
    return Column(
      children: [
        for (var i = 0; i < suggestions.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 48, color: _borderColor),
          InkWell(
            onTap: () => onSelected(suggestions[i]),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      _iconFor(suggestions[i].kind),
                      size: 16,
                      color: _primaryGreen,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _title(suggestions[i]),
                        const SizedBox(height: 1),
                        Text(
                          suggestions[i].subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            color: _textColorMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.north_west_rounded,
                    size: 14,
                    color: _textColorMuted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    // Lebar penuh; Material agar efek ketuk/hover InkWell terlihat di atas
    // latar putih (bukan tergambar di bawahnya)
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      // Garis tepi ada di bentuk Material, agar tidak tertutup latar putihnya
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: _borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: _body(),
      ),
    );
  }
}
