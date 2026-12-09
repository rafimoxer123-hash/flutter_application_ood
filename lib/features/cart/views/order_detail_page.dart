import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/core/services/external_link_service.dart';
import 'package:flutter_application_ood/core/services/payment_window.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/order_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/review_manager.dart';
import 'package:flutter_application_ood/features/cart/views/payment_widgets.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/app_route_observer.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';

/// Penanda langkah timeline yang sedang berjalan tetapi belum selesai (mis.
/// menunggu pembayaran): ikon dan warnanya menggantikan centang hijau.
typedef _StepMark = ({IconData icon, Color color});

/// Detail pesanan.
///
/// - Pesanan backend ([OrderItemModel.isServerOrder]): dimuat ulang saat
///   dibuka, lalu setiap 10 detik selama pesanan masih berjalan (berhenti
///   saat selesai/dibatalkan atau halaman ditutup). Selama pembayaran online
///   menunggu, status dicocokkan ke Midtrans (sinkron pembayaran), termasuk
///   saat aplikasi/tab aktif lagi. Selama halaman ini tertutup halaman lain,
///   pembaruan otomatis dilewati lalu dikirim sekali saat tampil lagi; setelah
///   server menjawab 429, pembaruan otomatis berikutnya (termasuk pemuatan
///   saat halaman dibuka) menunggu 60 detik.
///   Menampilkan menu, total, status dan batas waktu pembayaran, tombol
///   bayar/batalkan, dan kartu kurir GoSend/GrabExpress bila ada.
/// - Pesanan demo lokal: tampilan lama (status dari data lokal).
class OrderDetailPage extends StatefulWidget {
  final OrderItemModel order;

  const OrderDetailPage({super.key, required this.order});

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> with RouteAware {
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE5E2D9);
  static const Color _accentOrange = Color(0xFFDE8A36);
  static const Color _pendingAmber = Color(0xFFB45309);
  static const Color _errorRed = Color(0xFFB91C1C);
  static const Color _lineGrey = Color(0xFFE5E7EB);
  static const Color _gojekGreen = Color(0xFF00AA13);
  static const Color _grabTeal = Color(0xFF00A88F);

  /// Jeda pembaruan otomatis selama pesanan masih berjalan.
  static const Duration _pollInterval = Duration(seconds: 10);

  // Pembaruan otomatis: satu timer sekali jalan, dijadwalkan ulang setelah
  // tiap pembaruan selesai
  Timer? _pollTimer;

  // true selama pesanan dipantau otomatis (berhenti saat selesai/dibatalkan,
  // sesi berakhir, atau pesanan tidak ditemukan)
  bool _polling = false;
  bool _refreshing = false;
  Future<void>? _refreshInFlight;

  // true selama pembaruan yang diminta pembeli (tombol muat ulang) berjalan;
  // pembaruan otomatis tidak menampilkan indikator agar tidak berkedip
  bool _manualRefreshing = false;

  // true bila pembeli sedang menunggu hasil pembaruan yang berjalan (tombol
  // muat ulang, tarik ke bawah, cek status): galat 429 ditampilkan
  bool _manualWaiting = false;
  String? _refreshError;
  DateTime? _lastUpdated;
  bool _openingPayment = false;
  bool _cancelling = false;
  String? _paymentNote;

  // true bila _paymentNote mengajak membayar lagi (galat membuka halaman
  // pembayaran, "Kamu bisa bayar ulang"): disembunyikan begitu pembayaran
  // tidak bisa dimulai lagi (sisa waktu kurang dari 2 menit, batas habis)
  bool _paymentNoteInvitesRetry = false;

  // Pesan bila sinkron pembayaran terakhir gagal karena layanan pembayaran
  // sedang bermasalah (data pesanan tetap dimuat)
  String? _syncError;
  AppLifecycleListener? _lifecycleListener;
  ModalRoute<dynamic>? _route;
  bool _missedWhileHidden = false;

  // Hitung mundur di perangkat habis: server dicek SEKALI per batas waktu
  // (kedaluwarsaPada), tidak berulang
  bool _expiryChecked = false;
  DateTime? _expiryCheckedFor;

  bool get _isServerOrder => widget.order.isServerOrder;

  ServerOrder? get _latestServerOrder =>
      OrderManager.instance.findServerOrder(widget.order.orderId) ??
      widget.order.server;

