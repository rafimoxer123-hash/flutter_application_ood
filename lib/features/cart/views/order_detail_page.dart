import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/order_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/review_manager.dart';

class OrderDetailPage extends StatelessWidget {
  final OrderItemModel order;

  const OrderDetailPage({super.key, required this.order});

  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE5E2D9);

  OrderItemModel get _currentOrder {
    for (final candidate in [
      ...OrderManager.instance.activeOrders,
      ...OrderManager.instance.historyOrders,
    ]) {
      if (candidate.orderId == order.orderId) return candidate;
    }
    return order;
  }

  int _stepFor(OrderItemModel currentOrder) {
    final status = currentOrder.status.toLowerCase().replaceAll('_', ' ');
    if (status.contains('tolak') ||
        status.contains('reject') ||
        status.contains('batal') ||
        status.contains('cancel')) {
      return -1;
    }
    if (status.contains('selesai') ||
        status.contains('delivered') ||
        status.contains('diterima pelanggan')) {
      return 4;
    }
    if (status.contains('antar') ||
        status.contains('delivery') ||
        status.contains('on the way')) {
      return 3;
    }
    if (status.contains('masak') ||
        status.contains('siap') ||
        status.contains('prepar')) {
      return 2;
    }
    if (status.contains('terima') || status.contains('accept')) {
      return 1;
    }
    return 0;
  }

  String _formatCurrency(int amount) {
    final formatted = amount.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match match) => '${match[1]}.',
    );
    return 'Rp$formatted';
  }

  String _formatCreatedAt(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year}, $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: OrderManager.instance,
      builder: (context, _) {
        final currentOrder = _currentOrder;
        final currentStep = _stepFor(currentOrder);
        const steps = [
          'Menunggu toko',
          'Diterima toko',
          'Disiapkan',
          'Diantar',
          'Selesai',
        ];
        final rejected = currentStep == -1;

        return Scaffold(
          backgroundColor: const Color(0xFFF9F8F3),
          appBar: AppBar(
            backgroundColor: _primaryGreen,
            foregroundColor: Colors.white,
            title: Text(
              'Detail Pesanan',
              style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: Text(
                  'Status demo dari data lokal. Status diterima/ditolak dan pelacakan live perlu sinkronisasi backend.',
                  style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF9A3412),
                    fontSize: 11.5,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _section(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentOrder.orderId,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      currentOrder.status,
                      style: GoogleFonts.plusJakartaSans(
                        color: rejected
                            ? const Color(0xFFB91C1C)
                            : _primaryGreen,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Dibuat ${_formatCreatedAt(currentOrder.createdAt)}',
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    if (rejected) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Toko menolak atau pesanan dibatalkan. Hubungi bantuan untuk informasi lanjutan.',
                        style: TextStyle(
                          color: Color(0xFFB91C1C),
                          fontSize: 12,
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 18),
                      ...List.generate(steps.length, (index) {
                        final isComplete = index <= currentStep;
                        final isLast = index == steps.length - 1;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 28,
                              child: Column(
                                children: [
                                  Icon(
                                    isComplete
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                    color: isComplete
                                        ? _primaryGreen
                                        : const Color(0xFFD1D5DB),
                                    size: 20,
                                  ),
                                  if (!isLast)
                                    Container(
                                      width: 2,
                                      height: 24,
                                      color: isComplete
                                          ? _primaryGreen
                                          : const Color(0xFFE5E7EB),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                steps[index],
                                style: GoogleFonts.plusJakartaSans(
                                  color: isComplete
                                      ? _textColorDark
                                      : _textColorMuted,
                                  fontSize: 12.5,
                                  fontWeight: index == currentStep
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _section(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentOrder.warungName,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(currentOrder.itemsSummary, style: _bodyStyle),
                    const Divider(height: 24, color: _borderColor),
                    _detailRow(
                      'Alamat pengiriman',
                      currentOrder.deliveryAddress,
                    ),
                    const SizedBox(height: 10),
                    _detailRow('Estimasi demo', currentOrder.estimatedTime),
                    const SizedBox(height: 10),
                    _detailRow('Metode pembayaran', currentOrder.paymentMethod),
                    const SizedBox(height: 10),
                    _detailRow('Kurir', currentOrder.driverName),
                    const Divider(height: 24, color: _borderColor),
                    _detailRow(
                      'Total pesanan',
                      _formatCurrency(currentOrder.totalPayment),
                      isBold: true,
                    ),
                  ],
                ),
              ),
              if (currentStep == 4) ...[
                const SizedBox(height: 14),
                _reviewSection(context, currentOrder),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _reviewSection(BuildContext context, OrderItemModel currentOrder) {
    return AnimatedBuilder(
      animation: ReviewManager.instance,
      builder: (context, _) {
        final review = ReviewManager.instance.reviewFor(currentOrder.orderId);
        return _section(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ulasan warung',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              if (review == null)
                Text(
                  'Pesanan selesai. Bagikan penilaianmu untuk warung ini.',
                  style: _bodyStyle,
                )
              else ...[
                Row(
                  children: List.generate(
                    5,
                    (index) => Icon(
                      index < review.rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: const Color(0xFFD97706),
                      size: 20,
                    ),
                  ),
                ),
                if (review.comment.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(review.comment, style: _bodyStyle),
                ],
                const SizedBox(height: 4),
                Text(
                  'Ulasan tersimpan di perangkat ini.',
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _showReviewDialog(context, currentOrder),
                icon: const Icon(Icons.rate_review_outlined, size: 18),
                label: Text(review == null ? 'Tulis ulasan' : 'Ubah ulasan'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showReviewDialog(
    BuildContext context,
    OrderItemModel currentOrder,
  ) async {
    final commentController = TextEditingController(
      text:
          ReviewManager.instance.reviewFor(currentOrder.orderId)?.comment ?? '',
    );
    var rating =
        ReviewManager.instance.reviewFor(currentOrder.orderId)?.rating ?? 5;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Beri ulasan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(currentOrder.warungName, style: _bodyStyle),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (index) => IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setDialogState(() => rating = index + 1),
                    icon: Icon(
                      index < rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: const Color(0xFFD97706),
                      size: 28,
                    ),
                  ),
                ),
              ),
              TextField(
                controller: commentController,
                maxLength: 300,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Ceritakan pengalamanmu (opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final saved = ReviewManager.instance.saveReview(
                  orderId: currentOrder.orderId,
                  warungName: currentOrder.warungName,
                  rating: rating,
                  comment: commentController.text,
                );
                if (saved) Navigator.pop(dialogContext);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    commentController.dispose();
  }

  static const TextStyle _bodyStyle = TextStyle(
    color: _textColorMuted,
    fontSize: 12,
  );

  Widget _section({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: child,
    );
  }

  Widget _detailRow(String label, String value, {bool isBold = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 11.5,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
