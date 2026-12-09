import 'package:flutter/material.dart';

import 'package:flutter_application_ood/core/motion/app_motion.dart';

/// ============================================================================
/// SuccessCheck: tanda berhasil. Lingkaran muncul dari kecil ke besar dengan
/// sedikit pantulan, lalu tanda centang tergambar di dalamnya seperti digores
/// pena. Diputar sekali saat pertama tampil.
///
/// Elemen lain yang ingin muncul SETELAH centang selesai bisa memakai
/// [revealDelay] sebagai jeda awal (lihat FadeSlideIn).
/// ============================================================================
class SuccessCheck extends StatefulWidget {
  const SuccessCheck({
    super.key,
    this.size = 88,
    this.color = const Color(0xFF16392A),
    this.checkColor = Colors.white,
  });

  /// Garis tengah lingkaran
  final double size;

  /// Warna lingkaran
  final Color color;

  /// Warna tanda centang
  final Color checkColor;

  /// Lama seluruh animasi (lingkaran + centang)
  static const Duration duration = Duration(milliseconds: 900);

  /// Jeda yang disarankan untuk elemen yang muncul setelah centang tergambar
  static const Duration revealDelay = Duration(milliseconds: 650);

  @override
  State<SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<SuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SuccessCheck.duration,
  );

  // Lingkaran: 0 → 1 dengan pantulan pada 45% pertama
  late final CurvedAnimation _circle = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.45, curve: AppMotion.pop),
  );

  // Centang: tergambar setelah lingkaran hampir selesai
  late final CurvedAnimation _check = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.38, 0.78, curve: AppMotion.enter),
  );

  bool _started = false;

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
    _circle.dispose();
    _check.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Berhasil',
      image: true,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: ScaleTransition(
          scale: _circle,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
            ),
            child: CustomPaint(
              painter: _CheckPainter(
                progress: _check,
                color: widget.checkColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Menggambar tanda centang sepanjang [progress] (0 = kosong, 1 = utuh).
class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.progress, required this.color})
    : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final value = progress.value.clamp(0.0, 1.0);
    if (value <= 0) return;

    final path = Path()
      ..moveTo(size.width * 0.29, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.67)
      ..lineTo(size.width * 0.72, size.height * 0.37);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * value), paint);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.progress != progress;
}
