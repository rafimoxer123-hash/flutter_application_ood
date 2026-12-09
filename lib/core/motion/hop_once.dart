import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:flutter_application_ood/core/motion/app_motion.dart';

/// ============================================================================
/// HopOnce: [child] meloncat kecil satu kali (membesar sedikit sambil naik,
/// lalu kembali) saat pertama dipasang dengan [play] = true.
///
/// Untuk memutar ulang, beri [key] baru (mis. ValueKey dari nomor urut) agar
/// widget dipasang ulang. Dipakai untuk ikon tab yang baru dipilih.
/// ============================================================================
class HopOnce extends StatefulWidget {
  const HopOnce({
    super.key,
    required this.child,
    this.play = true,
    this.scale = 1.18,
    this.lift = 2,
  });

  final Widget child;

  /// false: tampil diam (mis. saat halaman baru dibuka)
  final bool play;

  /// Skala terbesar di puncak loncatan
  final double scale;

  /// Tinggi loncatan dalam piksel
  final double lift;

  @override
  State<HopOnce> createState() => _HopOnceState();
}

class _HopOnceState extends State<HopOnce> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.play && !AppMotion.reduced(context)) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // Gelombang 0 → 1 → 0: cepat naik, pelan turun
        final t = Curves.easeOut.transform(_controller.value);
        final wave = math.sin(math.pi * t);
        return Transform.translate(
          offset: Offset(0, -widget.lift * wave),
          child: Transform.scale(
            scale: 1 + (widget.scale - 1) * wave,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
