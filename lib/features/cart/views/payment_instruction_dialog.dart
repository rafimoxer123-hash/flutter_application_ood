import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/order_api_service.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class PaymentInstructionDialog extends StatefulWidget {
  final MidtransCoreSession session;

  const PaymentInstructionDialog({super.key, required this.session});

  /// Menampilkan dialog pembayaran Core API (QRIS / GoPay / VA).
  /// Mengembalikan [ServerOrder] terbaru jika sudah terverifikasi lunas,
  /// atau `null` jika pengguna menutup dialog sebelum membayar.
  static Future<ServerOrder?> show(
    BuildContext context, {
    required MidtransCoreSession session,
  }) {
    return showDialog<ServerOrder?>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PaymentInstructionDialog(session: session),
    );
  }

  @override
  State<PaymentInstructionDialog> createState() =>
      _PaymentInstructionDialogState();
}

class _PaymentInstructionDialogState extends State<PaymentInstructionDialog> {
  Timer? _pollingTimer;
  bool _isManualChecking = false;
  bool _isSyncInFlight = false;

  @override
  void initState() {
    super.initState();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _cekStatusPembayaran(manual: false);
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _cekStatusPembayaran({required bool manual}) async {
    if (_isSyncInFlight && !manual) return;
    if (_isManualChecking) return;

    _isSyncInFlight = true;
    if (manual) setState(() => _isManualChecking = true);

    try {
      final result = await OrderApiService.instance
          .syncMidtransPaymentWithStatus(widget.session.kodePesanan);

      if (!mounted) return;

      if (result.isPaid) {
        _pollingTimer?.cancel();
        Navigator.of(context).pop(result.order);
      } else if (manual) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pembayaran belum diterima. Selesaikan pembayaran lalu coba lagi.',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      final isUnauthorized = e.statusCode == 401;
      if (manual || isUnauthorized) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
      if (isUnauthorized) {
        _pollingTimer?.cancel();
        Navigator.of(context).pop(null);
      }
    } catch (_) {
      if (mounted && manual) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mengecek status pembayaran.')),
        );
      }
    } finally {
      _isSyncInFlight = false;
      if (mounted && manual) {
        setState(() => _isManualChecking = false);
      }
    }
  }

  Future<void> _salinTeks(String teks, String label) async {
    await Clipboard.setData(ClipboardData(text: teks));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label berhasil disalin')));
  }

  Future<void> _bukaDeeplink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat membuka aplikasi GoPay di perangkat ini.'),
        ),
      );
    }
  }

  String _formatRupiah(int amount) {
    final teks = amount.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < teks.length; i++) {
      final sisa = teks.length - i;
      buffer.write(teks[i]);
      if (sisa > 1 && sisa % 3 == 1) buffer.write('.');
    }
    return 'Rp $buffer';
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.session;
    final hasQrString = p.qrString != null && p.qrString!.isNotEmpty;
    final hasQrUrl = p.qrUrl != null && p.qrUrl!.isNotEmpty;
    final isMandiri = p.billerCode != null && p.billKey != null;
    final isVa = p.vaNumber != null && p.vaNumber!.isNotEmpty;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Pembayaran ${p.metode.isEmpty ? "Online" : p.metode}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              if (p.grossAmount > 0) ...[
                const SizedBox(height: 6),
                Text(
                  'Total: ${_formatRupiah(p.grossAmount)}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.green.shade700,
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // 1. QRIS / GoPay QR
              if (hasQrString) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: QrImageView(
                    data: p.qrString!,
                    version: QrVersions.auto,
                    size: 210,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Scan QR ini melalui aplikasi e-wallet atau mobile banking Anda.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                ),
              ] else if (hasQrUrl && !isVa && !isMandiri) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Image.network(
                    p.qrUrl!,
                    width: 210,
                    height: 210,
                    errorBuilder: (_, __, ___) => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'QR GoPay tidak bisa dimuat di browser. Gunakan tombol Buka GoPay atau pilih QRIS.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ],

              // Deeplink GoPay
              if (p.deeplinkUrl != null && p.deeplinkUrl!.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _bukaDeeplink(p.deeplinkUrl!),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: const Text('Buka Aplikasi GoPay'),
                  ),
                ),
              ],

              // 2. BCA / BRI Virtual Account
              if (isVa)
                _InfoCopyBox(
                  label: 'Bank ${p.bank ?? p.metode} Virtual Account',
                  value: p.vaNumber!,
                  onCopy: () =>
                      _salinTeks(p.vaNumber!, 'Nomor Virtual Account'),
                ),

              // 3. Mandiri Bill (echannel)
              if (isMandiri) ...[
                _InfoCopyBox(
                  label: 'Kode Perusahaan (Biller Code)',
                  value: p.billerCode!,
                  onCopy: () => _salinTeks(p.billerCode!, 'Kode Perusahaan'),
                ),
                const SizedBox(height: 10),
                _InfoCopyBox(
                  label: 'Kode Bayar (Bill Key)',
                  value: p.billKey!,
                  onCopy: () => _salinTeks(p.billKey!, 'Kode Bayar'),
                ),
              ],

              if (p.expiryTime != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Batas bayar: ${p.expiryTime}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],

              // Tombol bantu khusus Debug Mode untuk tes di simulator.sandbox.midtrans.com
              if (kDebugMode && hasQrUrl) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => _salinTeks(p.qrUrl!, 'URL QR Simulator'),
                  icon: const Icon(Icons.bug_report, size: 16),
                  label: const Text('Salin URL QR (Simulator Sandbox)'),
                ),
              ],

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: _isManualChecking
                      ? null
                      : () => _cekStatusPembayaran(manual: true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _isManualChecking
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Saya Sudah Bayar'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  child: const Text('Tutup / Bayar Nanti'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoCopyBox extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onCopy;

  const _InfoCopyBox({
    required this.label,
    required this.value,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  value,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onCopy,
            icon: const Icon(Icons.copy, size: 20),
            tooltip: 'Salin',
          ),
        ],
      ),
    );
  }
}
