import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';

/// ============================================================================
/// Potongan tampilan pembayaran yang dipakai halaman Validasi Transaksi dan
/// Detail Pesanan: hitung mundur batas bayar, pembangun ulang berwaktu, dan
/// konfirmasi pembatalan.
/// ============================================================================

/// Hitung mundur batas bayar, mis. "Bayar dalam 54:12 · sebelum 14:35".
/// Diperbarui tiap detik sampai [deadline] lewat; saat itu [onExpired]
/// dipanggil sekali (mis. untuk langsung mengecek status ke server),
/// termasuk bila [deadline] sudah lewat saat widget ini dibuat. Batas baru
/// yang juga sudah lewat tidak memicunya lagi; batas baru di masa depan
/// memicunya lagi saat habis. Batas baru yang hanya bergeser kurang dari
/// 2 detik (pembulatan `sisaDetik` dan lama perjalanan respons) diabaikan
/// agar angkanya tidak melompat setiap kali status dicek.
class PaymentCountdown extends StatefulWidget {
  const PaymentCountdown({
    super.key,
    required this.deadline,
    this.shownDeadline,
    this.payable = true,
    this.onExpired,
  });

  /// Batas waktu menurut jam perangkat ([ServerPayment.countdownDeadline]):
  /// dasar hitung mundur.
  final DateTime deadline;

  /// Batas waktu menurut server (PembayaranDto.kedaluwarsaPada) untuk teks
  /// "sebelum 14:35" (dalam waktu lokal); bila null memakai [deadline].
  final DateTime? shownDeadline;

  /// false bila pesanan sudah tidak bisa dibayar lagi walaupun waktunya belum
  /// habis (sisa waktu kurang dari 2 menit tanpa halaman pembayaran yang bisa
  /// dibuka): hitung mundurnya berwarna merah dan tanpa ajakan membayar,
  /// "Dibatalkan otomatis dalam 01:30" (lihat [paymentCountdownLabel]).
  final bool payable;

  final VoidCallback? onExpired;

  @override
  State<PaymentCountdown> createState() => _PaymentCountdownState();
}

class _PaymentCountdownState extends State<PaymentCountdown> {
  /// Pergeseran batas yang dianggap sama (lihat [PaymentCountdown]).
  static const Duration _jitterTolerance = Duration(seconds: 2);

  Timer? _ticker;

  // Batas yang sedang dihitung mundur
  late DateTime _deadline;

  // true setelah onExpired dipanggil untuk keadaan habis yang sekarang
  bool _notified = false;

  bool get _expired => !DateTime.now().isBefore(_deadline);

  @override
  void initState() {
    super.initState();
    _deadline = widget.deadline;
    _start();
  }

