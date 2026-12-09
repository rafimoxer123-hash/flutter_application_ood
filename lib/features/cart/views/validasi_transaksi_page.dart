import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/core/services/order_api_service.dart';
import 'package:flutter_application_ood/features/cart/models/order_item.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:flutter_application_ood/features/cart/views/order_detail_page.dart';
import 'package:flutter_application_ood/features/cart/views/payment_instruction_dialog.dart';
import 'package:flutter_application_ood/features/cart/views/payment_widgets.dart';
import 'package:flutter_application_ood/features/cart/views/shopping_cart_page.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/cart_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/order_manager.dart';
import 'package:flutter_application_ood/features/home/views/home_page.dart';
import 'package:flutter_application_ood/features/home/views/notifikasi_page.dart';
import 'package:flutter_application_ood/features/home/views/main_tab_controller.dart';
import 'package:flutter_application_ood/features/auth/views/akun_page.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/app_route_observer.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';

class ValidasiTransaksiPage extends StatefulWidget {
  final String? orderNumber;
  final String? estimatedTime;
  final String? deliveryAddress;
  final int? totalPayment;
  final String? paymentMethod;

  /// Kode pesanan backend (mis. "ORD-1001"). Bila diisi, halaman menampilkan
  /// pesanan sungguhan yang sudah dikirim ke warung (data dari server), dan
  /// kolom demo di atas diabaikan.
  final String? serverOrderCode;

  /// Pesan bila instruksi pembayaran gagal dibuat (pesanan tetap tersimpan).
  final String? paymentError;

  /// true bila dialog pembayaran Midtrans sudah sempat dibuka saat checkout.
  final bool paymentWindowOpened;

  const ValidasiTransaksiPage({
    super.key,
    this.orderNumber,
    this.estimatedTime = '25–35 menit',
    this.deliveryAddress,
    this.totalPayment,
    this.paymentMethod,
    this.serverOrderCode,
    this.paymentError,
    this.paymentWindowOpened = false,
  });

  @override
  State<ValidasiTransaksiPage> createState() => _ValidasiTransaksiPageState();
}

/// Tampilan halaman untuk pesanan backend, sesuai status pesanan dan
/// pembayarannya.
enum _ServerView {
  /// Bayar di tempat, belum dibatalkan
  cod,

  /// Pembayaran online menunggu
  waiting,

  /// Pembayaran online gagal (masih bisa dibayar ulang selama batas waktu)
  failed,

  /// Lunas
  paid,

  /// Dibatalkan, termasuk karena batas waktu pembayaran habis
  cancelled,
}

