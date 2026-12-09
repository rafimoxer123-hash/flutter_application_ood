import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/order_manager.dart';
import 'package:flutter_application_ood/features/cart/views/order_detail_page.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';

/// Riwayat pesanan.
///
/// - Sudah login: pesanan dari backend (dimuat ulang saat dibuka dan saat
///   ditarik ke bawah). Pesanan yang masih berjalan tampil di atas.
/// - Belum login: riwayat demo lokal seperti sebelumnya.
class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({super.key});

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage> {
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _errorRed = Color(0xFFB91C1C);

  @override
  void initState() {
    super.initState();
    if (OrderManager.instance.usesServer) {
      unawaited(OrderManager.instance.refreshFromServer());
    }
  }

  String _formatCurrency(int amount) {
    final formatted = amount.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match match) => '${match[1]}.',
    );
    return 'Rp$formatted';
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year}, $hour:$minute';
  }

  Future<void> _onRefresh() {
    final manager = OrderManager.instance;
    return manager.usesServer
        ? manager.refreshFromServer()
        : Future<void>.value();
  }

  @override
  Widget build(BuildContext context) {
    // Dicatat agar halaman ini dibuka kembali setelah browser di-refresh
    return RememberPage(
      name: PageNames.riwayatPesanan,
      child: Scaffold(
        backgroundColor: const Color(0xFFF9F8F3),
        appBar: AppBar(
          backgroundColor: _primaryGreen,
          foregroundColor: Colors.white,
          title: Text(
            'Riwayat Pesanan',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
          ),
        ),
        body: AnimatedBuilder(
          animation: OrderManager.instance,
          builder: (context, _) {
            final manager = OrderManager.instance;
            final server = manager.usesServer;
            final history = manager.historyOrders;
            // Pesanan server yang masih berjalan ikut ditampilkan di atas
            final active = server
                ? manager.activeOrders
                : const <OrderItemModel>[];

            final Widget content;
            if (server && !manager.serverLoaded && manager.isRefreshing) {
              content = ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 160),
                  Center(
                    child: CircularProgressIndicator(color: _primaryGreen),
                  ),
                ],
              );
            } else if (history.isEmpty && active.isEmpty) {
              content = ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (server && manager.serverError != null)
                    _errorBanner(manager.serverError!),
                  _emptyState(server),
                ],
              );
            } else {
              content = ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (server && manager.serverError != null) ...[
                    _errorBanner(manager.serverError!),
                    const SizedBox(height: 12),
                  ],
                  if (active.isNotEmpty) ...[
                    _sectionTitle('Sedang berjalan'),
                    for (final order in active) ...[
                      _orderCard(context, order),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 6),
                  ],
                  if (server && history.isNotEmpty)
                    _sectionTitle('Selesai & dibatalkan'),
                  for (final order in history) ...[
                    _orderCard(context, order),
                    const SizedBox(height: 10),
                  ],
                ],
              );
            }

            return RefreshIndicator(
              color: _primaryGreen,
              onRefresh: _onRefresh,
              child: content,
            );
          },
        ),
      ),
    );
  }

  Widget _emptyState(bool server) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 100, 8, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            color: _textColorMuted,
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(
            server ? 'Belum ada pesanan' : 'Belum ada pesanan selesai',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            server
                ? 'Pesanan yang kamu buat akan muncul di sini. Tarik ke bawah untuk memuat ulang.'
                : 'Riwayat akan muncul setelah status selesai diterima dari server.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 17, color: _errorRed),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.plusJakartaSans(
                color: _errorRed,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          color: _textColorDark,
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _orderCard(BuildContext context, OrderItemModel order) {
    final server = order.server;
    final cancelled = server?.isCancelled ?? false;
    // Pesanan online yang belum lunas (atau dananya perlu dikembalikan)
    final badge = server == null ? null : orderPaymentBadge(server);
    // Pesanan online Baru yang belum dibayar sudah berstatus "Menunggu
    // pembayaran"/"Pembayaran gagal": lencananya tidak mengulang teks yang
    // sama, statusnya saja yang diberi warna lencana
    final badgeRepeatsStatus = badge != null && badge.label == order.status;
    final paymentBadge = badgeRepeatsStatus ? null : badge;
    final statusColor = badge != null && badgeRepeatsStatus
        ? _badgeColors(badge.tone).$2
        : (cancelled ? _errorRed : _primaryGreen);
    final card = Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OrderDetailPage(order: order),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      order.warungName,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      order.status,
                      textAlign: TextAlign.end,
                      style: GoogleFonts.plusJakartaSans(
                        color: statusColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (server != null) ...[
                const SizedBox(height: 3),
                Text(
                  '${order.orderId} · ${_formatDate(order.createdAt)}',
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 5),
              Text(
                order.itemsSummary,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorMuted,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    _formatCurrency(order.totalPayment),
                    style: GoogleFonts.plusJakartaSans(
                      color: _primaryGreen,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (paymentBadge != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _paymentChip(paymentBadge),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );

    // Kartu mengecil sedikit saat ditekan (riak tetap terlihat)
    return PressableScale(pressedScale: 0.98, child: card);
  }

  // Warna latar dan teks lencana pembayaran
  static (Color, Color) _badgeColors(PaymentBadgeTone tone) => switch (tone) {
    PaymentBadgeTone.pending => (
      const Color(0xFFFEF3C7),
      const Color(0xFFB45309),
    ),
    PaymentBadgeTone.problem => (const Color(0xFFFEE2E2), _errorRed),
    PaymentBadgeTone.refund => (
      const Color(0xFFE0F2FE),
      const Color(0xFF0369A1),
    ),
  };

  // Lencana kecil status pembayaran, mis. "Menunggu pembayaran"
  Widget _paymentChip(PaymentBadge badge) {
    final (Color background, Color color) = _badgeColors(badge.tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        badge.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.plusJakartaSans(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
