import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_ood/features/home/views/search_suggestions.dart';
import 'package:flutter_application_ood/features/warung/models/warung_model.dart';

// ---------------------------------------------------------------------------
// Fixture helpers
// ---------------------------------------------------------------------------

WarungMenuItem _menu(String name, {int price = 10000}) =>
    WarungMenuItem(name: name, description: 'Enak', price: price, imageUrl: '');

/// Default category ("Umum") and address ("Kios 7") are chosen so they do not
/// accidentally match the queries used in these tests.
WarungModel _warung(
  String name, {
  String category = 'Umum',
  List<String> categories = const [],
  String address = 'Kios 7',
  List<WarungMenuItem> menus = const [],
}) => WarungModel(
  name: name,
  rating: 4.5,
  address: address,
  reviewsCount: 12,
  distance: '150 m',
  openingHours: '08.00 - 16.00',
  priceRange: 'Rp10.000 - Rp25.000',
  category: category,
  heroImageUrl: '',
  menus: menus,
  categories: categories,
);

final baksoPakKumis = _warung(
  'Bakso Pak Kumis',
  category: 'Bakso',
  menus: [
    _menu('Bakso Urat', price: 15000),
    _menu('Es Teh Manis', price: 4000),
  ],
);
final warungBuSri = _warung(
  'Warung Bu Sri',
  category: 'Nasi',
  categories: ['Nasi', 'Minuman'],
  address: 'Jl. Oro-Oro Dowo',
  menus: [
    _menu('Nasi Rawon', price: 20000),
    _menu('Rujak Cingur', price: 18000),
  ],
);
final kebabTurki = _warung(
  'Kebab Turki',
  category: 'Jajanan',
  menus: [_menu('Kebab Sapi', price: 25000)],
);
final depotSateMadura = _warung(
  'Depot Sate Madura',
  category: 'Sate',
  address: 'Blok B No. 4',
  menus: [_menu('Sate Ayam', price: 20000)],
);
final kedaiSegar = _warung(
  'Kedai Segar',
  category: 'Minuman',
  categories: ['Minuman', 'Buah'],
  menus: [_menu('Jus Alpukat', price: 12000)],
);

final market = [
  baksoPakKumis,
  warungBuSri,
  kebabTurki,
  depotSateMadura,
  kedaiSegar,
];

List<SearchSuggestion> build(
  String query,
  List<WarungModel> warungs, {
  int? limit,
}) => limit == null
    ? SearchSuggestionEngine.build(query, warungs)
    : SearchSuggestionEngine.build(query, warungs, limit: limit);

List<String> titles(List<SearchSuggestion> r) => [for (final s in r) s.title];
List<int> ranks(List<SearchSuggestion> r) => [for (final s in r) s.rank];
List<int> starts(List<SearchSuggestion> r) => [for (final s in r) s.matchStart];

/// The highlighted range must be exactly the (trimmed) query inside the title,
/// compared case-insensitively.
void expectHighlightsQuery(SearchSuggestion s, String query) {
  final q = query.trim().toLowerCase();
  final where = '"${s.title}" for query "$query"';
  expect(s.matchStart, greaterThanOrEqualTo(0), reason: 'matchStart of $where');
  expect(s.matchLength, q.length, reason: 'matchLength of $where');
  expect(
    s.matchStart + s.matchLength,
    lessThanOrEqualTo(s.title.length),
    reason: 'highlight range out of bounds for $where',
  );
  expect(
    s.title.substring(s.matchStart, s.matchStart + s.matchLength).toLowerCase(),
    q,
    reason: 'highlighted text of $where',
  );
}

void expectCategoryOrPlaceOnly(SearchSuggestion s) {
  expect(s.kind, isNot(SuggestionKind.aiPick), reason: s.title);
  expect(s.rank, 3, reason: s.title);
  expect(s.matchStart, -1, reason: s.title);
  expect(s.matchLength, 0, reason: s.title);
}

bool _isAsciiAlnum(String ch) => RegExp(r'[a-z0-9]').hasMatch(ch);

