import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:flutter_application_ood/core/motion/app_motion.dart';

/// ============================================================================
/// PressableScale: efek "ditekan" untuk tombol dan kartu.
///
/// [child] mengecil sedikit saat jari/mouse menekan, lalu memantul kembali saat
/// dilepas. Widget ini hanya MENDENGARKAN sentuhan (tidak mengambil alih), jadi
/// aksi ketuk milik [child] (InkWell, ElevatedButton, dst.) tetap berjalan
/// seperti biasa. Cukup bungkus tombol yang sudah ada.
/// ============================================================================
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.pressedScale = 0.94,
    this.enabled = true,
  });

  final Widget child;

  /// Skala saat ditekan: 0.94 tombol, 0.98 kartu lebar, 0.9 tombol ikon kecil.
  final double pressedScale;

  /// false bila tombolnya sedang nonaktif (mis. onPressed null).
  final bool enabled;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  // Sentuhan yang sudah "diambil" oleh PressableScale terdalam. Sentuhan
  // dikirim dari widget terdalam ke luar, jadi tombol "+" di dalam kartu
  // mengambilnya lebih dulu dan kartunya tidak ikut mengecil.
  static final Set<int> _claimedPointers = <int>{};

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.press,
    reverseDuration: AppMotion.release,
  );

  // Saat dilepas (arah mundur) kurva easeInBack membuat ukuran sedikit
  // melewati 1.0 lalu kembali: efek membal ringan.
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeInBack,
  );

  Timer? _pressTimer;
  int? _pointer;
  Offset? _downPosition;

  bool get _active => widget.enabled && !AppMotion.reduced(context);

  void _handleDown(PointerDownEvent event) {
    if (!_active || _pointer != null) return;
    if (!_claimedPointers.add(event.pointer)) return;
    _pointer = event.pointer;
    _downPosition = event.position;
    // Sama seperti riak InkWell: tunggu sebentar supaya gerakan menggulir
    // daftar tidak membuat kartu ikut mengecil.
    _pressTimer?.cancel();
    _pressTimer = Timer(kPressTimeout, () {
      _pressTimer = null;
      if (mounted) _controller.forward();
    });
  }

  void _handleMove(PointerMoveEvent event) {
    final start = _downPosition;
    if (event.pointer != _pointer || start == null) return;
    // Jari bergeser jauh: ini menggulir, bukan menekan
    if ((event.position - start).distance > kTouchSlop) _cancelPress();
  }

  void _handleUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _claimedPointers.remove(event.pointer);
    _pointer = null;
    _downPosition = null;
    final wasQuickTap = _pressTimer != null;
    _pressTimer?.cancel();
    _pressTimer = null;
    if (wasQuickTap || _controller.status == AnimationStatus.forward) {
      // Ketukan cepat: tetap mainkan gerakan mengecil sampai selesai supaya
      // terlihat, baru memantul kembali.
      _controller.forward().whenCompleteOrCancel(() {
        if (mounted && _pointer == null) _controller.reverse();
      });
    } else {
      _controller.reverse();
    }
  }

  void _handleCancel(PointerCancelEvent event) {
    if (event.pointer == _pointer) _cancelPress();
  }

  void _cancelPress() {
    final pointer = _pointer;
    if (pointer != null) _claimedPointers.remove(pointer);
    _pointer = null;
    _downPosition = null;
    _pressTimer?.cancel();
    _pressTimer = null;
    if (_controller.value > 0) _controller.reverse();
  }

  @override
  void didUpdateWidget(PressableScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && oldWidget.enabled) _cancelPress();
  }

  @override
  void dispose() {
    final pointer = _pointer;
    if (pointer != null) _claimedPointers.remove(pointer);
    _pressTimer?.cancel();
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _handleDown,
      onPointerMove: _handleMove,
      onPointerUp: _handleUp,
      onPointerCancel: _handleCancel,
      child: ScaleTransition(
        scale: Tween<double>(
          begin: 1,
          end: widget.pressedScale,
        ).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

/// ============================================================================
/// TapSurface: permukaan yang bisa diketuk, dengan riak (ripple) yang TERLIHAT
/// dan efek tekan.
///
/// Pengganti pola `InkWell(child: Container(decoration: BoxDecoration(color)))`.
/// Pada pola itu riak digambar di bawah Container berwarna sehingga tertutup
/// dan tombol tampak tidak bereaksi. Di sini warna latar dipasang pada Material
/// sehingga riak tampil di atasnya.
///
/// Contoh (tombol kotak hijau "+"):
/// ```dart
/// TapSurface(
///   onTap: tambah,
///   color: const Color(0xFF16392A),
///   borderRadius: BorderRadius.circular(8),
///   child: const SizedBox(
///     width: 34,
///     height: 34,
///     child: Icon(Icons.add, color: Colors.white, size: 20),
///   ),
/// )
/// ```
/// ============================================================================
class TapSurface extends StatelessWidget {
  const TapSurface({
    super.key,
    required this.child,
    required this.onTap,
    this.color = Colors.transparent,
    this.borderRadius = BorderRadius.zero,
    this.border = BorderSide.none,
    this.shape,
    this.pressedScale = 0.94,
    this.onLongPress,
  });

  /// Isi tombol (ukuran, padding, dan perataan diatur di sini)
  final Widget child;

  /// Aksi saat diketuk; null berarti nonaktif (tanpa riak dan efek tekan)
  final VoidCallback? onTap;

  final VoidCallback? onLongPress;

  /// Warna latar tombol
  final Color color;

  /// Sudut membulat (diabaikan bila [shape] diisi)
  final BorderRadius borderRadius;

  /// Garis tepi (diabaikan bila [shape] diisi)
  final BorderSide border;

  /// Bentuk khusus, mis. `CircleBorder(side: BorderSide(...))` untuk tombol
  /// bulat. Bila diisi, [borderRadius] dan [border] tidak dipakai.
  final ShapeBorder? shape;

  /// Lihat [PressableScale.pressedScale]
  final double pressedScale;

  @override
  Widget build(BuildContext context) {
    final ShapeBorder effectiveShape =
        shape ?? RoundedRectangleBorder(borderRadius: borderRadius, side: border);
    return PressableScale(
      enabled: onTap != null || onLongPress != null,
      pressedScale: pressedScale,
      child: Material(
        color: color,
        shape: effectiveShape,
        // Perubahan warna garis (mis. chip terpilih) langsung, sama seperti
        // warna latarnya; bawaan Material memudarkannya selama 200 ms.
        animationDuration: Duration.zero,
        // Gaya teks turunan dipertahankan (Material biasanya menggantinya)
        textStyle: DefaultTextStyle.of(context).style,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          customBorder: effectiveShape,
          child: child,
        ),
      ),
    );
  }
}
