import 'package:flutter/material.dart';

import 'package:flutter_application_ood/core/motion/app_motion.dart';

/// ============================================================================
/// RollingNumber: angka yang "bergulir" ke nilai baru seperti angka meteran.
///
/// Saat [value] naik, teks lama bergeser ke atas dan teks baru masuk dari
/// bawah; saat turun, arahnya terbalik. Dipakai untuk jumlah porsi dan nominal
/// harga supaya perubahannya terlihat, tidak melompat.
///
/// Contoh:
/// ```dart
/// RollingNumber(value: item.quantity, style: gayaTeks)
/// RollingNumber(
///   value: cart.grandTotal,
///   format: (v) => formatRupiah(v.toInt()),
///   style: gayaTeks,
///   alignment: Alignment.centerRight,
/// )
/// ```
/// ============================================================================
class RollingNumber extends StatefulWidget {
  const RollingNumber({
    super.key,
    required this.value,
    this.format,
    this.style,
    this.alignment = Alignment.center,
    this.textAlign,
  });

  /// Nilai yang ditampilkan; arah gulir ditentukan dari naik/turunnya nilai ini
  final num value;

  /// Pengubah nilai menjadi teks (mis. format Rupiah). Default: `value.toString()`
  final String Function(num value)? format;

  final TextStyle? style;

  /// Perataan teks di dalam kotaknya saat lebar teks lama dan baru berbeda
  final AlignmentGeometry alignment;

  final TextAlign? textAlign;

  @override
  State<RollingNumber> createState() => _RollingNumberState();
}

class _RollingNumberState extends State<RollingNumber> {
  // true: nilai terakhir naik (teks bergulir ke atas)
  bool _goingUp = true;

  @override
  void didUpdateWidget(RollingNumber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _goingUp = widget.value > oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentKey = ValueKey<num>(widget.value);
    final text = widget.format?.call(widget.value) ?? widget.value.toString();

    return AnimatedSwitcher(
      duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.medium,
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      layoutBuilder: (currentChild, previousChildren) => ClipRect(
        child: Stack(
          alignment: widget.alignment,
          children: [...previousChildren, ?currentChild],
        ),
      ),
      transitionBuilder: (child, animation) {
        // Teks baru masuk dari bawah (naik) atau atas (turun); teks lama
        // keluar ke arah sebaliknya. Animasi teks lama berjalan mundur (1 → 0).
        final isIncoming = child.key == currentKey;
        final dy = _goingUp ? 1.0 : -1.0;
        final offset = Tween<Offset>(
          begin: Offset(0, isIncoming ? dy : -dy),
          end: Offset.zero,
        ).animate(animation);
        return SlideTransition(
          position: offset,
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      child: Text(
        text,
        key: currentKey,
        style: widget.style,
        textAlign: widget.textAlign,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}
