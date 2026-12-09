import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:flutter_application_ood/core/motion/app_motion.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/cart_manager.dart';

/// Tempat mendarat animasi "terbang ke keranjang" (ikon atau tombol keranjang
/// yang sedang terlihat di layar).
abstract interface class CartLanding {
  /// Bila ada beberapa tempat mendarat di halaman yang sama, yang prioritasnya
  /// paling besar yang dipakai.
  int get landingPriority;

  /// Posisi di layar; null bila sedang tidak bisa didarati (halaman tertutup
  /// halaman lain, belum tergambar, dst.).
  Rect? get landingRect;

  /// Dipanggil saat foto menu tiba: mainkan efek meletup.
  void land();
}

/// ============================================================================
/// CartFly: animasi foto menu terbang ke keranjang.
///
/// Cara pakai di tombol "tambah ke keranjang" (panggil SETELAH addItem
/// berhasil):
/// ```dart
/// Builder(
///   builder: (buttonContext) => TapSurface(
///     onTap: () {
///       final added = CartManager.instance.addItem(...);
///       if (!added) return;
///       CartFly.run(buttonContext, imageUrl: menu.imageUrl);
///     },
///     ...
///   ),
/// )
/// ```
/// Foto terbang dari posisi widget pemilik `buttonContext` ke tempat mendarat
/// yang terlihat di halaman yang sedang aktif: [CartBadgeIcon] di navigasi
/// bawah atau tombol yang dibungkus [CartFlyTarget]. Bila tidak ada tempat
/// mendarat, atau pengguna meminta animasi dikurangi, tidak ada yang terbang.
/// ============================================================================
abstract final class CartFly {
  static final List<CartLanding> _landings = [];

  /// Jumlah foto yang sedang terbang. Badge keranjang menunda perubahan
  /// angkanya sampai foto mendarat.
  static final ValueNotifier<int> inFlight = ValueNotifier<int>(0);

  static void register(CartLanding landing) => _landings.add(landing);

  static void unregister(CartLanding landing) => _landings.remove(landing);

  /// Posisi widget pemilik [context] di layar (null bila belum tergambar).
  /// Berguna untuk mencatat titik awal SEBELUM widgetnya ditutup, mis. lembar
  /// bawah yang akan di-pop.
  static Rect? rectOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Terbangkan foto dari widget pemilik [source].
  static void run(BuildContext source, {String? imageUrl}) {
    final from = rectOf(source);
    if (from == null) return;
    runFrom(source, from, imageUrl: imageUrl);
  }

  /// Terbangkan foto dari posisi [from] (koordinat layar). [context] hanya
  /// dipakai untuk menemukan lapisan teratas aplikasi, jadi boleh milik widget
  /// yang segera ditutup.
  static void runFrom(BuildContext context, Rect from, {String? imageUrl}) {
    if (AppMotion.reduced(context)) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    inFlight.value++;
    // Tunggu satu frame: tempat mendarat bisa baru muncul akibat penambahan
    // ini (mis. bar keranjang yang tampil setelah item pertama).
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final target = _bestLanding();
      if (target == null || !overlay.mounted) {
        _flightEnded();
        return;
      }
      late final OverlayEntry entry;
      entry = OverlayEntry(
        builder: (_) => _Flyer(
          from: from,
          target: target,
          imageUrl: imageUrl,
          onEnd: (landed) {
            if (landed) {
              if (entry.mounted) entry.remove();
              target.land();
            }
            _flightEnded();
          },
        ),
      );
      overlay.insert(entry);
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  static void _flightEnded() {
    if (inFlight.value > 0) inFlight.value--;
  }

  static CartLanding? _bestLanding() {
    CartLanding? best;
    for (final landing in _landings) {
      if (landing.landingRect == null) continue;
      if (best == null || landing.landingPriority >= best.landingPriority) {
        best = landing;
      }
    }
    return best;
  }
}

/// Bagian bersama untuk widget yang bisa didarati: mendaftar ke [CartFly] dan
/// menghitung posisinya hanya bila halamannya sedang aktif.
mixin _CartLandingState<T extends StatefulWidget> on State<T>
    implements CartLanding {
  ModalRoute<Object?>? _route;
  bool _tickerEnabled = true;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    CartFly.register(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    // false di tab IndexedStack yang sedang tidak tampil
    _visible = Visibility.of(context);
  }

  @override
  void dispose() {
    CartFly.unregister(this);
    super.dispose();
  }

  @override
  Rect? get landingRect {
    if (!mounted || !_tickerEnabled || !_visible) return null;
    // Halaman di bawah halaman lain tidak boleh didarati
    if (_route != null && !_route!.isCurrent) return null;
    return CartFly.rectOf(context);
  }
}

/// ============================================================================
/// CartFlyTarget: menjadikan [child] (mis. tombol "Keranjang (N)") tempat
/// mendarat animasi terbang. Saat foto tiba, [child] meletup kecil.
/// ============================================================================
class CartFlyTarget extends StatefulWidget {
  const CartFlyTarget({
    super.key,
    required this.child,
    this.priority = 2,
    this.bumpScale = 1.06,
  });