void main() {
  group('empty and AI chip queries', () {
    test('empty or whitespace-only query returns no suggestions', () {
      expect(build('', market), isEmpty);
      expect(build('   ', market), isEmpty);
      expect(build('\t\n ', market), isEmpty);
    });

    test('no warungs means no suggestions', () {
      expect(build('bakso', const []), isEmpty);
    });

    test('isAiChip detects chips starting with the sparkle emoji', () {
      expect(SearchSuggestionEngine.isAiChip('✨ Makanan pedas'), isTrue);
      expect(SearchSuggestionEngine.isAiChip('   ✨ Minuman segar'), isTrue);
      expect(SearchSuggestionEngine.isAiChip('✨'), isTrue);
      expect(SearchSuggestionEngine.isAiChip('bakso'), isFalse);
      expect(SearchSuggestionEngine.isAiChip('bakso ✨'), isFalse);
      expect(SearchSuggestionEngine.isAiChip(''), isFalse);
    });

    test('AI chip queries return [] even if the text would match', () {
      expect(build('bakso', market), isNotEmpty);
      expect(build('✨ Bakso', market), isEmpty);
      expect(build('  ✨ minuman', market), isEmpty);
      expect(build('✨', market), isEmpty);
    });

    test('a sparkle that is not at the start is an ordinary keyword', () {
      final w = _warung('Kopi Susu ✨ Spesial');
      final r = build('susu ✨', [w]);
      expect(titles(r), ['Kopi Susu ✨ Spesial']);
      expectHighlightsQuery(r.single, 'susu ✨');
    });
  });

  group('typing letter by letter', () {
    test('a single letter lists name and menu matches, best first', () {
      final r = build('b', market);
      expect(titles(r), [
        'Bakso Pak Kumis', // warung, title starts with "b"
        'Bakso Urat', // menu, title starts with "b"
        'Warung Bu Sri', // word "Bu" starts with "b"
        'Kebab Turki', // contains "b" (warung)
        'Kebab Sapi', // contains "b" (menu)
        // Category "Buah" / address "Blok B" are NOT matched by one letter
      ]);
      expect(ranks(r), [0, 0, 1, 2, 2]);
      expect(starts(r), [0, 0, 7, 2, 2]);
      expect(r.map((s) => s.kind).toList(), [
        SuggestionKind.warung,
        SuggestionKind.menu,
        SuggestionKind.warung,
        SuggestionKind.warung,
        SuggestionKind.menu,
      ]);
      for (final s in r) {
        expectHighlightsQuery(s, 'b');
      }
    });

    test('category/address need 2+ letters at a word start', () {
      final r = build('bu', market);
      // "Warung Bu Sri" by name (word start); "Kedai Segar" by category "Buah"
      expect(titles(r), ['Warung Bu Sri', 'Kedai Segar']);
      expect(ranks(r), [1, 3]);
      expect(r[1].subtitle, 'Kategori Buah');
      expect(titles(build('bl', market)), ['Depot Sate Madura']);
      expect(build('bl', market).single.subtitle, 'Lokasi Blok B No. 4');
      // Mid-word inside a category/address does not count
      expect(build('ua', market), isEmpty); // "Buah"
      expect(build('lok', market), isEmpty); // "Blok"
    });

    test('each additional letter narrows the list immediately', () {
      const typed = 'bakso';
      final counts = <int>[];
      for (var i = 1; i <= typed.length; i++) {
        final prefix = typed.substring(0, i);
        final r = build(prefix, market);
        expect(r, isNotEmpty, reason: 'after typing "$prefix"');
        expect(r.first.title, 'Bakso Pak Kumis', reason: 'after "$prefix"');
        expect(r.first.matchLength, i, reason: 'after "$prefix"');
        for (final s in r.where((s) => s.rank < 3)) {
          expectHighlightsQuery(s, prefix);
        }
        counts.add(r.length);
      }
      expect(counts, [5, 4, 2, 2, 2]);
      expect(titles(build('ba', market)), [
        'Bakso Pak Kumis',
        'Bakso Urat',
        'Kebab Turki',
        'Kebab Sapi',
      ]);
      expect(titles(build('bakso', market)), ['Bakso Pak Kumis', 'Bakso Urat']);
    });

    test('continuing into a second word keeps matching', () {
      final r = build('bakso u', market);
      expect(titles(r), ['Bakso Urat']);
      expect(r.single.kind, SuggestionKind.menu);
      expectHighlightsQuery(r.single, 'bakso u');
    });
  });

  group('ranking', () {
    test('prefix < word-start < contains, regardless of input order', () {
      final contains = _warung('Kedai Ngesate');
      final wordStart = _warung('Depot Sate Kambing');
      final prefix = _warung('Sate Madura Cak Dul');
      final r = build('sate', [contains, wordStart, prefix]);
      expect(titles(r), [
        'Sate Madura Cak Dul',
        'Depot Sate Kambing',
        'Kedai Ngesate',
      ]);
      expect(ranks(r), [0, 1, 2]);
      expect(starts(r), [0, 6, 9]);
      for (final s in r) {
        expectHighlightsQuery(s, 'sate');
      }
    });

    test('rank beats kind, kind (warung first) beats title length', () {
      final gubeng = _warung(
        'Depot Gubeng',
        menus: [_menu('Nasi Soto'), _menu('Soto')],
      );
      final kudus = _warung('Kedai Soto Kudus');
      final lamongan = _warung('Soto Ayam Lamongan Cak Har');
      final r = build('soto', [gubeng, kudus, lamongan]);
      expect(titles(r), [
        'Soto Ayam Lamongan Cak Har', // rank 0 warung (long title)
        'Soto', // rank 0 menu
        'Kedai Soto Kudus', // rank 1 warung
        'Nasi Soto', // rank 1 menu
      ]);
      expect(ranks(r), [0, 0, 1, 1]);
    });

    test('same rank and kind: shorter title first', () {
      final w = _warung(
        'Kedai Dingin',
        menus: [
          _menu('Es Teh Manis Jumbo'),
          _menu('Es Campur Spesial'),
          _menu('Es Jeruk'),
        ],
      );
      final r = build('es', [w]);
      expect(titles(r), [
        'Es Jeruk',
        'Es Campur Spesial',
        'Es Teh Manis Jumbo',
      ]);
      expect(ranks(r), [0, 0, 0]);
    });

    test('word-start highlights the word, not an earlier mid-word hit', () {
      final r = build('so', [_warung('Bakso Sosis Mantap')]);
      expect(r.single.rank, 1);
      expect(r.single.matchStart, 6); // "Sosis", not the "so" inside "Bakso"
      expectHighlightsQuery(r.single, 'so');
    });

    test('word starts after punctuation and digits count as word-start', () {
      final cases = <String, (String, int)>{
        'pedas': ('Ayam Geprek (Pedas)', 13),
        'manis': ('Es Teh-Manis', 7),
        '99': ('Warung 99 Rasa', 7),
        'dowo': ('Pecel Oro-Oro/Dowo', 14),
      };
      cases.forEach((query, expected) {
        final r = build(query, [_warung(expected.$1)]);
        expect(r, hasLength(1), reason: query);
        expect(r.single.rank, 1, reason: query);
        expect(r.single.matchStart, expected.$2, reason: query);
        expectHighlightsQuery(r.single, query);
      });
    });

    test('a match inside a word is rank 2 (contains)', () {
      final r = build('makan', [_warung('Rumahmakan Padang')]);
      expect(r.single.rank, 2);
      expect(r.single.matchStart, 5);
      expectHighlightsQuery(r.single, 'makan');
    });
  });

  group('case and whitespace', () {
    test('matching is case-insensitive in both query and title', () {
      final warungs = [_warung('BAKSO GRANAT'), _warung('bakso kecil')];
      final expected = titles(build('bakso', warungs));
      expect(expected, ['bakso kecil', 'BAKSO GRANAT']);
      for (final q in ['Bakso', 'BAKSO', 'bAkSo']) {
        final r = build(q, warungs);
        expect(titles(r), expected, reason: q);
        expect(ranks(r), [0, 0], reason: q);
        for (final s in r) {
          expectHighlightsQuery(s, q);
        }
      }
      final upper = build('granat', warungs);
      expect(upper.single.rank, 1);
      expect(upper.single.matchStart, 6);
      expect(
        upper.single.title.substring(
          upper.single.matchStart,
          upper.single.matchStart + upper.single.matchLength,
        ),
        'GRANAT',
      );
    });

    test('leading/trailing spaces are trimmed (and not highlighted)', () {
      final reference = build('bakso', market);
      for (final q in ['  bakso  ', '\tbakso\n', 'bakso ', ' BAKSO']) {
        final r = build(q, market);
        expect(titles(r), titles(reference), reason: '"$q"');
        expect(ranks(r), ranks(reference), reason: '"$q"');
        for (final s in r) {
          expect(s.matchLength, 5, reason: '"$q"');
          expectHighlightsQuery(s, q);
        }
      }
    });

    test('spaces inside the query are kept', () {
      final r = build(' nasi goreng ', [
        _warung('Nasi Goreng Spesial'),
        _warung('Nasi Uduk Goreng'),
      ]);
      expect(titles(r), ['Nasi Goreng Spesial']);
      expect(r.single.matchLength, 'nasi goreng'.length);
      expectHighlightsQuery(r.single, 'nasi goreng');
    });
  });

  group('regex special characters', () {
    const specials = r'\^$.|?*+()[]{}';

    test('each special char is matched literally and never throws', () {
      for (final ch in specials.split('')) {
        final wordStart = _warung('Menu ${ch}Spesial');
        final inside = _warung('Menu Spesial$ch');
        final unrelated = _warung('Kedai Biasa');
        late List<SearchSuggestion> r;
        expect(
          () => r = build(ch, [inside, unrelated, wordStart]),
          returnsNormally,
          reason: 'query "$ch"',
        );
        expect(titles(r), [
          'Menu ${ch}Spesial',
          'Menu Spesial$ch',
        ], reason: 'query "$ch"');
        expect(ranks(r), [1, 2], reason: 'query "$ch"');
        expect(starts(r), [5, 12], reason: 'query "$ch"');
        for (final s in r) {
          expectHighlightsQuery(s, ch);
        }
      }
    });

    test('queries mixing letters and special chars match literally', () {
      final cpp = build('c++', [_warung('Kopi C++ Mantap')]);
      expect(cpp.single.rank, 1);
      expect(cpp.single.matchStart, 5);
      expectHighlightsQuery(cpp.single, 'c++');

      final paket = _warung('Depot Hemat', menus: [_menu('Paket (A+B) Hemat')]);
      final ab = build('(a+b)', [paket]);
      expect(ab.single.kind, SuggestionKind.menu);
      expect(ab.single.rank, 1);
      expect(ab.single.matchStart, 6);
      expectHighlightsQuery(ab.single, '(a+b)');

      final price = build(r'$5', [_warung(r'Promo $5 Hemat')]);
      expect(price.single.rank, 1);
      expectHighlightsQuery(price.single, r'$5');
    });

    test('regex metacharacters are not treated as wildcards', () {
      final w = _warung('Kedai Abc Bbb');
      expect(build('a.c', [w]), isEmpty);
      expect(build('b*', [w]), isEmpty);
      expect(build('a|z', [w]), isEmpty);
      expect(build('[ab]', [w]), isEmpty);
      expect(build(r'\w', [w]), isEmpty);
    });
  });

  group('menu suggestions', () {
    test('menu suggestion points to the warung that sells it', () {
      final r = build('rawon', market);
      expect(r, hasLength(1));
      final s = r.single;
      expect(s.kind, SuggestionKind.menu);
      expect(s.title, 'Nasi Rawon');
      expect(identical(s.warung, warungBuSri), isTrue);
      expect(s.subtitle, 'Warung Bu Sri · Rp20.000');
      expect(s.rank, 1);
      expect(s.matchStart, 5);
      expectHighlightsQuery(s, 'rawon');
    });

    test('same menu in two warungs gives one suggestion per warung', () {
      final rina = _warung(
        'Depot Rina',
        menus: [_menu('Es Teh Manis', price: 4000)],
      );
      final joko = _warung(
        'Kedai Joko',
        menus: [_menu('Es Teh Manis', price: 5000)],
      );
      final r = build('teh', [rina, joko]);
      expect(r, hasLength(2));
      expect(r.every((s) => s.kind == SuggestionKind.menu), isTrue);
      expect(r.map((s) => s.warung).toSet(), {rina, joko});
      for (final s in r) {
        expect(s.warung.menus.map((m) => m.name), contains(s.title));
        expect(
          s.subtitle,
          identical(s.warung, rina)
              ? 'Depot Rina · Rp4.000'
              : 'Kedai Joko · Rp5.000',
        );
        expectHighlightsQuery(s, 'teh');
      }
    });

    test('menu matching the warung name appears after the warung', () {
      final r = build('bakso', [baksoPakKumis]);
      expect(titles(r), ['Bakso Pak Kumis', 'Bakso Urat']);
      expect(identical(r[0].warung, baksoPakKumis), isTrue);
      expect(identical(r[1].warung, baksoPakKumis), isTrue);
      expect(r[1].subtitle, 'Bakso Pak Kumis · Rp15.000');
    });

    test('price in the subtitle uses Indonesian thousand separators', () {
      final w = _warung(
        'Warung Hajatan',
        menus: [
          _menu('Tumpeng Besar', price: 1500000),
          _menu('Kerupuk', price: 500),
          _menu('Lontong', price: 1000),
        ],
      );
      expect(
        build('tumpeng', [w]).single.subtitle,
        'Warung Hajatan · Rp1.500.000',
      );
      expect(build('kerupuk', [w]).single.subtitle, 'Warung Hajatan · Rp500');
      expect(build('lontong', [w]).single.subtitle, 'Warung Hajatan · Rp1.000');
    });
  });

  group('category / address only matches', () {
    test('primary or extra category match is rank 3 without highlight', () {
      for (final q in ['minuman', 'MINUMAN', 'minu']) {
        final r = build(q, market);
        expect(titles(r), ['Kedai Segar', 'Warung Bu Sri'], reason: q);
        for (final s in r) {
          expectCategoryOrPlaceOnly(s);
          expect(s.subtitle, 'Kategori Minuman', reason: q);
        }
      }
      expect(
        identical(build('minuman', market)[1].warung, warungBuSri),
        isTrue,
      );
    });

    test('address match is rank 3 with a location subtitle', () {
      final r = build('dowo', market);
      expect(r, hasLength(1));
      expectCategoryOrPlaceOnly(r.single);
      expect(identical(r.single.warung, warungBuSri), isTrue);
      expect(r.single.subtitle, 'Lokasi Jl. Oro-Oro Dowo');
    });

    test('category wins over address when both match', () {
      final w = _warung(
        'Depot Pak Min',
        category: 'Sate',
        address: 'Jl. Sate Raya',
      );
      final r = build('sate', [w]);
      expectCategoryOrPlaceOnly(r.single);
      expect(r.single.subtitle, 'Kategori Sate');
    });

    test('a name match is not duplicated by its category match', () {
      final r = build('bakso', [baksoPakKumis]);
      final warungHits = r.where((s) => s.kind == SuggestionKind.warung);
      expect(warungHits, hasLength(1));
      expect(warungHits.single.rank, 0);
      expect(warungHits.single.matchStart, 0);
    });

    test('category-only hits sort after every name/menu hit', () {
      final r = build('sate', market);
      // "Depot Sate Madura" (word-start) and its menu "Sate Ayam" (prefix);
      // nothing matches only by category here because the name already does.
      expect(titles(r), ['Sate Ayam', 'Depot Sate Madura']);
      expect(ranks(r), [0, 1]);
      final mixed = build('sate', [
        _warung('Depot Pak Min', category: 'Sate'),
        _warung('Kedai Ngesate'),
      ]);
      expect(titles(mixed), ['Kedai Ngesate', 'Depot Pak Min']);
      expect(ranks(mixed), [2, 3]);
    });
  });

  group('limit', () {
    final many = [
      for (var i = 1; i <= 12; i++)
        _warung('Warung Nomor ${i.toString().padLeft(2, '0')}'),
    ];

    test('defaults to 8 suggestions', () {
      expect(build('warung', many), hasLength(8));
      expect(build('w', many), hasLength(8));
    });

    test('custom limit is respected', () {
      expect(build('warung', many, limit: 3), hasLength(3));
      expect(build('warung', many, limit: 1), hasLength(1));
      expect(build('warung', many, limit: 0), isEmpty);
      expect(build('warung', many, limit: 50), hasLength(12));
    });

    test('limit counts menu suggestions too', () {
      final w = _warung(
        'Depot Serba Ada',
        menus: [for (var i = 1; i <= 10; i++) _menu('Bakso Varian $i')],
      );
      expect(build('bakso', [w]), hasLength(8));
    });

    test('limit keeps the best-ranked suggestions', () {
      final warungs = [
        for (var i = 1; i <= 10; i++)
          _warung('Ngesate ${i.toString().padLeft(2, '0')}'),
        _warung('Depot Sate Kambing'),
        _warung('Sate Madura Cak Dul'),
      ];
      final r = build('sate', warungs, limit: 2);
      expect(titles(r), ['Sate Madura Cak Dul', 'Depot Sate Kambing']);
      expect(ranks(r), [0, 1]);
    });
  });

  group('fixes from review', () {
    test('shared default address never matches', () {
      final a = _warung(
        'Kedai Satu',
        address: SearchSuggestionEngine.defaultAddress,
      );
      final b = _warung(
        'Kedai Dua',
        address: SearchSuggestionEngine.defaultAddress,
      );
      expect(build('pasar', [a, b]), isEmpty);
      expect(build('dowo', [a, b]), isEmpty);
      // "d" only matches the names ("Kedai"), never via the shared address
      final byD = build('d', [a, b]);
      expect(titles(byD), ['Kedai Dua', 'Kedai Satu']);
      expect(byD.every((s) => s.rank < 3), isTrue);
    });

    test('accented letters are part of a word (not a word start)', () {
      final r = build('cel', [_warung('Pécel Lele')]);
      expect(r.single.rank, 2);
      expect(r.single.matchStart, 2);
      expectHighlightsQuery(r.single, 'cel');
      // A real word start later in the title is still preferred
      final r2 = build('le', [_warung('Pélé Lele')]);
      expect(r2.single.rank, 1);
      expect(r2.single.matchStart, 5);
    });

    test('identical menus in one warung appear once', () {
      final w = _warung(
        'Warung Legenda',
        menus: [
          _menu('Mie Jebew', price: 12000),
          _menu('Mie Jebew', price: 12000),
        ],
      );
      final r = build('mie', [w]);
      expect(titles(r), ['Mie Jebew']);
    });

    test('ties keep the original (repository) order, also past 33 items', () {
      final w = _warung(
        'Depot Serba Ada',
        menus: [
          for (var i = 0; i < 40; i++)
            _menu('Nasi ${String.fromCharCode(65 + (i % 26))}${i ~/ 26}'),
        ],
      );
      final r = SearchSuggestionEngine.build('nasi', [w], limit: 40);
      expect(titles(r), [for (final m in w.menus) m.name]);
    });

    test('menu category matches from 3 letters, after name matches', () {
      final w = _warung(
        'Warung Legenda',
        menus: [
          WarungMenuItem(
            name: 'Tempe mendol',
            description: 'Lauk & pendamping',
            price: 15000,
            imageUrl: '',
          ),
          WarungMenuItem(
            name: 'Lauk spesial',
            description: 'Makanan utama',
            price: 20000,
            imageUrl: '',
          ),
        ],
      );
      expect(titles(build('la', [w])), ['Lauk spesial']); // < 3 letters
      final r = build('lauk', [w]);
      expect(titles(r), ['Lauk spesial', 'Tempe mendol']);
      expect(ranks(r), [0, 3]);
      expect(r[1].kind, SuggestionKind.menu);
      expect(r[1].matchStart, -1);
      expect(r[1].subtitle, 'Lauk & pendamping · Warung Legenda · Rp15.000');
    });

    test('AI intent matches are appended last, without duplicates', () {
      final r = SearchSuggestionEngine.build(
        'murah',
        market,
        aiMatches: [kebabTurki, baksoPakKumis],
        aiLabel: 'Pilihan hemat (< Rp15.000)',
      );
      expect(titles(r), ['Kebab Turki', 'Bakso Pak Kumis']);
      expect(r.every((s) => s.kind == SuggestionKind.aiPick), isTrue);
      expect(ranks(r), [4, 4]);
      expect(r.first.subtitle, '✨ Pilihan hemat (< Rp15.000)');

      // With real name/menu matches, broad intents ("sate", "pedas", ...) do
      // not pad the list with unrelated stalls
      final r2 = SearchSuggestionEngine.build(
        'bakso',
        market,
        aiMatches: [baksoPakKumis, kebabTurki, warungBuSri],
        aiLabel: 'x',
      );
      expect(titles(r2), ['Bakso Pak Kumis', 'Bakso Urat']);
      expect(r2.any((s) => s.kind == SuggestionKind.aiPick), isFalse);

      // Duplicates inside aiMatches are shown once
      final r3 = SearchSuggestionEngine.build(
        'murah',
        market,
        aiMatches: [kebabTurki, kebabTurki],
      );
      expect(titles(r3), ['Kebab Turki']);
      expect(r3.single.subtitle, 'Rekomendasi AI');
    });

    test('AI picks are allowed next to category-only matches', () {
      final r = SearchSuggestionEngine.build(
        'minuman',
        market,
        aiMatches: [kedaiSegar, baksoPakKumis],
        aiLabel: 'Pilihan kopi & nongkrong',
      );
      // Category hits (rank 3) first; "Kedai Segar" is not repeated
      expect(titles(r), ['Kedai Segar', 'Warung Bu Sri', 'Bakso Pak Kumis']);
      expect(ranks(r), [3, 3, 4]);
    });

    test('decomposed accents and non-BMP letters are not word starts', () {
      // "e" + U+0301 (combining acute) before "cel"
      final decomposed = build('cel', [_warung('Pécel Lele')]);
      expect(decomposed.single.rank, 2);
      expect(decomposed.single.matchStart, 3);
      expectHighlightsQuery(decomposed.single, 'cel');
      // Mathematical bold "e" (U+1D41E, a surrogate pair) before "cel"
      final astral = build('cel', [_warung('P\u{1D41E}cel')]);
      expect(astral.single.rank, 2);
      // A real space is still a word start
      expect(build('cel', [_warung('Pe cel')]).single.rank, 1);
    });
  });

  group('invariants over many queries', () {
    final everything = [
      ...market,
      _warung('Bakso Sosis Mantap'),
      _warung('Ayam Geprek (Pedas)', menus: [_menu('Es Teh-Manis')]),
      _warung('BAKSO GRANAT', menus: [_menu('Paket (A+B) Hemat')]),
    ];
    const queries = [
      'a',
      'b',
      'e',
      's',
      'u',
      'k',
      'ka',
      'so',
      'sa',
      'sate',
      'urat',
      'manis',
      'oro',
      'Bakso',
      ' es ',
      '(',
      '+',
      '-',
      'minuman',
      'blok',
    ];

    test('ranks, highlights and ordering are consistent', () {
      for (final query in queries) {
        final q = query.trim().toLowerCase();
        final r = SearchSuggestionEngine.build(query, everything);
        expect(r.length, lessThanOrEqualTo(8), reason: query);

        for (final s in r) {
          final lower = s.title.toLowerCase();
          final why = '"${s.title}" for "$query" (rank ${s.rank})';
          switch (s.rank) {
            case 0:
              expect(lower.startsWith(q), isTrue, reason: why);
              expect(s.matchStart, 0, reason: why);
              expectHighlightsQuery(s, query);
            case 1:
              expect(lower.startsWith(q), isFalse, reason: why);
              expect(s.matchStart, greaterThan(0), reason: why);
              expect(
                _isAsciiAlnum(lower[s.matchStart - 1]),
                isFalse,
                reason: why,
              );
              expectHighlightsQuery(s, query);
            case 2:
              expect(lower.contains(q), isTrue, reason: why);
              // No occurrence may sit at a word start
              for (
                var i = lower.indexOf(q);
                i >= 0;
                i = lower.indexOf(q, i + 1)
              ) {
                expect(i, greaterThan(0), reason: why);
                expect(_isAsciiAlnum(lower[i - 1]), isTrue, reason: why);
              }
              expectHighlightsQuery(s, query);
            case 3:
              expect(lower.contains(q), isFalse, reason: why);
              expectCategoryOrPlaceOnly(s);
            default:
              fail('unexpected rank ${s.rank} for $why');
          }
        }

        for (var i = 1; i < r.length; i++) {
          final a = r[i - 1], b = r[i];
          final ordered =
              a.rank < b.rank ||
              (a.rank == b.rank && a.kind.index < b.kind.index) ||
              (a.rank == b.rank &&
                  a.kind == b.kind &&
                  a.title.length <= b.title.length);
          expect(
            ordered,
            isTrue,
            reason: 'order for "$query": "${a.title}" before "${b.title}"',
          );
        }
      }
    });
  });
}