  @override
  void initState() {
    super.initState();
    if (_isServerOrder && AuthSession.instance.isAuthenticated) {
      // Muat status terbaru saat dibuka (pembayaran yang masih menunggu
      // langsung dicocokkan ke Midtrans), lalu pantau selama masih berjalan
      final current = _latestServerOrder;
      _polling = true;
      if (_rateLimited) {
        // Server baru saja menjawab 429 (mis. ke halaman Validasi): data yang
        // sudah ada ditampilkan dulu, pembaruan pertama menunggu jedanya
        // habis agar jatah permintaan pembeli tidak makin terpakai
        _schedulePoll(immediate: true);
      } else {
        unawaited(
          _refresh(
            syncPayment: current != null && shouldPollPayment(current),
          ).whenComplete(_scheduleNextPoll),
        );
      }
      // Kembali dari halaman pembayaran/aplikasi lain: perbarui saat itu juga
      _lifecycleListener = AppLifecycleListener(
        onResume: () => _schedulePoll(immediate: true),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isServerOrder) return;
    // Untuk tahu kapan halaman ini tertutup halaman lain dan tampil lagi
    final route = ModalRoute.of(context);
    _route = route;
    if (route is PageRoute<dynamic>) appRouteObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _lifecycleListener?.dispose();
    _stopPolling();
    super.dispose();
  }

  void _stopPolling() {
    _polling = false;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  // false selama halaman ini tertutup halaman lain atau dialog
  bool get _isRouteCurrent => _route?.isCurrent ?? true;

  // Halaman di atasnya ditutup dan halaman ini tampil lagi: pembaruan yang
  // terlewat dikirim sekali, sekarang (tetap menunggu jeda 429 bila ada).
  // Bila pemberitahuan ini tidak datang, pembaruan terjadwal berikutnya yang
  // menyusulkannya.
  @override
  void didPopNext() {
    if (!_missedWhileHidden) return;
    _missedWhileHidden = false;
    _schedulePoll(immediate: true);
  }

  /// true selama jeda setelah server menjawab 429 masih berlaku.
  bool get _rateLimited {
    final until = OrderManager.instance.statusRateLimitedUntil;
    return until != null && until.isAfter(DateTime.now());
  }

  /// Menjadwalkan pembaruan otomatis berikutnya: setelah [delay], secepatnya
  /// bila [immediate], atau setelah [_pollInterval]. Setelah server menjawab
  /// 429, menunggu sampai jedanya habis (OrderManager.statusRateLimitedUntil,
  /// berlaku untuk semua halaman).
  void _schedulePoll({bool immediate = false, Duration? delay}) {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (!mounted || !_polling) return;
    _pollTimer = Timer(
      nextPollDelay(
        delay ?? (immediate ? Duration.zero : _pollInterval),
        rateLimitedUntil: OrderManager.instance.statusRateLimitedUntil,
      ),
      _poll,
    );
  }

  // Setelah pembaruan selesai: jadwal biasa, kecuali pengecekan lain sudah
  // dijadwalkan selama pembaruan berjalan (mis. saat batas waktu habis)
  void _scheduleNextPoll() {
    if (_pollTimer == null) _schedulePoll();
  }

  void _poll() {
    _pollTimer = null;
    final current = _latestServerOrder;
    if (!mounted ||
        current == null ||
        !current.isActive ||
        !AuthSession.instance.isAuthenticated) {
      _stopPolling();
      return;
    }
    if (!_isRouteCurrent) {
      // Tertutup halaman lain (yang memantau sendiri bila perlu): lewati,
      // dikirim sekali saat halaman ini tampil lagi
      _missedWhileHidden = true;
      _schedulePoll();
      return;
    }
    _missedWhileHidden = false;
    // Pembayaran online masih menunggu: cocokkan ke Midtrans, bukan sekadar
    // membaca ulang data server
    unawaited(
      _refresh(
        syncPayment: shouldPollPayment(current),
      ).whenComplete(_scheduleNextPoll),
    );
  }

  /// Memuat ulang pesanan. [syncPayment]: minta server mencocokkan status
  /// pembayaran ke Midtrans dulu (dipakai selama pembayaran menunggu).
  /// [manual]: diminta pembeli, jadi galat 429 ditampilkan ([showProgress]
  /// juga menandai permintaan pembeli). Bila pembaruan lain sedang berjalan,
  /// cukup menunggu pembaruan itu.
  Future<void> _refresh({
    bool showProgress = false,
    bool manual = false,
    bool syncPayment = false,
  }) {
    if (!_isServerOrder) return Future<void>.value();
    if (showProgress || manual) _manualWaiting = true;
    if (showProgress && mounted) setState(() => _manualRefreshing = true);
    return _refreshInFlight ??= _load(
      syncPayment: syncPayment,
    ).whenComplete(() => _refreshInFlight = null);
  }

  Future<void> _load({required bool syncPayment}) async {
    _refreshing = true;
    final kode = widget.order.orderId;
    final before = _latestServerOrder;
    _syncError = null;
    try {
      final order = syncPayment
          ? await _syncOrRefresh(kode)
          : await OrderManager.instance.refreshOne(kode);
      _refreshError = null;
      _lastUpdated = DateTime.now();
      // Status bayar berubah: catatan lama (mis. "belum diterima") dihapus
      if (before == null || paymentStateOf(before) != paymentStateOf(order)) {
        _paymentNote = null;
      }
      if (!order.isActive) _stopPolling();
    } on ApiException catch (error) {
      if (error.statusCode == 429) {
        // Terlalu banyak permintaan: OrderManager mencatat jedanya, jadi
        // pembaruan otomatis berikutnya menunggu 60 detik. Pembaruan
        // otomatis diam saja; yang diminta pembeli menampilkan pesan server.
        if (_manualWaiting) _refreshError = error.message;
      } else {
        _refreshError = error.message;
        // Sesi berakhir / pesanan tidak ditemukan: berhenti memantau
        if (error.statusCode == 401 || error.statusCode == 404) {
          _stopPolling();
        }
      }
    } catch (error) {
      debugPrint('OrderDetailPage: gagal memuat ${widget.order.orderId}: $error');
      _refreshError = 'Status terbaru belum bisa dimuat. Coba lagi.';
    } finally {
      _refreshing = false;
      _manualRefreshing = false;
      _manualWaiting = false;
      if (mounted) setState(() {});
    }
  }

  // Sinkron pembayaran ke Midtrans. Bila layanan pembayaran sedang bermasalah
  // (502/503), data pesanan tetap dimuat biasa agar halaman tidak menampilkan
  // galat setiap kali dipantau; pesannya disimpan untuk tombol cek status.
  Future<ServerOrder> _syncOrRefresh(String kode) async {
    try {
      return await OrderManager.instance.syncPayment(kode);
    } on ApiException catch (error) {
      if (error.statusCode != 502 && error.statusCode != 503) rethrow;
      _syncError = error.message;
      return OrderManager.instance.refreshOne(kode);
    }
  }

  OrderItemModel get _currentOrder =>
      OrderManager.instance.findOrder(widget.order.orderId) ?? widget.order;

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

  String _formatClock(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    final second = time.second.toString().padLeft(2, '0');
    return '$hour:$minute:$second';
  }

  static const List<String> _steps = [
    'Menunggu toko',
    'Diterima toko',
    'Disiapkan',
    'Diantar',
    'Selesai',
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([OrderManager.instance, AuthSession.instance]),
      builder: (context, _) {
        final currentOrder = _currentOrder;
        final server = currentOrder.server;
        // Dicatat agar halaman ini dibuka kembali setelah browser di-refresh
        // (memakai data terbaru agar tampilan awalnya tidak usang)
        return RememberPage(
          name: PageNames.detailPesanan,
          args: {'order': currentOrder.toJson()},
          child: server != null
              ? _buildServerScaffold(context, currentOrder, server)
              : _buildDemoScaffold(context, currentOrder),
        );
      },
    );
  }

  Scaffold _scaffold({required Widget body, List<Widget>? actions}) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F8F3),
      appBar: AppBar(
        backgroundColor: _primaryGreen,
        foregroundColor: Colors.white,
        title: Text(
          'Detail Pesanan',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
        ),
        actions: actions,
      ),
      body: body,
    );
  }

  // ===========================================================================
  // PESANAN DEMO (lokal)
  // ===========================================================================

  Widget _buildDemoScaffold(BuildContext context, OrderItemModel currentOrder) {
    final currentStep = _stepFor(currentOrder);
    final rejected = currentStep == -1;

    return _scaffold(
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
                    color: rejected ? _errorRed : _primaryGreen,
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
                    style: TextStyle(color: _errorRed, fontSize: 12),
                  ),
                ] else ...[
                  const SizedBox(height: 18),
                  _statusTimeline(context, _steps, currentStep),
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
                _detailRow('Alamat pengiriman', currentOrder.deliveryAddress),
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
  }

  // ===========================================================================
  // PESANAN BACKEND
  // ===========================================================================

  Widget _buildServerScaffold(
    BuildContext context,
    OrderItemModel currentOrder,
    ServerOrder order,
  ) {
    final step = orderTimelineStep(order.status, order.pengiriman);
    final loggedIn = AuthSession.instance.isAuthenticated;
    final courier = order.pengiriman;
    // Pembayaran online menunggu: muat ulang = cocokkan status ke Midtrans
    final syncPayment = shouldPollPayment(order);

    return _scaffold(
      actions: [
        if (loggedIn)
          _manualRefreshing
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                )
              : IconButton(
                  tooltip: 'Muat ulang status',
                  onPressed: () => _refresh(
                    showProgress: true,
                    syncPayment: syncPayment,
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                ),
      ],
      body: RefreshIndicator(
        color: _primaryGreen,
        // Tarik ke bawah untuk memuat ulang (indikatornya milik RefreshIndicator)
        onRefresh: loggedIn
            ? () => _refresh(manual: true, syncPayment: syncPayment)
            : () async {},
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (!loggedIn) ...[
              _banner(
                icon: Icons.lock_outline_rounded,
                text:
                    'Kamu sudah keluar dari akun. Masuk lagi untuk melihat '
                    'status terbaru pesanan ini.',
                background: const Color(0xFFFFFBEB),
                border: const Color(0xFFFDE68A),
                color: const Color(0xFF92400E),
              ),
              const SizedBox(height: 14),
            ] else if (_refreshError != null) ...[
              _banner(
                icon: Icons.cloud_off_rounded,
                text: _refreshError!,
                background: const Color(0xFFFEF2F2),
                border: const Color(0xFFFECACA),
                color: _errorRed,
              ),
              const SizedBox(height: 14),
            ],
            _serverStatusSection(context, order, step),
            if (courier != null) ...[
              const SizedBox(height: 14),
              _courierCard(courier),
            ],
            const SizedBox(height: 14),
            _serverItemsSection(order),
            const SizedBox(height: 14),
            RebuildAt(
              // Tombol bayar hilang tepat saat sisa waktu kurang dari 2 menit
              // dan server tidak lagi membuat sesi baru, juga saat hitung
              // mundurnya nol
              times: paymentUiChangeTimes(order),
              builder: (context) => _serverPaymentSection(order),
            ),
            if (step == 4) ...[
              const SizedBox(height: 14),
              _reviewSection(context, currentOrder),
            ],
            if (order.bisaDibatalkan && loggedIn) ...[
              const SizedBox(height: 10),
              _cancelOrderAction(order),
            ],
          ],
        ),
      ),
    );
  }

  // "Batalkan pesanan": selama pesanan Baru dan belum dibayar (termasuk COD).
  // Nonaktif selama halaman pembayaran sedang dibuka.
  Widget _cancelOrderAction(ServerOrder order) {
    return Column(
      children: [
        TextButton.icon(
          onPressed: _cancelling || _openingPayment
              ? null
              : () => _cancelOrder(order),
          icon: _cancelling
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _errorRed,
                  ),
                )
              : const Icon(Icons.close_rounded, size: 18, color: _errorRed),
          label: Text(
            'Batalkan pesanan',
            style: GoogleFonts.plusJakartaSans(
              color: _errorRed,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Text(
          'Bisa dibatalkan selama warung belum memproses dan pesanan belum '
          'dibayar.',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            color: _textColorMuted,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }

  Future<void> _cancelOrder(ServerOrder order) async {
    if (_cancelling) return;
    final confirmed = await confirmCancelOrder(context, order);
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _cancelling = true);
    try {
      await OrderManager.instance.cancelOrder(order.kode);
      _paymentNote = null;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Pesanan ${order.kode} dibatalkan.'),
          backgroundColor: _primaryGreen,
        ),
      );
    } on ApiException catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(error.message), backgroundColor: _errorRed),
      );
      // Mis. pembayarannya baru saja masuk: tampilkan status terbaru
      if (error.statusCode == 409) unawaited(_refresh());
    } catch (error) {
      debugPrint('OrderDetailPage: gagal membatalkan ${order.kode}: $error');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Pesanan belum bisa dibatalkan. Coba lagi.'),
          backgroundColor: _errorRed,
        ),
      );
    }
    if (mounted) setState(() => _cancelling = false);
  }

  Widget _serverStatusSection(
    BuildContext context,
    ServerOrder order,
    int step,
  ) {
    final cancelled = step == kTimelineCancelled;
    // Pesanan online Baru yang belum dibayar berlabel status pembayarannya
    // ("Menunggu pembayaran"/"Pembayaran gagal"), termasuk langkah pertama
    // timeline-nya
    final payState = paymentStateOf(order);
    final unpaidOnline =
        order.status == ServerOrderStatus.baru &&
        !order.isCashOnDelivery &&
        payState != OrderPaymentState.paid;
    final unpaidProblem =
        unpaidOnline && payState != OrderPaymentState.waiting;
    final statusColor = cancelled || unpaidProblem
        ? _errorRed
        : unpaidOnline
        ? _pendingAmber
        : _primaryGreen;
    final steps = [orderTimelineFirstStep(order), ..._steps.skip(1)];
    // Belum dibayar: langkah pertama belum selesai, jadi tanpa centang hijau
    final _StepMark? pending = !unpaidOnline
        ? null
        : unpaidProblem
        ? (icon: Icons.error_outline_rounded, color: _errorRed)
        : (icon: Icons.hourglass_top_rounded, color: _pendingAmber);
    return _section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.kode,
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _chip(
                'Dikirim ke warung',
                background: const Color(0xFFDCFCE7),
                color: const Color(0xFF15803D),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            serverOrderStatusLabel(order),
            style: GoogleFonts.plusJakartaSans(
              color: statusColor,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Dibuat ${_formatCreatedAt(order.dibuatPada.toLocal())}',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 11.5,
            ),
          ),
          if (cancelled) ...[
            const SizedBox(height: 12),
            _banner(
              icon: refundReasonOf(order) != null
                  ? Icons.currency_exchange_rounded
                  : payState == OrderPaymentState.expired
                  ? Icons.timer_off_outlined
                  : Icons.cancel_outlined,
              text: _cancelledText(order),
              background: const Color(0xFFFEF2F2),
              border: const Color(0xFFFECACA),
              color: _errorRed,
            ),
          ] else ...[
            const SizedBox(height: 18),
            _statusTimeline(context, steps, step, pending: pending),
          ],
          if (order.isActive && AuthSession.instance.isAuthenticated) ...[
            const SizedBox(height: 10),
            Text(
              _lastUpdated == null
                  ? 'Status diperbarui otomatis setiap 10 detik.'
                  : 'Diperbarui otomatis · terakhir ${_formatClock(_lastUpdated!)}',
              style: GoogleFonts.plusJakartaSans(
                color: _textColorMuted,
                fontSize: 10.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _serverItemsSection(ServerOrder order) {
    return _section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            order.tokoNama,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          for (final line in order.items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 30,
                  child: Text(
                    '${line.qty}x',
                    style: GoogleFonts.plusJakartaSans(
                      color: _primaryGreen,
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    line.nama,
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorDark,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _formatCurrency(line.subtotal),
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorDark,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          const Divider(height: 18, color: _borderColor),
          _detailRow('Subtotal menu', _formatCurrency(order.total)),
          const SizedBox(height: 8),
          _detailRow('Ongkos kirim', _formatCurrency(order.ongkir)),
          const SizedBox(height: 8),
          _detailRow(
            'Total bayar',
            _formatCurrency(order.totalBayar),
            isBold: true,
          ),
          const Divider(height: 24, color: _borderColor),
          _detailRow('Alamat pengiriman', order.alamat ?? '-'),
          if (order.catatan != null) ...[
            const SizedBox(height: 10),
            _detailRow('Catatan', order.catatan!),
          ],
        ],
      ),
    );
  }

  // Alasan pembatalan untuk pembeli. Urutan kejadiannya sama dengan kartu
  // Pembayaran di bawahnya (lihat refundReasonOf).
  String _cancelledText(ServerOrder order) {
    final state = paymentStateOf(order);
    if (refundReasonOf(order) == RefundReason.setelahBatal) {
      // Pesanan dibatalkan dulu (mis. batas waktu habis), uangnya masuk
      // sesudahnya
      return 'Pesanan sudah dibatalkan saat pembayaranmu masuk, jadi tidak '
          'diteruskan ke warung. Dana akan dikembalikan oleh admin pasar.';
    }
    if (state == OrderPaymentState.paid) {
      // Sudah lunas, lalu dibatalkan (mis. oleh pengelola pasar)
      return 'Pesanan dibatalkan setelah pembayaranmu diterima. Dana akan '
          'dikembalikan oleh admin pasar.';
    }
    if (state == OrderPaymentState.expired) {
      return 'Batas waktu pembayaran habis, jadi pesanan dibatalkan otomatis '
          'dan tidak diteruskan ke warung.';
    }
    return 'Pesanan dibatalkan dan tidak diproses warung.';
  }

  Widget _serverPaymentSection(ServerOrder order) {
    final state = paymentStateOf(order);
    // Dibatalkan sebelum dibayar ("Tidak dibayar"/"Tidak ditagih"): abu-abu
    final (Color chipBackground, Color chipColor) = isCancelledUnpaid(order)
        ? (const Color(0xFFF3F4F6), const Color(0xFF374151))
        : switch (state) {
            OrderPaymentState.paid => (
              const Color(0xFFDCFCE7),
              const Color(0xFF15803D),
            ),
            OrderPaymentState.waiting => (
              const Color(0xFFFEF3C7),
              const Color(0xFFB45309),
            ),
            OrderPaymentState.cashOnDelivery => (
              const Color(0xFFF3F4F6),
              const Color(0xFF374151),
            ),
            OrderPaymentState.failed || OrderPaymentState.expired => (
              const Color(0xFFFEE2E2),
              _errorRed,
            ),
          };
    final payment = order.pembayaran;
    final loggedIn = AuthSession.instance.isAuthenticated;
    final now = DateTime.now();
    // Pembayaran online yang masih perlu diselesaikan (menunggu/gagal)
    final awaiting = isAwaitingOnlinePayment(order);
    final failed = state == OrderPaymentState.failed;
    // Tombol bayar mengikuti bisaDibayar dari server (kecuali sisa waktunya
    // kurang dari 2 menit dan perlu halaman pembayaran baru, atau hitung
    // mundurnya sudah nol)
    final payable = loggedIn && canStartPayment(order, now: now);
    // Hitung mundur memakai batas versi jam perangkat (dari sisaDetik server)
    final deadline = payment?.countdownDeadline;
    // Hitung mundur sudah nol dan pembayaran tidak bisa dibuka lagi
    final deadlineOver = isPaymentDeadlineOver(order, now: now);
    // Sisa waktu kurang dari 2 menit: server tidak lagi membuat halaman
    // pembayaran baru, jadi pesanan menunggu dibatalkan otomatis
    final lastCall =
        awaiting && !deadlineOver && isTooLateForNewPayment(order, now: now);
    final paidWith = paymentTypeLabel(payment?.jenisBayar);
    final paidAt = payment?.dibayarPada;
    final refundReason = refundReasonOf(order);
    // Catatan yang mengajak membayar lagi (galat membuka halaman pembayaran,
    // "Kamu bisa bayar ulang") tidak berlaku lagi begitu tombol bayar hilang
    final paymentNote = _paymentNoteInvitesRetry && !payable
        ? null
        : _paymentNote;

    return _section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pembayaran',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          _detailRow('Metode', paymentMethodLabel(order.metode)),
          if (paidWith != null) ...[
            const SizedBox(height: 10),
            _detailRow(
              state == OrderPaymentState.paid
                  ? 'Dibayar lewat'
                  : 'Jenis pembayaran',
              paidWith,
            ),
          ],
          if (state == OrderPaymentState.paid && paidAt != null) ...[
            const SizedBox(height: 10),
            _detailRow('Dibayar pada', _formatCreatedAt(paidAt.toLocal())),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Status',
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorMuted,
                    fontSize: 11.5,
                  ),
                ),
              ),
              _chip(
                paymentStatusLabel(order),
                background: chipBackground,
                color: chipColor,
              ),
            ],
          ),
          if (awaiting && deadline != null) ...[
            const SizedBox(height: 12),
            PaymentCountdown(
              deadline: deadline,
              shownDeadline: payment?.kedaluwarsaPada,
              // Tanpa "Bayar dalam" saat pesanan tidak bisa dibayar lagi
              payable: !lastCall && !deadlineOver,
              onExpired: _handleDeadlineReached,
            ),
          ],
          if (refundReason != null) ...[
            const SizedBox(height: 12),
            _banner(
              icon: Icons.currency_exchange_rounded,
              // Pembayaran ganda: pesanan tetap lunas dan diproses seperti biasa
              text: refundReason == RefundReason.pembayaranGanda
                  ? 'Terdeteksi pembayaran ganda. Kelebihan dana akan '
                        'dikembalikan oleh admin pasar.'
                  : 'Menunggu pengembalian dana: pembayaranmu masuk setelah '
                        'pesanan dibatalkan, jadi admin pasar akan '
                        'mengembalikannya. Hubungi pengelola pasar bila perlu '
                        'bantuan.',
              background: const Color(0xFFFFFBEB),
              border: const Color(0xFFFDE68A),
              color: const Color(0xFF92400E),
            ),
          ] else if (awaiting && deadlineOver) ...[
            const SizedBox(height: 12),
            _banner(
              icon: Icons.timer_off_outlined,
              text:
                  'Batas waktu pembayaran habis. Pesanan akan dibatalkan '
                  'otomatis dalam beberapa saat.',
              background: const Color(0xFFFEF2F2),
              border: const Color(0xFFFECACA),
              color: _errorRed,
            ),
          ] else if (lastCall) ...[
            const SizedBox(height: 12),
            _banner(
              icon: Icons.timer_outlined,
              text:
                  'Batas waktu pembayaran hampir habis, jadi pesanan ini '
                  'tidak bisa dibayar lagi. Pesanan akan dibatalkan otomatis '
                  'saat batas waktu habis.',
              background: const Color(0xFFFEF2F2),
              border: const Color(0xFFFECACA),
              color: _errorRed,
            ),
          ] else if (failed && awaiting) ...[
            const SizedBox(height: 12),
            _banner(
              icon: Icons.error_outline_rounded,
              text: payable
                  ? 'Pembayaran sebelumnya tidak berhasil. Tekan "Bayar ulang" '
                        'untuk membuka halaman pembayaran baru sebelum batas '
                        'waktu habis.'
                  : 'Pembayaran tidak berhasil. Hubungi warung atau pengelola '
                        'pasar bila kamu sudah membayar.',
              background: const Color(0xFFFEF2F2),
              border: const Color(0xFFFECACA),
              color: _errorRed,
            ),
          ],
          if (awaiting && payable) ...[
            const SizedBox(height: 14),
            PressableScale(
              pressedScale: 0.98,
              enabled: !_openingPayment && !_cancelling,
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  // Nonaktif juga selama pembatalan pesanan sedang dikirim
                  onPressed: _openingPayment || _cancelling
                      ? null
                      : () => _onPayPressed(order),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryGreen,
                    disabledBackgroundColor: _primaryGreen.withValues(
                      alpha: 0.75,
                    ),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: _openingPayment
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.payment_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                  label: Text(
                    failed ? 'Bayar ulang' : 'Bayar sekarang',
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (awaiting && !failed && loggedIn) ...[
            const SizedBox(height: 6),
            Center(
              child: TextButton.icon(
                onPressed: _refreshing ? null : () => _checkPayment(order),
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 16,
                  color: _primaryGreen,
                ),
                label: Text(
                  'Cek status pembayaran',
                  style: GoogleFonts.plusJakartaSans(
                    color: _primaryGreen,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
          if (paymentNote != null) ...[
            const SizedBox(height: 4),
            Text(
              paymentNote,
              style: GoogleFonts.plusJakartaSans(
                color: _textColorMuted,
                fontSize: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Hitung mundur di perangkat mencapai nol: server diminta mengecek SEKALI
  // per batas waktu (pesanannya dibatalkan otomatis di sana bila memang sudah
  // lewat), kPaymentExpiryCheckDelay (2 detik) kemudian agar permintaannya
  // tiba setelah batas menurut server (sisaDetik dibulatkan ke bawah). Bila
  // pesanannya belum dibatalkan, pembaruan 10 detik biasa yang menyusul.
  // Tombol bayar sudah hilang saat nol (canStartPayment).
  void _handleDeadlineReached() {
    if (!mounted) return;
    setState(() {});
    final deadline = _latestServerOrder?.pembayaran?.kedaluwarsaPada;
    if (_expiryChecked && _expiryCheckedFor == deadline) return;
    _expiryChecked = true;
    _expiryCheckedFor = deadline;
    final inFlight = _refreshInFlight;
    if (inFlight != null) {
      // Pembaruan yang sedang berjalan bisa saja dikirim sebelum batas
      // server: pengecekannya menyusul 2 detik setelah pembaruan itu selesai
      // (tidak dijadwalkan lagi bila pesanannya sudah tidak berjalan)
      unawaited(
        inFlight.whenComplete(
          () => _schedulePoll(delay: kPaymentExpiryCheckDelay),
        ),
      );
      return;
    }
    // Lewat jalur pembaruan otomatis: dilewati selama tertutup halaman lain
    // (dikirim saat tampil lagi) dan menunggu jeda 429 bila ada
    _schedulePoll(delay: kPaymentExpiryCheckDelay);
  }

  Future<void> _checkPayment(ServerOrder order) async {
    setState(() => _paymentNote = null);
    // Galat (termasuk 429) tampil sebagai pesan server di bagian atas
    await _refresh(showProgress: true, syncPayment: true);
    if (!mounted || _refreshError != null) return;
    final latest = _latestServerOrder ?? order;
    // Layanan pembayaran sedang bermasalah: sampaikan pesannya
    final syncError = _syncError;
    setState(() {
      _paymentNote = syncError ?? _paymentCheckMessage(latest);
      _paymentNoteInvitesRetry = syncError == null && canRetryPayment(latest);
    });
  }

  String _paymentCheckMessage(ServerOrder order) {
    if (order.isCancelled) return 'Pesanan ini sudah dibatalkan.';
    return switch (paymentStateOf(order)) {
      OrderPaymentState.paid => 'Pembayaran sudah diterima. Terima kasih!',
      // Ajakan bayar ulang hanya selama server masih mengizinkannya
      OrderPaymentState.failed =>
        canRetryPayment(order)
            ? 'Pembayaran gagal atau dibatalkan. Kamu bisa bayar ulang.'
            : 'Pembayaran gagal atau dibatalkan.',
      OrderPaymentState.expired => 'Batas waktu pembayaran sudah habis.',
      _ =>
        'Pembayaran belum diterima. Bila sudah membayar, tunggu sebentar; '
            'status diperbarui otomatis.',
    };
  }

  // "Bayar sekarang" / "Bayar ulang". Di web tab pembayaran dibuka SEKARANG,
  // masih di dalam ketukan tombol (sebelum await), agar tidak diblokir browser.
  // Tidak dibuka selama pembatalan pesanan sedang dikirim.
  void _onPayPressed(ServerOrder order) {
    if (_openingPayment || _cancelling) return;
    final window = PaymentWindow.open();
    unawaited(_payNow(order, window));
  }

  Future<void> _payNow(ServerOrder order, PaymentWindow window) async {
    setState(() {
      _openingPayment = true;
      _paymentNote = null;
    });
    String? note;
    // Galat membuka halaman pembayaran mengajak mencoba lagi; alasan 409 dari
    // server (sudah dibayar, batas waktu hampir/sudah habis) tidak
    var invitesRetry = true;
    try {
      // Tautan selalu diminta ke server: sesi lama dipakai ulang bila masih
      // berlaku, atau dibuat baru setelah pembayaran gagal
      final session = await OrderManager.instance.startPayment(order.kode);
      if (await window.navigate(session.redirectUrl)) {
        invitesRetry = false;
        note =
            'Halaman pembayaran sudah dibuka. Setelah membayar, kembali ke '
            'sini; status diperbarui otomatis.';
      } else {
        window.close();
        note = kIsWeb
            ? 'Browser memblokir tab pembayaran. Izinkan pop-up untuk situs '
                  'ini, lalu coba lagi.'
            : 'Halaman pembayaran tidak bisa dibuka di perangkat ini.';
      }
    } on ApiException catch (error) {
      window.close();
      note = error.message;
      // 409: sudah dibayar/dibatalkan/batas waktu habis -> status terbaru
      if (error.statusCode == 409) {
        invitesRetry = false;
        unawaited(_refresh());
      }
    } catch (error) {
      window.close();
      debugPrint('OrderDetailPage: gagal membuka pembayaran: $error');
      note = 'Halaman pembayaran belum bisa dibuka. Coba lagi.';
    }
    if (!mounted) return;
    setState(() {
      _openingPayment = false;
      _paymentNote = note;
      _paymentNoteInvitesRetry = invitesRetry;
    });
  }

  // Kartu kurir GoSend/GrabExpress -------------------------------------------

  Widget _courierCard(CourierInfo courier) {
    final stepIndex = courierStepIndex(courier.tahap);
    final failed = stepIndex < 0;
    final driver = courier.driver;
    final brandColor = courier.isGrab ? _grabTeal : _gojekGreen;

    return _section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: brandColor,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  courier.isGrab ? 'GR' : 'GO',
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      courier.namaLayanan,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      courier.statusLabel,
                      style: GoogleFonts.plusJakartaSans(
                        color: failed ? _errorRed : brandColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (courier.simulasi)
                _chip(
                  'Simulasi',
                  background: const Color(0xFFFEF3C7),
                  color: const Color(0xFFB45309),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _courierSteps(stepIndex),
          if (failed) ...[
            const SizedBox(height: 10),
            Text(
              'Pengiriman kurir tidak berlanjut. Warung dapat memanggil kurir lagi.',
              style: GoogleFonts.plusJakartaSans(
                color: _errorRed,
                fontSize: 11.5,
              ),
            ),
          ],
          if (driver != null) ...[
            const Divider(height: 26, color: _borderColor),
            _driverRow(driver),
          ],
          if (courier.nomorResi != null) ...[
            const SizedBox(height: 12),
            _detailRow('No. resi', courier.nomorResi!),
          ],
          if (courier.linkLacak != null) ...[
            const SizedBox(height: 12),
            PressableScale(
              pressedScale: 0.98,
              child: SizedBox(
                width: double.infinity,
                height: 42,
                child: OutlinedButton.icon(
                  onPressed: () => _openTracking(courier.linkLacak!),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: _borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(
                    Icons.map_outlined,
                    size: 18,
                    color: _primaryGreen,
                  ),
                  label: Text(
                    'Lacak di peta',
                    style: GoogleFonts.plusJakartaSans(
                      color: _primaryGreen,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 4 langkah mini: Mencari kurir, Menjemput di lapak, Mengantar, Terkirim
  Widget _courierSteps(int current) {
    const labels = ['Mencari kurir', 'Menjemput di lapak', 'Mengantar', 'Terkirim'];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(labels.length, (index) {
        final done = current >= 0 && index <= current;
        final isCurrent = index == current;
        final lineIn = current >= 0 && index <= current;
        final lineOut = current >= 0 && index < current;
        final dotSize = isCurrent ? 14.0 : 11.0;
        return Expanded(
          child: Column(
            children: [
              SizedBox(
                height: 14,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 2,
                        color: index == 0
                            ? Colors.transparent
                            : (lineIn ? _primaryGreen : _lineGrey),
                      ),
                    ),
                    AnimatedContainer(
                      duration: AppMotion.medium,
                      curve: AppMotion.move,
                      width: dotSize,
                      height: dotSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done ? _primaryGreen : Colors.white,
                        border: Border.all(
                          color: done ? _primaryGreen : const Color(0xFFD1D5DB),
                          width: 2,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 2,
                        color: index == labels.length - 1
                            ? Colors.transparent
                            : (lineOut ? _primaryGreen : _lineGrey),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                labels[index],
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: done ? _textColorDark : _textColorMuted,
                  fontSize: 10,
                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _driverRow(CourierDriver driver) {
    final photo = driver.foto;
    final phone = driver.telepon;
    final placeholder = Container(
      color: const Color(0xFFF3F4F6),
      alignment: Alignment.center,
      child: const Icon(Icons.person_rounded, color: _textColorMuted),
    );
    return Row(
      children: [
        ClipOval(
          child: SizedBox(
            width: 42,
            height: 42,
            child: photo == null
                ? placeholder
                : Image.network(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => placeholder,
                  ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                driver.nama ?? 'Driver',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (driver.plat != null)
                Text(
                  driver.plat!,
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
        if (phone != null)
          PressableScale(
            pressedScale: 0.94,
            child: OutlinedButton.icon(
              onPressed: () => _callDriver(phone),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: _accentOrange),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              icon: const Icon(Icons.call_rounded, size: 16, color: _accentOrange),
              label: Text(
                'Telepon',
                style: GoogleFonts.plusJakartaSans(
                  color: _accentOrange,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _callDriver(String phone) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ExternalLinkService.call(phone);
    if (!ok) {
      messenger.showSnackBar(
        SnackBar(content: Text('Tidak bisa menelepon. Nomor driver: $phone')),
      );
    }
  }

  Future<void> _openTracking(String url) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ExternalLinkService.openWebLink(url);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tautan lacak kurir tidak bisa dibuka.')),
      );
    }
  }

  // Bagian bersama ------------------------------------------------------------

  Widget _chip(String text, {required Color background, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _banner({
    required IconData icon,
    required String text,
    required Color background,
    required Color border,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.plusJakartaSans(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Garis status pesanan (Menunggu toko -> ... -> Selesai).
  //
  // Saat halaman dibuka, garis hijau mengalir turun dari langkah pertama sampai
  // status sekarang, dan tiap centang meletup kecil begitu garisnya tiba. Nilai
  // awal tween hanya dipakai pada tampilan pertama, jadi bila status berubah
  // kemudian hanya bagian barunya yang terisi. Setelah animasi selesai,
  // tampilannya sama persis dengan tampilan tanpa animasi.
  //
  // [pending]: langkah aktif belum selesai (mis. pesanan online yang belum
  // dibayar): digambar dengan ikon dan warna itu, bukan centang hijau, dan
  // garis di bawahnya tetap abu-abu.
  Widget _statusTimeline(
    BuildContext context,
    List<String> steps,
    int currentStep, {
    _StepMark? pending,
  }) {
    final reduced = AppMotion.reduced(context);
    final lastStep = steps.length - 1;
    // Ujung garis hijau: garis di bawah langkah aktif ikut hijau (menuju
    // langkah berikutnya), kecuali bila sudah di langkah terakhir atau
    // langkah aktifnya belum selesai.
    final lineEnd = currentStep < lastStep && pending == null
        ? currentStep + 1
        : currentStep.clamp(0, lastStep);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: lineEnd.toDouble()),
      // Sekitar 350 ms per langkah yang dilewati garis
      duration: reduced
          ? Duration.zero
          : Duration(milliseconds: (350 * lineEnd).clamp(400, 1400)),
      curve: AppMotion.move,
      builder: (context, progress, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(steps.length, (index) {
            // Langkah aktif yang belum selesai: penandanya sendiri
            final mark = index == currentStep ? pending : null;
            // Langkah tampil selesai begitu garis hijau sampai di sana
            final isComplete =
                mark == null && index <= currentStep && progress >= index;
            final isLast = index == lastStep;
            // Bagian garis di bawah langkah ini yang sudah terisi (0..1)
            final lineFill = index <= currentStep
                ? (progress - index).clamp(0.0, 1.0)
                : 0.0;
            final icon = mark != null
                ? Icon(mark.icon, color: mark.color, size: 20)
                : Icon(
                    isComplete
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: isComplete ? _primaryGreen : const Color(0xFFD1D5DB),
                    size: 20,
                  );
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      // Centang meletup kecil saat pertama tampil
                      if (isComplete)
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0.6, end: 1),
                          duration: reduced ? Duration.zero : AppMotion.fast,
                          curve: AppMotion.pop,
                          builder: (context, scale, child) =>
                              Transform.scale(scale: scale, child: child),
                          child: icon,
                        )
                      else
                        icon,
                      // Garis penghubung: bagian hijau tumbuh dari atas,
                      // sisanya tetap abu-abu
                      if (!isLast)
                        Container(
                          width: 2,
                          height: 24,
                          color: lineFill >= 1
                              ? _primaryGreen
                              : const Color(0xFFE5E7EB),
                          alignment: Alignment.topCenter,
                          child: lineFill > 0 && lineFill < 1
                              ? Container(
                                  width: 2,
                                  height: 24 * lineFill,
                                  color: _primaryGreen,
                                )
                              : null,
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
                      color:
                          mark?.color ??
                          (isComplete ? _textColorDark : _textColorMuted),
                      fontSize: 12.5,
                      fontWeight:
                          mark != null || (isComplete && index == currentStep)
                          ? FontWeight.bold
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            );
          }),
        );
      },
    );
  }

  Widget _reviewSection(BuildContext context, OrderItemModel currentOrder) {
    return AnimatedBuilder(
      animation: ReviewManager.instance,
      builder: (context, _) {
        // Pesanan backend memakai kode server (mis. ORD-1001) sebagai kunci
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
              PressableScale(
                pressedScale: 0.96,
                child: OutlinedButton.icon(
                  onPressed: () => _showReviewDialog(context, currentOrder),
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: Text(
                    review == null ? 'Tulis ulasan' : 'Ubah ulasan',
                  ),
                ),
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
