import 'package:flutter/material.dart';

import 'package:flutter_application_ood/core/motion/app_motion.dart';

/// ============================================================================
/// FadeSlideIn: [child] muncul sekali saat pertama tampil, memudar masuk sambil
/// naik sedikit. Beri [delay] yang bertambah per baris untuk kemunculan
/// berurutan (mis. rincian pesanan yang tampil seperti struk dicetak).
///
/// Jeda dihitung oleh pengendali animasi, bukan Timer, sehingga tidak ada
/// pekerjaan tertunda yang tertinggal saat halaman ditutup.
/// ============================================================================
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = AppMotion.medium,
    this.offsetY = 12,
  });

  final Widget child;

  /// Waktu tunggu sebelum mulai muncul
  final Duration delay;

  /// Lama gerakan muncul (di luar [delay])
  final Duration duration;

  /// Jarak naik dalam piksel
  final double offsetY;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _reveal;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final total = widget.delay + widget.duration;
    _controller = AnimationController(vsync: this, duration: total);
    final begin = total.inMicroseconds == 0
        ? 0.0
        : widget.delay.inMicroseconds / total.inMicroseconds;
    _reveal = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, 1, curve: AppMotion.enter),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _reveal,
      builder: (context, child) => Opacity(
        opacity: _reveal.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - _reveal.value) * widget.offsetY),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}
