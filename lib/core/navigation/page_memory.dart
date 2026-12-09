import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_application_ood/core/navigation/browser_session_storage.dart';

/// Satu halaman yang tersimpan: nama di [PageRegistry] dan data untuk
/// membangunnya kembali (hanya nilai JSON: String, num, bool, null, List, Map).
class SavedPage {
  final String name;
  final Map<String, dynamic> args;

  const SavedPage(this.name, [this.args = const {}]);

  Map<String, dynamic> toJson() => {'name': name, 'args': args};

  static SavedPage? fromJson(Object? json) {
    if (json is! Map) return null;
    final name = json['name'];
    if (name is! String || name.isEmpty) return null;
    final args = json['args'];
    return SavedPage(
      name,
      args is Map ? Map<String, dynamic>.from(args) : const {},
    );
  }
}

class _Entry {
  final int order;
  SavedPage page;
  _Entry(this.order, this.page);
}

/// ============================================================================
/// PageMemory: mengingat tumpukan halaman yang sedang terbuka.
///
/// Setiap halaman membungkus isinya dengan [RememberPage]. Saat halaman
/// dibuka, ia didaftarkan; saat ditutup (pop/replace), ia dihapus. Tumpukan
/// disimpan di sessionStorage browser sehingga ketika browser di-refresh,
/// aplikasi membuka kembali halaman yang terakhir ditinggalkan (lihat
/// `onGenerateInitialRoutes` di main.dart). Di platform non-web tidak aktif.
/// ============================================================================
class PageMemory {
  PageMemory._();

  static final PageMemory instance = PageMemory._();

  static const String _storageKey = 'ood_page_stack_v1';

  /// Halaman hasil pemulihan memakai urutan negatif (di bawah halaman baru).
  static const int _restoredBase = -100000;

  /// Kunci di RouteSettings.arguments yang menandai posisi halaman hasil pemulihan.
  static const String restoreIndexKey = '__pageMemoryRestoreIndex';

  final Map<Object, _Entry> _entries = {};
  int _nextOrder = 0;

  bool get enabled => BrowserSessionStorage.isAvailable;

  /// Tumpukan halaman tersimpan dari kunjungan sebelumnya (bawah → atas).
  List<SavedPage> readSaved() {
    if (!enabled) return const [];
    final raw = BrowserSessionStorage.read(_storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded.map(SavedPage.fromJson).whereType<SavedPage>().toList();
    } catch (_) {
      return const [];
    }
  }

  /// Mendaftarkan halaman [owner]. [restoreIndex] diisi bila halaman ini
  /// dibangun ulang dari tumpukan tersimpan, agar urutannya tetap sama
  /// walau Navigator membangun rute dalam urutan berbeda.
  void enter(Object owner, SavedPage page, {int? restoreIndex}) {
    if (!enabled) return;
    final existing = _entries[owner];
    if (existing != null) {
      existing.page = page;
    } else {
      final order = restoreIndex != null
          ? _restoredBase + restoreIndex
          : _nextOrder++;
      _entries[owner] = _Entry(order, page);
    }
    _persist();
  }

  /// Memperbarui data halaman yang sudah terdaftar (mis. kategori/tab berganti).
  void update(Object owner, SavedPage page) {
    if (!enabled) return;
    final existing = _entries[owner];
    if (existing == null) return;
    final String before;
    final String after;
    try {
      before = jsonEncode(existing.page.toJson());
      after = jsonEncode(page.toJson());
    } catch (_) {
      return; // args bukan JSON: abaikan, jangan ganggu build halaman
    }
    existing.page = page;
    if (before != after) _persist();
  }

  void leave(Object owner) {
    if (!enabled) return;
    if (_entries.remove(owner) != null) _persist();
  }

  /// Menghapus seluruh tumpukan (mis. saat logout).
  void clear() {
    _entries.clear();
    if (enabled) BrowserSessionStorage.remove(_storageKey);
  }

  void _persist() {
    final sorted = _entries.values.toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    // Halaman dengan args yang tidak bisa dijadikan JSON dilewati saja
    final pages = <Map<String, dynamic>>[];
    for (final e in sorted) {
      try {
        jsonEncode(e.page.args);
        pages.add(e.page.toJson());
      } catch (_) {
        debugPrint('PageMemory: args ${e.page.name} bukan JSON, dilewati');
      }
    }
    BrowserSessionStorage.write(_storageKey, jsonEncode(pages));
  }
}

/// Membungkus isi sebuah halaman agar [PageMemory] mengingatnya.
///
/// Letakkan di paling luar `build` halaman (membungkus Scaffold):
/// ```dart
/// return RememberPage(
///   name: PageNames.detailWarung,
///   args: {'id': warung.id, 'name': warung.name},
///   child: Scaffold(...),
/// );
/// ```
/// Bila [enabled] false (mis. halaman yang tampil sebagai tab di dalam
/// HomePage), halaman tidak dicatat.
class RememberPage extends StatefulWidget {
  final String name;
  final Map<String, dynamic> args;
  final bool enabled;
  final Widget child;

  const RememberPage({
    super.key,
    required this.name,
    this.args = const {},
    this.enabled = true,
    required this.child,
  });

  @override
  State<RememberPage> createState() => _RememberPageState();
}

class _RememberPageState extends State<RememberPage> {
  bool _registered = false;

  SavedPage get _page => SavedPage(widget.name, widget.args);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_registered || !widget.enabled) return;
    _registered = true;
    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    final restoreIndex = routeArgs is Map
        ? routeArgs[PageMemory.restoreIndexKey]
        : null;
    PageMemory.instance.enter(
      this,
      _page,
      restoreIndex: restoreIndex is int ? restoreIndex : null,
    );
  }

  @override
  void didUpdateWidget(RememberPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      if (_registered) {
        PageMemory.instance.leave(this);
        _registered = false;
      }
      return;
    }
    if (!_registered) {
      _registered = true;
      PageMemory.instance.enter(this, _page);
    } else {
      PageMemory.instance.update(this, _page);
    }
  }

  @override
  void dispose() {
    if (_registered) PageMemory.instance.leave(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