class _ValidasiTransaksiPageState extends State<ValidasiTransaksiPage>
    with RouteAware {
  // Skema warna konsisten Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _bodyBackground = Color(0xFFF9F8F3);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE5E2D9);
  static const Color _footerBgColor = Color(0xFF0F261C);
  static const Color _accentOrange = Color(0xFFDE8A36);
  static const Color _errorRed = Color(0xFFB91C1C);

  late final String _resolvedOrderNumber;
  late final String _resolvedEstimatedTime;
  late final String _resolvedDeliveryAddress;
  late final String _resolvedPaymentMethod;
  late final int _resolvedTotalPayment;
  late final bool _hasValidOrder;

  @override
  void initState() {
    super.initState();
    final serverCode = widget.serverOrderCode;
    if (serverCode != null) {
      _initServerOrder(serverCode);
      return;
    }
    final cart = CartManager.instance;
    final totalPayment = widget.totalPayment != null && widget.totalPayment! > 0
        ? widget.totalPayment!
        : cart.grandTotal;

    _resolvedOrderNumber =
        widget.orderNumber ?? '#OOD-${DateTime.now().millisecondsSinceEpoch}';
    _resolvedEstimatedTime = widget.estimatedTime ?? '25–35 menit';
    _resolvedDeliveryAddress =
        widget.deliveryAddress ?? UserProfileManager.instance.address;
    _resolvedPaymentMethod = widget.paymentMethod ?? 'Belum dipilih';
    _resolvedTotalPayment = totalPayment;

    final orderNumber = widget.orderNumber;
    final alreadyRecorded =
        orderNumber != null &&
        OrderManager.instance.findOrder(orderNumber) != null;

    _hasValidOrder =
        alreadyRecorded ||
        (!cart.isEmpty && !cart.hasMultipleWarungs && totalPayment > 0);

    if (_hasValidOrder && !alreadyRecorded) {
      final itemsSummary =
          '${cart.totalItems} menu: ${cart.items.map((item) => '${item.quantity}x ${item.name}').join(', ')}';
      OrderManager.instance.addOrder(
        orderId: _resolvedOrderNumber,
        warungName: cart.items.first.warungName,
        itemsSummary: itemsSummary,
        totalPayment: totalPayment,
        estimatedTime: _resolvedEstimatedTime,
        deliveryAddress: _resolvedDeliveryAddress,
        paymentMethod: _resolvedPaymentMethod,
      );
      cart.clearCart();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.serverOrderCode == null) return;
    final route = ModalRoute.of(context);
    _route = route;
    if (route is PageRoute<dynamic>) appRouteObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    if (widget.serverOrderCode != null) _disposeServerOrder();
    super.dispose();
  }

  String get _orderNumber => _resolvedOrderNumber;
  String get _estimatedTime => _resolvedEstimatedTime;
  String get _deliveryAddress => _resolvedDeliveryAddress;
  String get _paymentMethod => _resolvedPaymentMethod;
  int get _totalPayment => _resolvedTotalPayment;

  Map<String, dynamic> get _rememberArgs => {
    'orderNumber': _resolvedOrderNumber,
    'estimatedTime': _resolvedEstimatedTime,
    'deliveryAddress': _resolvedDeliveryAddress,
    'totalPayment': _resolvedTotalPayment,
    'paymentMethod': _resolvedPaymentMethod,
  };

  // Format mata uang Rupiah tanpa spasi (Rp38.000)
  String _formatCurrency(int amount) {
    final formatted = amount.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp$formatted';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.serverOrderCode != null) return _buildServerPage(context);
    if (!_hasValidOrder) {
      return RememberPage(
        name: PageNames.validasiTransaksi,
        args: _rememberArgs,
        child: Scaffold(
          backgroundColor: _bodyBackground,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.receipt_long_outlined,
                      color: _textColorMuted,
                      size: 44,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Data transaksi tidak tersedia',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Pesanan belum dapat dikonfirmasi karena keranjang kosong, mencampur warung, atau total belum valid.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 18),
                    PressableScale(
                      pressedScale: 0.96,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Kembali'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return RememberPage(
      name: PageNames.validasiTransaksi,
      args: _rememberArgs,
      child: Scaffold(
        backgroundColor: _bodyBackground,
        body: SafeArea(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopBar(context),
                const SizedBox(height: 24),
                const Center(
                  child: SuccessCheck(size: 66, color: _primaryGreen),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      FadeSlideIn(
                        delay: _revealDelay(0),
                        child: Text(
                          'Pesanan simulasi dibuat',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            color: _textColorDark,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FadeSlideIn(
                        delay: _revealDelay(1),
                        child: Text(
                          'Data hanya tersimpan di perangkat. Backend belum tersambung, jadi warung belum menerima pesanan ini.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF4B5563),
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      FadeSlideIn(
                        delay: _revealDelay(2),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFED7AA)),
                          ),
                          child: Text(
                            OrderManager.instance.usesServer
                                ? 'Mode demo: menu contoh tidak dikirim ke warung. Pesanan demo hanya tersimpan di perangkat dan tidak tampil di daftar pesanan akunmu.'
                                : 'Mode demo: status pesanan, estimasi, dan pembayaran belum diverifikasi oleh server.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              color: const Color(0xFF9A3412),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: FadeSlideIn(
                    delay: _revealDelay(3),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow(
                            label: 'Nomor pesanan',
                            value: _orderNumber,
                            isBold: true,
                          ),
                          _buildDashedLine(revealStep: 4),
                          _buildDetailRow(
                            label: 'Estimasi tiba',
                            value: _estimatedTime,
                            isBold: true,
                            revealStep: 4,
                          ),
                          _buildDashedLine(revealStep: 5),
                          _buildDetailRow(
                            label: 'Alamat',
                            value: _deliveryAddress,
                            isBold: true,
                            revealStep: 5,
                          ),
                          _buildDashedLine(revealStep: 6),
                          _buildDetailRow(
                            label: 'Metode pembayaran',
                            value: _paymentMethod,
                            isBold: true,
                            revealStep: 6,
                          ),
                          _buildDashedLine(revealStep: 7),
                          _buildDetailRow(
                            label: 'Total bayar',
                            value: _formatCurrency(_totalPayment),
                            isBold: true,
                            revealStep: 7,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: FadeSlideIn(
                    delay: _revealDelay(8),
                    child: PressableScale(
                      pressedScale: 0.98,
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () {
                            MainTabController.switchTab(0);
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const HomePage(initialIndex: 0),
                              ),
                              (route) => false,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryGreen,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            'Kembali ke Beranda',
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 36),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildFooter(),
      ),
    );
  }

  Widget _buildFooter() => Container(
    width: double.infinity,
    color: _footerBgColor,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '© Pasar Oro-Oro Dowo',
          style: GoogleFonts.plusJakartaSans(
            color: Colors.white60,
            fontSize: 11,
          ),
        ),
        Text(
          'Malang',
          style: GoogleFonts.plusJakartaSans(
            color: Colors.white60,
            fontSize: 11,
          ),
        ),
      ],
    ),
  );

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _primaryGreen,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Transform.rotate(
                    angle: -0.2,
                    child: const Icon(
                      Icons.eco_rounded,
                      color: Color(0xFF86EFAC),
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Pasar Oro-Oro Dowo',
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorDark,
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            children: [
              _buildTopCircleButton(
                icon: Icons.notifications_active_outlined,
                iconColor: const Color(0xFFD97706),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const NotifikasiPage(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              _buildTopCircleButton(
                icon: Icons.shopping_basket_outlined,
                iconColor: const Color(0xFF78716C),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ShoppingCartPage(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              _buildTopCircleButton(
                icon: Icons.person_outline_rounded,
                iconColor: const Color(0xFF2563EB),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const AkunPage()),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _goHome() {
    MainTabController.switchTab(0);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const HomePage(initialIndex: 0)),
      (route) => false,
    );
  }

  // ===========================================================================
  // PESANAN BACKEND (dikirim ke warung)
  // ===========================================================================

  String? _serverPaymentError;
  String? _serverLoadError;
  bool _serverLoading = false;
  bool _checkingPayment = false;
  bool _openingPayment = false;
  bool _cancelling = false;

  bool _paymentWindowOpened = false;
  String? _paymentCheckNote;

  Timer? _pollTimer;
  bool _pollStopped = false;
  DateTime _fastPollSince = DateTime.now();
  Future<ServerOrder>? _syncFuture;
  DateTime? _lastCheckedAt;
  AppLifecycleListener? _lifecycleListener;
  ModalRoute<dynamic>? _route;
  bool _missedWhileHidden = false;

  bool _expiryChecked = false;
  DateTime? _expiryCheckedFor;
  bool _expiryCheckPending = false;

  _ServerView? _lastView;

  ServerOrder? get _serverOrder =>
      OrderManager.instance.findServerOrder(widget.serverOrderCode!);

  void _initServerOrder(String kode) {
    _serverPaymentError = widget.paymentError;
    _paymentWindowOpened = widget.paymentWindowOpened;
    _fastPollSince = DateTime.now();
    OrderManager.instance.addListener(_handleOrdersChanged);
    _lifecycleListener = AppLifecycleListener(onResume: _handleAppResumed);
    final order = OrderManager.instance.findServerOrder(kode);
    if (order == null) {
      _serverLoading = true;
      unawaited(_fetchServerOrder());
    } else {
      _lastView = _viewOf(order);
      _schedulePoll();
    }
  }

  void _disposeServerOrder() {
    appRouteObserver.unsubscribe(this);
    OrderManager.instance.removeListener(_handleOrdersChanged);
    _lifecycleListener?.dispose();
    _lifecycleListener = null;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _retryLoadServerOrder() {
    setState(() {
      _serverLoading = true;
      _serverLoadError = null;
    });
    unawaited(_fetchServerOrder());
  }

  Future<void> _fetchServerOrder() async {
    try {
      await OrderManager.instance.refreshOne(widget.serverOrderCode!);
      _setStateIfMounted(() => _serverLoading = false);
    } on ApiException catch (error) {
      _setStateIfMounted(() {
        _serverLoading = false;
        _serverLoadError = error.message;
      });
    } catch (error) {
      debugPrint('ValidasiTransaksiPage: gagal memuat pesanan: $error');
      _setStateIfMounted(() {
        _serverLoading = false;
        _serverLoadError = 'Pesanan belum bisa dimuat. Coba lagi.';
      });
    }
  }

  Future<bool> _refreshQuietly() async {
    try {
      await OrderManager.instance.refreshOne(widget.serverOrderCode!);
      return true;
    } catch (error) {
      debugPrint('ValidasiTransaksiPage: gagal memuat ulang pesanan: $error');
      return false;
    }
  }

  bool get _isRouteCurrent => _route?.isCurrent ?? true;

  @override
  void didPopNext() {
    if (!_missedWhileHidden) return;
    _missedWhileHidden = false;
    _schedulePoll(immediate: true);
  }

  void _setStateIfMounted(VoidCallback update) {
    if (mounted) setState(update);
  }

  void _handleOrdersChanged() {
    if (!mounted) return;
    final order = _serverOrder;
    if (order == null) return;
    final view = _viewOf(order);
    if (_lastView != null && view != _lastView) {
      _paymentCheckNote = null;
      _serverPaymentError = null;
    }
    _lastView = view;
    if (_pollTimer == null && _syncFuture == null) _schedulePoll();
  }

  void _handleAppResumed() => _schedulePoll(immediate: true);

  void _handleDeadlineReached() {
    if (!mounted) return;
    setState(() {});
    final order = _serverOrder;
    if (order == null) return;
    final deadline = order.pembayaran?.kedaluwarsaPada;
    if (_expiryChecked && _expiryCheckedFor == deadline) {
      if (_pollTimer == null && _syncFuture == null) _schedulePoll();
      return;
    }
    _expiryChecked = true;
    _expiryCheckedFor = deadline;
    _expiryCheckPending = true;
    _schedulePoll(delay: kPaymentExpiryCheckDelay);
  }

  bool _needsAutoCheck(ServerOrder order) =>
      shouldPollPayment(order) ||
      _expiryCheckPending ||
      isAwaitingAutoCancel(order);

  void _schedulePoll({bool immediate = false, Duration? delay}) {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (!mounted || _pollStopped || !AuthSession.instance.isAuthenticated) {
      return;
    }
    final order = _serverOrder;
    if (order == null || !_needsAutoCheck(order)) return;
    final wait =
        delay ??
        (immediate
            ? Duration.zero
            : paymentPollInterval(DateTime.now().difference(_fastPollSince)));
    _pollTimer = Timer(
      nextPollDelay(
        wait,
        rateLimitedUntil: OrderManager.instance.statusRateLimitedUntil,
      ),
      () => unawaited(_pollTick()),
    );
  }

  Future<void> _pollTick() async {
    _pollTimer = null;
    final order = mounted && !_pollStopped ? _serverOrder : null;
    if (order == null || !_needsAutoCheck(order)) return;
    if (!_isRouteCurrent) {
      _missedWhileHidden = true;
      _schedulePoll();
      return;
    }
    _missedWhileHidden = false;
    final polling = shouldPollPayment(order);
    final expiryCheck = _expiryCheckPending;
    _expiryCheckPending = false;
    var answered = false;
    try {
      if (polling) {
        await _syncPayment();
      } else {
        await OrderManager.instance.refreshOne(widget.serverOrderCode!);
      }
      answered = true;
    } on ApiException catch (error) {
      if (error.statusCode == 429) {
        // OrderManager sudah mencatat jeda 60 detik
      } else if (error.statusCode == 401 || error.statusCode == 404) {
        _pollStopped = true;
      } else if (polling &&
          (error.statusCode == 502 || error.statusCode == 503)) {
        answered = await _refreshQuietly();
      }
    } catch (error) {
      debugPrint('ValidasiTransaksiPage: gagal cek pembayaran: $error');
    }
    if (expiryCheck && !answered && !_pollStopped) _expiryCheckPending = true;
    if (mounted && _pollTimer == null) _schedulePoll();
  }

  Future<ServerOrder> _syncPayment() {
    final pending = _syncFuture;
    if (pending != null) return pending;
    late final Future<ServerOrder> sync;
    sync = OrderManager.instance
        .syncPayment(widget.serverOrderCode!)
        .then((order) {
          _lastCheckedAt = DateTime.now();
          return order;
        })
        .whenComplete(() {
          if (identical(_syncFuture, sync)) _syncFuture = null;
        });
    _syncFuture = sync;
    return sync;
  }

  // "Bayar sekarang" / "Bayar ulang": meminta data Midtrans Core API
  // (QRIS / GoPay / Virtual Account) lalu menampilkannya langsung di dialog.
  void _onPayPressed(ServerOrder order) {
    if (_openingPayment || _cancelling) return;
    unawaited(_payNow(order));
  }

  Future<void> _payNow(ServerOrder order) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _openingPayment = true;
      _serverPaymentError = null;
      _paymentCheckNote = null;
    });
    String? failure;
    try {
      final session = await OrderApiService.instance.startMidtransCorePayment(
        order.kode,
        fallbackMetode: order.metode,
        fallbackAmount: order.totalBayar,
      );

      if (session.pesanan != null) {
        OrderManager.instance.upsertServerOrder(session.pesanan!);
      }

      if (!mounted) return;
      setState(() {
        _openingPayment = false;
        _paymentWindowOpened = true;
        _fastPollSince = DateTime.now();
      });

      final paidOrder = await PaymentInstructionDialog.show(
        context,
        session: session,
      );

      if (paidOrder != null) {
        OrderManager.instance.upsertServerOrder(paidOrder);
      }

      if (mounted) {
        _schedulePoll();
      }
      return;
    } on ApiException catch (error) {
      if (error.statusCode == 409) {
        messenger.showSnackBar(
          SnackBar(content: Text(error.message), backgroundColor: _errorRed),
        );
        unawaited(_refreshQuietly());
      } else {
        failure = error.message;
        if (error.statusCode == 0 || error.statusCode >= 500) {
          unawaited(_refreshQuietly());
        }
      }
    } catch (error) {
      debugPrint(
        'ValidasiTransaksiPage: gagal membuka pembayaran Core API: $error',
      );
      failure = 'Instruksi pembayaran belum bisa dimuat. Coba lagi.';
    }
    _setStateIfMounted(() {
      _openingPayment = false;
      _serverPaymentError = failure;
    });
  }

  Future<void> _checkPayment() async {
    if (_checkingPayment) return;
    setState(() {
      _checkingPayment = true;
      _paymentCheckNote = null;
    });
    String note;
    try {
      note = _paymentCheckMessage(await _syncPayment());
    } on ApiException catch (error) {
      note = error.message;
      if (error.statusCode == 401) _pollStopped = true;
    } catch (error) {
      debugPrint('ValidasiTransaksiPage: gagal cek pembayaran: $error');
      note = 'Status pembayaran belum bisa dicek. Coba lagi.';
    }
    if (!mounted) return;
    setState(() {
      _checkingPayment = false;
      _paymentCheckNote = note;
    });
    _schedulePoll();
  }

  String _paymentCheckMessage(ServerOrder order) {
    if (order.isCancelled) return 'Pesanan ini sudah dibatalkan.';
    return switch (paymentStateOf(order)) {
      OrderPaymentState.paid => 'Pembayaran sudah diterima. Terima kasih!',
      OrderPaymentState.waiting =>
        'Pembayaran belum diterima. Bila sudah membayar, tunggu sebentar; '
            'status diperbarui otomatis.',
      OrderPaymentState.failed =>
        'Pembayaran gagal atau dibatalkan. Kamu bisa bayar ulang.',
      OrderPaymentState.expired => 'Batas waktu pembayaran sudah habis.',
      OrderPaymentState.cashOnDelivery =>
        'Pesanan ini dibayar tunai saat tiba.',
    };
  }

  Future<void> _cancelOrder(ServerOrder order) async {
    if (_cancelling) return;
    final confirmed = await confirmCancelOrder(context, order);
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _cancelling = true);
    try {
      await OrderManager.instance.cancelOrder(order.kode);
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
      if (error.statusCode == 409) unawaited(_refreshQuietly());
    } catch (error) {
      debugPrint('ValidasiTransaksiPage: gagal membatalkan pesanan: $error');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Pesanan belum bisa dibatalkan. Coba lagi.'),
          backgroundColor: _errorRed,
        ),
      );
    }
    _setStateIfMounted(() => _cancelling = false);
  }

  void _openServerOrderDetail(ServerOrder order) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            OrderDetailPage(order: OrderItemModel.fromServer(order)),
      ),
    );
  }

  _ServerView _viewOf(ServerOrder order) {
    final state = paymentStateOf(order);
    if (order.isCancelled || state == OrderPaymentState.expired) {
      return _ServerView.cancelled;
    }
    if (order.isCashOnDelivery) return _ServerView.cod;
    if (state == OrderPaymentState.paid) return _ServerView.paid;
    if (state == OrderPaymentState.failed) return _ServerView.failed;
    return _ServerView.waiting;
  }

  Widget _buildServerPage(BuildContext context) {
    return RememberPage(
      name: PageNames.validasiTransaksi,
      args: {'serverOrderCode': widget.serverOrderCode},
      child: AnimatedBuilder(
        animation: OrderManager.instance,
        builder: (context, _) {
          final order = _serverOrder;
          return Scaffold(
            backgroundColor: _bodyBackground,
            body: SafeArea(
              child: order == null
                  ? _buildServerPlaceholder(context)
                  : RebuildAt(
                      times: paymentUiChangeTimes(order),
                      builder: (context) => _buildServerContent(context, order),
                    ),
            ),
            bottomNavigationBar: _buildFooter(),
          );
        },
      ),
    );
  }

  Widget _buildServerPlaceholder(BuildContext context) {
    final error = _serverLoadError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopBar(context),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_serverLoading && error == null) ...[
                    const CircularProgressIndicator(color: _primaryGreen),
                    const SizedBox(height: 14),
                    Text(
                      'Memuat pesanan ${widget.serverOrderCode}...',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: 13,
                      ),
                    ),
                  ] else ...[
                    const Icon(
                      Icons.receipt_long_outlined,
                      color: _textColorMuted,
                      size: 44,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      error ??
                          'Pesanan ${widget.serverOrderCode} belum dimuat.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    PressableScale(
                      pressedScale: 0.96,
                      child: OutlinedButton(
                        onPressed: _retryLoadServerOrder,
                        child: const Text('Coba lagi'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _goHome,
                      child: const Text('Kembali ke Beranda'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildServerContent(BuildContext context, ServerOrder order) {
    final view = _viewOf(order);
    final payment = order.pembayaran;
    final now = DateTime.now();
    final deadline = payment?.countdownDeadline;
    final canPay = canStartPayment(order, now: now);
    final deadlineOver = isPaymentDeadlineOver(order, now: now);
    final expired = paymentStateOf(order) == OrderPaymentState.expired;
    final paidOnline = paymentStateOf(order) == OrderPaymentState.paid;
    final awaitingPayment =
        view == _ServerView.waiting || view == _ServerView.failed;
    final lastCall =
        awaitingPayment &&
        !deadlineOver &&
        isTooLateForNewPayment(order, now: now);
    final paymentError = canPay ? _serverPaymentError : null;
    final paidWith = paymentTypeLabel(payment?.jenisBayar);
    final refundReason = refundReasonOf(order);
    final doublePayment = refundReason == RefundReason.pembayaranGanda;

    final (title, subtitle) = switch (view) {
      _ServerView.cod => (
        'Pesanan terkirim ke warung',
        'Pesanan ${order.kode} sudah diterima ${order.tokoNama}. Warung akan '
            'segera mengonfirmasi; siapkan uang tunai saat pesanan tiba.',
      ),
      _ServerView.waiting => (
        'Menunggu pembayaran',
        canPay
            ? 'Pesanan ${order.kode} sudah tercatat di ${order.tokoNama}. '
                  'Selesaikan pembayaran sebelum batas waktu agar warung bisa '
                  'memprosesnya.'
            : 'Pesanan ${order.kode} sudah tercatat di ${order.tokoNama}, '
                  'tetapi belum dibayar.',
      ),
      _ServerView.failed => (
        'Pembayaran gagal',
        canPay
            ? 'Pembayaran pesanan ${order.kode} belum berhasil. Kamu bisa '
                  'bayar ulang sebelum batas waktu habis, atau batalkan '
                  'pesanan.'
            : 'Pembayaran pesanan ${order.kode} belum berhasil.',
      ),
      _ServerView.paid => (
        'Pembayaran diterima',
        'Terima kasih! Pesanan ${order.kode} sudah lunas dan diteruskan ke '
            '${order.tokoNama}.',
      ),
      _ServerView.cancelled => (
        'Pesanan dibatalkan',
        expired
            ? 'Pesanan ${order.kode} dibatalkan otomatis karena belum dibayar '
                  'sampai batas waktu.'
            : 'Pesanan ${order.kode} sudah dibatalkan dan tidak diproses '
                  '${order.tokoNama}.',
      ),
    };

    final notices = <Widget>[];
    switch (view) {
      case _ServerView.cod || _ServerView.paid:
        notices.add(
          _serverNotice(
            icon: Icons.cloud_done_outlined,
            text:
                'Pesanan tersimpan di server dan bisa dipantau dari Akun > '
                'Pesanan aktif, termasuk status kurir saat diantar.',
          ),
        );
        if (doublePayment) {
          notices.add(
            _serverNotice(
              icon: Icons.currency_exchange_rounded,
              tone: _NoticeTone.info,
              text:
                  'Terdeteksi pembayaran ganda. Kelebihan dana akan '
                  'dikembalikan oleh admin pasar.',
            ),
          );
        }
      case _ServerView.waiting:
        if (paymentError != null) {
          notices.add(
            _serverNotice(
              icon: Icons.warning_amber_rounded,
              tone: _NoticeTone.warning,
              text: paymentError,
            ),
          );
        } else if (deadlineOver) {
          notices.add(_deadlineOverNotice());
        } else if (lastCall) {
          notices.add(_lastCallNotice());
        } else if (_paymentWindowOpened) {
          notices.add(
            _serverNotice(
              icon: Icons.qr_code_2_rounded,
              text:
                  'Tekan "Bayar sekarang" kapan saja untuk menampilkan kembali '
                  'kode QRIS atau nomor Virtual Account. Status pembayaran '
                  'diperbarui otomatis.',
            ),
          );
        } else {
          notices.add(
            _serverNotice(
              icon: Icons.payment_rounded,
              text:
                  'Tekan "Bayar sekarang" untuk menampilkan kode QRIS atau '
                  'nomor Virtual Account di aplikasi ini.',
            ),
          );
        }
      case _ServerView.failed:
        notices.add(
          paymentError != null
              ? _serverNotice(
                  icon: Icons.warning_amber_rounded,
                  tone: _NoticeTone.warning,
                  text: paymentError,
                )
              : deadlineOver
              ? _deadlineOverNotice()
              : lastCall
              ? _lastCallNotice()
              : _serverNotice(
                  icon: Icons.error_outline_rounded,
                  tone: _NoticeTone.danger,
                  text: canPay
                      ? 'Transaksi sebelumnya ditolak, dibatalkan, atau '
                            'kedaluwarsa. Tekan "Bayar ulang" untuk membuat '
                            'kode pembayaran baru.'
                      : 'Hubungi warung atau pengelola pasar bila kamu sudah '
                            'membayar.',
                ),
        );
      case _ServerView.cancelled:
        if ((payment?.perluRefund ?? false) || paidOnline) {
          notices.add(
            _serverNotice(
              icon: Icons.currency_exchange_rounded,
              tone: _NoticeTone.info,
              text: refundReason == RefundReason.setelahBatal
                  ? 'Pembayaranmu masuk setelah pesanan dibatalkan, jadi '
                        'pesanan tidak diteruskan ke warung. Dana akan '
                        'dikembalikan oleh admin pasar; hubungi pengelola '
                        'pasar bila perlu bantuan.'
                  : 'Pembayaranmu sudah kami terima, tetapi pesanannya '
                        'dibatalkan. Dana akan dikembalikan oleh admin pasar; '
                        'hubungi pengelola pasar bila perlu bantuan.',
            ),
          );
        } else {
          notices.add(
            _serverNotice(
              icon: expired ? Icons.timer_off_outlined : Icons.cancel_outlined,
              tone: _NoticeTone.danger,
              text: expired
                  ? 'Pembayaran tidak diterima sampai batas waktu, jadi '
                        'pesanan tidak diteruskan ke warung. Silakan pesan '
                        'lagi bila masih ingin membeli.'
                  : 'Pesanan tidak diteruskan ke warung. Silakan pesan '
                        'lagi bila masih ingin membeli.',
            ),
          );
        }
    }

    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopBar(context),
          const SizedBox(height: 24),
          Center(child: _serverStatusIcon(context, view)),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                FadeSlideIn(
                  delay: _revealDelay(0),
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorDark,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (view == _ServerView.cancelled && expired) ...[
                  const SizedBox(height: 8),
                  FadeSlideIn(
                    delay: _revealDelay(0),
                    child: _reasonChip('Batas waktu pembayaran habis'),
                  ),
                ],
                const SizedBox(height: 8),
                FadeSlideIn(
                  delay: _revealDelay(1),
                  child: Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF4B5563),
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ),
                if (awaitingPayment && deadline != null) ...[
                  const SizedBox(height: 12),
                  FadeSlideIn(
                    delay: _revealDelay(1),
                    child: PaymentCountdown(
                      deadline: deadline,
                      shownDeadline: payment?.kedaluwarsaPada,
                      payable: !lastCall && !deadlineOver,
                      onExpired: _handleDeadlineReached,
                    ),
                  ),
                ],
                for (final notice in notices) ...[
                  const SizedBox(height: 12),
                  FadeSlideIn(delay: _revealDelay(2), child: notice),
                ],
              ],
            ),
          ),
          const SizedBox(height: 28),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: FadeSlideIn(
              delay: _revealDelay(3),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  children: [
                    _buildDetailRow(
                      label: 'Nomor pesanan',
                      value: order.kode,
                      isBold: true,
                    ),
                    _buildDashedLine(revealStep: 4),
                    _buildDetailRow(
                      label: 'Warung',
                      value: order.tokoNama,
                      isBold: true,
                      revealStep: 4,
                    ),
                    _buildDashedLine(revealStep: 5),
                    _buildDetailRow(
                      label: 'Alamat',
                      value: order.alamat ?? '-',
                      isBold: true,
                      revealStep: 5,
                    ),
                    _buildDashedLine(revealStep: 6),
                    _buildDetailRow(
                      label: 'Metode pembayaran',
                      value: paymentMethodLabel(order.metode),
                      isBold: true,
                      revealStep: 6,
                    ),
                    if (paidWith != null) ...[
                      const SizedBox(height: 6),
                      _buildDetailRow(
                        label: paidOnline
                            ? 'Dibayar lewat'
                            : 'Jenis pembayaran',
                        value: paidWith,
                        revealStep: 6,
                      ),
                    ],
                    _buildDashedLine(revealStep: 7),
                    _buildDetailRow(
                      label: 'Subtotal menu',
                      value: _formatCurrency(order.total),
                      revealStep: 7,
                    ),
                    const SizedBox(height: 6),
                    _buildDetailRow(
                      label: 'Ongkos kirim',
                      value: _formatCurrency(order.ongkir),
                      revealStep: 7,
                    ),
                    const SizedBox(height: 6),
                    _buildDetailRow(
                      label: 'Total bayar',
                      value: _formatCurrency(order.totalBayar),
                      isBold: true,
                      revealStep: 7,
                    ),
                    _buildDashedLine(revealStep: 8),
                    _buildDetailRow(
                      label: 'Status pembayaran',
                      value: paymentStatusLabel(order),
                      isBold: true,
                      revealStep: 8,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: FadeSlideIn(
              delay: _revealDelay(9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (awaitingPayment && canPay) ...[
                    _serverPrimaryButton(
                      label: view == _ServerView.failed
                          ? 'Bayar ulang'
                          : 'Bayar sekarang',
                      icon: Icons.payment_rounded,
                      busy: _openingPayment,
                      enabled: !_cancelling,
                      onPressed: () => _onPayPressed(order),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (view == _ServerView.waiting) ...[
                    _serverOutlinedButton(
                      label: 'Cek status pembayaran',
                      icon: Icons.refresh_rounded,
                      busy: _checkingPayment,
                      onPressed: _checkPayment,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _paymentCheckNote ?? _autoCheckLabel(),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: _paymentCheckNote != null ? 12 : 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (order.bisaDibatalkan &&
                      view != _ServerView.paid &&
                      view != _ServerView.cancelled) ...[
                    Center(
                      child: TextButton.icon(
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
                            : const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: _errorRed,
                              ),
                        label: Text(
                          'Batalkan pesanan',
                          style: GoogleFonts.plusJakartaSans(
                            color: _errorRed,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ] else if (awaitingPayment)
                    const SizedBox(height: 6),
                  _serverOutlinedButton(
                    label: 'Lihat detail pesanan',
                    icon: Icons.receipt_long_outlined,
                    onPressed: () => _openServerOrderDetail(order),
                  ),
                  const SizedBox(height: 10),
                  awaitingPayment
                      ? _serverOutlinedButton(
                          label: 'Kembali ke Beranda',
                          icon: Icons.home_outlined,
                          onPressed: _goHome,
                        )
                      : _serverPrimaryButton(
                          label: 'Kembali ke Beranda',
                          onPressed: _goHome,
                        ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 36),
        ],
      ),
    );
  }

  String _autoCheckLabel() {
    if (_pollStopped) return 'Tekan "Cek status pembayaran" setelah membayar.';
    final checked = _lastCheckedAt;
    if (checked == null) return 'Status pembayaran dicek otomatis.';
    final time =
        '${checked.hour.toString().padLeft(2, '0')}:'
        '${checked.minute.toString().padLeft(2, '0')}:'
        '${checked.second.toString().padLeft(2, '0')}';
    return 'Status pembayaran dicek otomatis · terakhir $time';
  }

  Widget _serverStatusIcon(BuildContext context, _ServerView view) {
    final Widget icon = switch (view) {
      _ServerView.cod ||
      _ServerView.paid => const SuccessCheck(size: 66, color: _primaryGreen),
      _ServerView.waiting => const _StatusCircle(
        icon: Icons.hourglass_top_rounded,
        color: _accentOrange,
        label: 'Menunggu pembayaran',
      ),
      _ServerView.failed => const _StatusCircle(
        icon: Icons.priority_high_rounded,
        color: _errorRed,
        label: 'Pembayaran gagal',
      ),
      _ServerView.cancelled => const _StatusCircle(
        icon: Icons.close_rounded,
        color: _textColorMuted,
        label: 'Pesanan dibatalkan',
      ),
    };
    return AnimatedSwitcher(
      duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.medium,
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      child: KeyedSubtree(key: ValueKey(view), child: icon),
    );
  }

  Widget _reasonChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          color: _errorRed,
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _deadlineOverNotice() => _serverNotice(
    icon: Icons.timer_off_outlined,
    tone: _NoticeTone.danger,
    text:
        'Batas waktu pembayaran habis. Pesanan akan dibatalkan otomatis '
        'dalam beberapa saat.',
  );

  Widget _lastCallNotice() => _serverNotice(
    icon: Icons.timer_outlined,
    tone: _NoticeTone.danger,
    text:
        'Batas waktu pembayaran hampir habis, jadi pesanan ini tidak bisa '
        'dibayar lagi. Pesanan akan dibatalkan otomatis saat batas waktu '
        'habis.',
  );

  Widget _serverNotice({
    required IconData icon,
    required String text,
    _NoticeTone tone = _NoticeTone.success,
  }) {
    final (Color background, Color border, Color color) = switch (tone) {
      _NoticeTone.success => (
        const Color(0xFFF1F8F4),
        const Color(0xFFA3CFBB),
        _primaryGreen,
      ),
      _NoticeTone.warning => (
        const Color(0xFFFFF7ED),
        const Color(0xFFFED7AA),
        const Color(0xFF9A3412),
      ),
      _NoticeTone.danger => (
        const Color(0xFFFEF2F2),
        const Color(0xFFFECACA),
        _errorRed,
      ),
      _NoticeTone.info => (
        const Color(0xFFFFFBEB),
        const Color(0xFFFDE68A),
        const Color(0xFF92400E),
      ),
    };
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

  Widget _serverPrimaryButton({
    required String label,
    required VoidCallback onPressed,
    IconData? icon,
    bool busy = false,
    bool enabled = true,
  }) {
    final active = enabled && !busy;
    return PressableScale(
      pressedScale: 0.98,
      enabled: active,
      child: SizedBox(
        height: 48,
        child: ElevatedButton(
          onPressed: active ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryGreen,
            disabledBackgroundColor: _primaryGreen.withValues(alpha: 0.75),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              else if (icon != null)
                Icon(icon, size: 18, color: Colors.white),
              if (busy || icon != null) const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _serverOutlinedButton({
    required String label,
    required VoidCallback onPressed,
    IconData? icon,
    bool busy = false,
  }) {
    return PressableScale(
      pressedScale: 0.98,
      enabled: !busy,
      child: SizedBox(
        height: 46,
        child: OutlinedButton(
          onPressed: busy ? null : onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: _borderColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _primaryGreen,
                  ),
                )
              else if (icon != null)
                Icon(icon, size: 18, color: _primaryGreen),
              if (busy || icon != null) const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  color: _primaryGreen,
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Duration _revealDelay(int step) =>
      SuccessCheck.revealDelay + AppMotion.staggerStep * step;

  Widget _buildDetailRow({
    required String label,
    required String value,
    bool isBold = false,
    int? revealStep,
  }) {
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: _textColorMuted,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    if (revealStep == null) return row;
    return FadeSlideIn(delay: _revealDelay(revealStep), child: row);
  }

  Widget _buildDashedLine({required int revealStep}) {
    final line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final boxWidth =
              constraints.maxWidth.isFinite && constraints.maxWidth > 0
              ? constraints.maxWidth
              : 300.0;
          const dashWidth = 4.0;
          const dashSpace = 3.0;
          final count = (boxWidth / (dashWidth + dashSpace)).floor().clamp(
            1,
            100,
          );

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(count, (_) {
              return const SizedBox(
                width: dashWidth,
                height: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Color(0xFFE5E2D9)),
                ),
              );
            }),
          );
        },
      ),
    );
    return FadeSlideIn(delay: _revealDelay(revealStep), child: line);
  }

  Widget _buildTopCircleButton({
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return TapSurface(
      onTap: onTap,
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: _borderColor)),
      child: SizedBox(
        width: 32,
        height: 32,
        child: Icon(icon, color: iconColor, size: 16),
      ),
    );
  }
}

enum _NoticeTone { success, warning, danger, info }

class _StatusCircle extends StatelessWidget {
  const _StatusCircle({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    return Semantics(
      label: label,
      image: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: reduced ? 1 : 0, end: 1),
        duration: reduced ? Duration.zero : AppMotion.slow,
        curve: AppMotion.pop,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Container(
          width: 66,
          height: 66,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: 34),
        ),
      ),
    );
  }
}