  final Widget child;

  /// Lihat [CartLanding.landingPriority]
  final int priority;

  /// Skala terbesar saat meletup
  final double bumpScale;

  @override
  State<CartFlyTarget> createState() => _CartFlyTargetState();
}

class _CartFlyTargetState extends State<CartFlyTarget>
    with SingleTickerProviderStateMixin, _CartLandingState<CartFlyTarget> {
  late final AnimationController _bump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  int get landingPriority => widget.priority;

  @override
  void land() {
    if (mounted) _bump.forward(from: 0);
  }

  @override
  void dispose() {
    _bump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _bumpTween(widget.bumpScale).animate(_bump),
      child: widget.child,
    );
  }
}

/// ============================================================================
/// CartBadgeIcon: ikon keranjang dengan bulatan jumlah porsi di pojoknya.
///
/// Bulatan tampil bila keranjang berisi, dan meletup setiap kali jumlahnya
/// bertambah. Bila ada foto yang sedang terbang ke ikon ini, angkanya baru
/// berubah (dan meletup) saat foto tiba. Ikon ini otomatis menjadi tempat
/// mendarat [CartFly].
/// ============================================================================
class CartBadgeIcon extends StatefulWidget {
  const CartBadgeIcon({
    super.key,
    required this.icon,
    this.priority = 1,
    this.badgeColor = const Color(0xFFDE8A36),
    this.labelStyle,
  });

  /// Ikon keranjang (warna dan ukuran mengikuti IconTheme, mis. dari bar
  /// navigasi bawah)
  final IconData icon;

  /// Lihat [CartLanding.landingPriority]
  final int priority;

  /// Warna bulatan
  final Color badgeColor;

  /// Gaya angka di dalam bulatan
  final TextStyle? labelStyle;

  @override
  State<CartBadgeIcon> createState() => _CartBadgeIconState();
}