  @override
  void didUpdateWidget(PaymentCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.deadline.difference(_deadline).abs() < _jitterTolerance) return;
    _deadline = widget.deadline;
    _start();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start() {
    _ticker?.cancel();
    _ticker = null;
    if (_expired) {
      // Sudah habis saat dibuat (atau batas barunya juga sudah lewat). Dipanggil
      // setelah frame ini selesai: pemanggil biasanya memanggil setState.
      if (_notified) return;
      _notified = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onExpired?.call();
      });
      return;
    }
    _notified = false;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    final expired = _expired;
    setState(() {});
    if (expired) {
      _ticker?.cancel();
      _ticker = null;
      if (_notified) return;
      _notified = true;
      widget.onExpired?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final expired = !now.isBefore(_deadline);
    final payable = widget.payable;
    // Merah bila waktunya habis atau pesanan sudah tidak bisa dibayar lagi
    final danger = expired || !payable;
    final color = danger ? const Color(0xFFB91C1C) : const Color(0xFF9A3412);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: danger ? const Color(0xFFFEF2F2) : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: danger ? const Color(0xFFFECACA) : const Color(0xFFFED7AA),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            expired ? Icons.timer_off_outlined : Icons.timer_outlined,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text.rich(
              TextSpan(
                text: paymentCountdownLabel(_deadline, now, payable: payable),
                children: [
                  if (!expired && payable)
                    TextSpan(
                      text: ' · sebelum ${_formatDeadline(now)}',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                ],
              ),
              style: GoogleFonts.plusJakartaSans(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                // Angka sama lebar agar hitung mundur tidak bergoyang
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Jam batas bayar menurut server, dalam waktu lokal; tanggal ikut bila bukan
  // hari ini. "Hari ini" diperkirakan dari jam server (batas server dikurangi
  // sisa waktu), agar jam perangkat yang meleset tidak mengacaukannya.
  String _formatDeadline(DateTime now) {
    final shown = widget.shownDeadline ?? _deadline;
    final local = shown.toLocal();
    final today = shown.subtract(_deadline.difference(now)).toLocal();
    final clock =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    final sameDay =
        local.year == today.year &&
        local.month == today.month &&
        local.day == today.day;
    return sameDay ? clock : '${local.day}/${local.month} $clock';
  }
}

/// Membangun ulang [builder] setiap kali salah satu waktu di [times] tiba.
/// Halaman pesanan hanya dibangun ulang saat datanya berubah, padahal
/// sebagian tampilannya bergantung pada waktu, mis. tombol bayar yang harus
/// hilang begitu sisa waktu bayar kurang dari 2 menit ([newPaymentCutoff])
/// atau saat hitung mundurnya nol ([paymentUiChangeTimes]). Waktu yang sudah
/// lewat diabaikan. Juga dibangun ulang saat aplikasi aktif lagi: timer bisa
/// terlambat selama perangkat tidur (jam timer Android ikut berhenti) atau
/// selama tab tersembunyi (web memperlambat timer).
class RebuildAt extends StatefulWidget {
  const RebuildAt({super.key, required this.times, required this.builder});

  final List<DateTime> times;
  final WidgetBuilder builder;

  @override
  State<RebuildAt> createState() => _RebuildAtState();
}

class _RebuildAtState extends State<RebuildAt> {
  Timer? _timer;
  AppLifecycleListener? _lifecycleListener;

  // Waktu terakhir yang sudah memicu pembangunan ulang: tidak dijadwalkan
  // lagi walaupun jam perangkat tertinggal dari timer (mis. jam mundur)
  DateTime? _firedFor;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(onResume: _handleResume);
    _schedule();
  }

  @override
  void didUpdateWidget(RebuildAt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (listEquals(oldWidget.times, widget.times)) return;
    _firedFor = null;
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycleListener?.dispose();
    super.dispose();
  }

  // Aplikasi aktif lagi: tampilan dihitung ulang dengan jam sekarang dan
  // timer dijadwalkan ulang dari jam itu
  void _handleResume() {
    if (!mounted) return;
    setState(() {});
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    final now = DateTime.now();
    final fired = _firedFor;
    final after = fired != null && fired.isAfter(now) ? fired : now;
    DateTime? next;
    for (final time in widget.times) {
      if (time.isAfter(after) && (next == null || time.isBefore(next))) {
        next = time;
      }
    }
    if (next == null) return;
    final target = next;
    // +1 ms: saat dibangun ulang, waktunya sudah benar-benar lewat
    _timer = Timer(
      target.difference(now) + const Duration(milliseconds: 1),
      () {
        _timer = null;
        _firedFor = target;
        if (!mounted) return;
        setState(() {});
        _schedule();
      },
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Dialog konfirmasi "Batalkan pesanan". true bila pembeli setuju.
Future<bool> confirmCancelOrder(BuildContext context, ServerOrder order) async {
  final online = !order.isCashOnDelivery;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Batalkan pesanan?'),
      content: Text(
        'Pesanan ${order.kode} dari ${order.tokoNama} akan dibatalkan dan '
        'tidak diteruskan ke warung.'
        '${online ? ' Halaman pembayaran yang masih terbuka tidak perlu '
                  'dilanjutkan lagi.' : ''}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Tidak'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB91C1C),
          ),
          child: const Text('Ya, batalkan'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