class _CartBadgeIconState extends State<CartBadgeIcon>
    with SingleTickerProviderStateMixin, _CartLandingState<CartBadgeIcon> {
  late final AnimationController _bump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  // Jumlah yang sedang DITAMPILKAN (bisa tertinggal dari isi keranjang selama
  // ada foto yang masih terbang)
  int _shown = CartManager.instance.totalItems;

  @override
  int get landingPriority => widget.priority;

  @override
  void initState() {
    super.initState();
    CartManager.instance.addListener(_onCartChanged);
    CartFly.inFlight.addListener(_onFlightsChanged);
  }

  @override
  void dispose() {
    CartManager.instance.removeListener(_onCartChanged);
    CartFly.inFlight.removeListener(_onFlightsChanged);
    _bump.dispose();
    super.dispose();
  }

  void _onCartChanged() {
    final total = CartManager.instance.totalItems;
    if (total <= _shown) {
      // Berkurang atau dikosongkan: langsung tampilkan
      if (total != _shown) setState(() => _shown = total);
      return;
    }
    // Bertambah: tunggu satu frame untuk tahu apakah ada foto yang terbang
    // ke sini. Bila ada, angka baru ditampilkan saat foto mendarat.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || CartFly.inFlight.value > 0) return;
      _showCurrentTotal();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _onFlightsChanged() {
    // Semua foto sudah mendarat (atau batal): samakan angka dengan keranjang
    if (CartFly.inFlight.value == 0 && mounted) _showCurrentTotal();
  }

  @override
  void land() => _showCurrentTotal(alwaysBump: true);

  void _showCurrentTotal({bool alwaysBump = false}) {
    if (!mounted) return;
    final total = CartManager.instance.totalItems;
    final increased = total > _shown;
    if (total != _shown) setState(() => _shown = total);
    if (increased || alwaysBump) _bump.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final label = _shown > 99 ? '99+' : '$_shown';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(widget.icon),
        if (_shown > 0)
          Positioned(
            top: -5,
            right: -9,
            child: ScaleTransition(
              scale: _bumpTween(1.3).animate(_bump),
              child: Container(
                constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: widget.badgeColor,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  label,
                  semanticsLabel: '$_shown porsi di keranjang',
                  style:
                      widget.labelStyle ??
                      const TextStyle(
                        fontSize: 10,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E232A),
                      ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Gerakan meletup: 1 → [peak] → 1, dengan sedikit pantulan saat kembali.
Animatable<double> _bumpTween(double peak) => TweenSequence<double>([
  TweenSequenceItem(
    tween: Tween<double>(
      begin: 1,
      end: peak,
    ).chain(CurveTween(curve: Curves.easeOut)),
    weight: 40,
  ),
  TweenSequenceItem(
    tween: Tween<double>(
      begin: peak,
      end: 1,
    ).chain(CurveTween(curve: Curves.easeOutBack)),
    weight: 60,
  ),
]);

/// Foto kecil yang terbang melengkung dari [from] ke [target].
class _Flyer extends StatefulWidget {
  const _Flyer({
    required this.from,
    required this.target,
    required this.imageUrl,
    required this.onEnd,
  });

  final Rect from;
  final CartLanding target;
  final String? imageUrl;

  /// landed = true bila foto sampai di tujuan
  final void Function(bool landed) onEnd;

  @override
  State<_Flyer> createState() => _FlyerState();
}

class _FlyerState extends State<_Flyer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.fly,
  );
  late Offset _end;
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    _end = widget.target.landingRect?.center ?? widget.from.center;
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) _finish(true);
    });
    _controller.forward();
  }

  void _finish(bool landed) {
    if (_ended) return;
    _ended = true;
    widget.onEnd(landed);
  }

  @override
  void dispose() {
    if (!_ended) {
      _ended = true;
      // Ditutup sebelum sampai (mis. aplikasi berpindah halaman). Penghitung
      // dikembalikan setelah proses penutupan selesai, bukan di tengahnya.
      final onEnd = widget.onEnd;
      scheduleMicrotask(() => onEnd(false));
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final startSize = widget.from.shortestSide.clamp(30.0, 48.0);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = AppMotion.move.transform(_controller.value);
        final start = widget.from.center;
        // Tujuan dibaca ulang tiap frame: tempat mendarat bisa masih bergerak
        final end = widget.target.landingRect?.center ?? _end;
        _end = end;
        // Lintasan melengkung: titik kendali di atas garis lurus
        final control = Offset(
          (start.dx + end.dx) / 2,
          math.min(start.dy, end.dy) - 90,
        );
        final u = 1 - t;
        final position =
            start * (u * u) + control * (2 * u * t) + end * (t * t);
        final size = lerpDouble(startSize, 16, t)!;
        // Memudar pada 20% terakhir
        final opacity = t < 0.8 ? 1.0 : ((1 - t) / 0.2).clamp(0.0, 1.0);
        return Positioned(
          left: position.dx - size / 2,
          top: position.dy - size / 2,
          width: size,
          height: size,
          child: IgnorePointer(
            child: Opacity(opacity: opacity, child: child),
          ),
        );
      },
      child: _FlyerFace(imageUrl: widget.imageUrl),
    );
  }
}

/// Isi foto yang terbang: foto menu, atau ikon makanan bila fotonya tidak ada.
class _FlyerFace extends StatelessWidget {
  const _FlyerFace({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    const fallback = ColoredBox(
      color: Color(0xFFFBEEDF),
      child: FittedBox(
        child: Padding(
          padding: EdgeInsets.all(6),
          child: Icon(Icons.restaurant_rounded, color: Color(0xFFB0661F)),
        ),
      ),
    );
    final url = imageUrl?.trim() ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: url.isEmpty
          ? fallback
          : Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => fallback,
            ),
    );
  }
}
