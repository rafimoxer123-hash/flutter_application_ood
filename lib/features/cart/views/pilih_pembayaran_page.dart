import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/core/services/order_api_service.dart';
import 'package:flutter_application_ood/core/services/payment_window.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';
import 'package:flutter_application_ood/features/auth/views/login_page.dart';
import 'package:flutter_application_ood/features/cart/models/checkout_rules.dart';
import 'package:flutter_application_ood/features/cart/models/server_order.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/cart_manager.dart';
import 'package:flutter_application_ood/features/cart/viewmodels/order_manager.dart';
import 'package:flutter_application_ood/features/cart/views/address_modal.dart';
import 'package:flutter_application_ood/features/cart/views/validasi_transaksi_page.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';

class PilihPembayaranPage extends StatefulWidget {
  final int? totalAmount;
  final String? initialMethod;

  const PilihPembayaranPage({
    super.key,
    this.totalAmount,
    this.initialMethod = 'QRIS (GoPay, OVO, ShopeePay, Dana)',
  });

  @override
  State<PilihPembayaranPage> createState() => _PilihPembayaranPageState();
}

class _PilihPembayaranPageState extends State<PilihPembayaranPage> {
  // Skema warna konsisten Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _bodyBackground = Color(0xFFF9F8F3);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE5E2D9);

  // Akses data dengan fallback aman (mencegah null assertion crash)

  // Metode pembayaran yang dipilih
  late String _selectedMethod;

  // Controller untuk kode promo
  final TextEditingController _promoController = TextEditingController();

  static const String _qrisMethod = 'QRIS (GoPay, OVO, ShopeePay, Dana)';
  static const String _goPayMethod = 'GoPay';
  static const String _codMethod = 'Bayar di Tempat (COD)';
  static const Color _accentOrange = Color(0xFFDE8A36);
  static const Color _errorRed = Color(0xFFDC2626);

  // true selama pesanan sedang dikirim ke server (cegah kirim ganda)
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final initialMethod = widget.initialMethod?.trim();
    _selectedMethod =
        initialMethod == null ||
            initialMethod.isEmpty ||
            initialMethod.toUpperCase() == 'QRIS'
        ? _qrisMethod
        // Nama lama pilihan GoPay (mis. dari halaman yang dipulihkan)
        : initialMethod == 'GoPay Auto-deduct'
        ? _goPayMethod
        : initialMethod;
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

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
    // Dicatat agar halaman ini (beserta metode yang sedang dipilih) dibuka
    // kembali setelah browser di-refresh.
    return RememberPage(
      name: PageNames.pilihPembayaran,
      args: {
        'totalAmount': widget.totalAmount,
        'initialMethod': _selectedMethod,
      },
      child: Scaffold(
        backgroundColor: _bodyBackground,
        appBar: AppBar(
          backgroundColor: _primaryGreen,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            // Tombol panah kembali ke halaman sebelumnya (nonaktif selama
            // pesanan sedang dikirim ke server)
            onPressed: _submitting
                ? null
                : () {
                    Navigator.pop(context);
                  },
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          title: Text(
            'Pilih Metode Pembayaran',
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: false,
        ),
        // Dibangun ulang saat keranjang, alamat, atau status login berubah
        // (mis. kembali dari halaman masuk atau setelah alamat diganti)
        body: AnimatedBuilder(
          animation: Listenable.merge([
            CartManager.instance,
            UserProfileManager.instance,
            AuthSession.instance,
          ]),
          builder: (context, _) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ==========================================
                // 1. KARTU TOTAL TAGIHAN
                // ==========================================
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Tagihan:',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorMuted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${CartManager.instance.totalItems} menu + ongkir',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _formatCurrency(
                          CartManager.instance.grandTotal > 0
                              ? CartManager.instance.grandTotal
                              : (widget.totalAmount ?? 0),
                        ),
                        style: GoogleFonts.plusJakartaSans(
                          color: _primaryGreen,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                // Info checkout: alamat antar & status login (pesanan ke
                // warung), atau penanda menu contoh (demo)
                ..._buildCheckoutNotices(),

                const SizedBox(height: 18),

                // ==========================================
                // 2. KELOMPOK: E-WALLET / INSTANT
                // ==========================================
                Text(
                  'E-Wallet / Instant',
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorDark,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),

                _buildPaymentOption(
                  title: 'QRIS (GoPay, OVO, ShopeePay, Dana)',
                  subtitle: 'Scan QR dengan e-wallet pilihanmu',
                  icon: Icons.qr_code_scanner_rounded,
                  value: 'QRIS (GoPay, OVO, ShopeePay, Dana)',
                ),
                const SizedBox(height: 10),

                _buildPaymentOption(
                  title: 'GoPay',
                  subtitle: 'Bayar lewat aplikasi Gojek/GoPay',
                  icon: Icons.account_balance_wallet_outlined,
                  value: _goPayMethod,
                ),

                const SizedBox(height: 18),

                // ==========================================
                // 3. KELOMPOK: TRANSFER BANK (VIRTUAL ACCOUNT)
                // ==========================================
                Text(
                  'Transfer Bank (Virtual Account)',
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorDark,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),

                _buildBankOption(
                  bankName: 'BCA',
                  title: 'BCA Virtual Account',
                  value: 'BCA Virtual Account',
                ),
                const SizedBox(height: 10),

                _buildBankOption(
                  bankName: 'Mandiri',
                  title: 'Mandiri Virtual Account',
                  value: 'Mandiri Virtual Account',
                ),
                const SizedBox(height: 10),

                _buildBankOption(
                  bankName: 'BRI',
                  title: 'BRI Virtual Account',
                  value: 'BRI Virtual Account',
                ),

                const SizedBox(height: 18),

                // ==========================================
                // 4. KELOMPOK: CASH
                // ==========================================
                Text(
                  'Cash',
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorDark,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),

                _buildPaymentOption(
                  title: 'Bayar di Tempat (COD)',
                  subtitle: 'Bayar tunai saat pesanan tiba',
                  icon: Icons.payments_outlined,
                  value: 'Bayar di Tempat (COD)',
                ),

                const SizedBox(height: 18),

                // ==========================================
                // 5. KARTU KODE PROMO
                // ==========================================
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.confirmation_number_outlined,
                            color: Color(0xFFD97706),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Punya kode promo?',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorDark,
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 40,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF9FAFB),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: _borderColor),
                              ),
                              child: TextField(
                                controller: _promoController,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: _textColorDark,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Makin hemat pakai promo',
                                  hintStyle: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    color: const Color(0xFF9CA3AF),
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          PressableScale(
                            pressedScale: 0.96,
                            child: ElevatedButton(
                              // Aksi menerapkan kode promo
                              onPressed: () {
                                final code = _promoController.text.trim();
                                if (code.isNotEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Kode promo "$code" belum dapat divalidasi. Tidak ada diskon yang diterapkan.',
                                      ),
                                      backgroundColor: _primaryGreen,
                                      duration: const Duration(seconds: 3),
                                    ),
                                  );
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _primaryGreen,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: Text(
                                'Gunakan',
                                style: GoogleFonts.plusJakartaSans(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ==========================================
                // 6. TOMBOL AKSI: GUNAKAN METODE INI
                // ==========================================
                PressableScale(
                  pressedScale: 0.98,
                  enabled: !_submitting,
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      // Menu backend -> pesanan dikirim ke warung; menu
                      // contoh -> simulasi lokal seperti sebelumnya
                      onPressed: _submitting ? null : _onConfirm,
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
                      child: _submitting
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Mengirim pesanan...',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              _confirmLabel(),
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Catatan keamanan transaksi
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.security_rounded,
                      size: 14,
                      color: Color(0xFF78716C),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _footnoteText(),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF78716C),
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // CHECKOUT
  // ===========================================================================

  CartClassification get _classification =>
      classifyCart(CartManager.instance.items);

  String _confirmLabel() {
    if (_classification.kind != CartCheckoutKind.server) {
      return 'Gunakan Metode Ini';
    }
    if (!AuthSession.instance.isAuthenticated) return 'Masuk untuk Memesan';
    return _selectedMethod == _codMethod
        ? 'Buat Pesanan (COD)'
        : 'Buat Pesanan & Bayar';
  }

  String _footnoteText() => switch (_classification.kind) {
    CartCheckoutKind.server =>
      'Pesanan dikirim ke warung. Pembayaran non-tunai diproses Midtrans.',
    CartCheckoutKind.mixed =>
      'Hapus menu contoh (demo) dari keranjang untuk memesan ke warung.',
    _ => 'COD tersedia dalam mode demo; pembayaran lain belum aktif.',
  };

  void _showSnack(String message, {Color color = _errorRed, int seconds = 4}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          duration: Duration(seconds: seconds),
        ),
      );
  }

  Future<void> _onConfirm() async {
    if (_submitting) return;
    final cartManager = CartManager.instance;
    if (cartManager.isEmpty || cartManager.grandTotal == 0) {
      _showSnack('Keranjang belanja Anda masih kosong!', seconds: 2);
      return;
    }

    if (cartManager.hasMultipleWarungs) {
      _showSnack('Selesaikan pesanan dari satu warung sebelum checkout.');
      return;
    }

    // Keranjang yang tersimpan sebelum aplikasi mencatat ID produk
    // dihubungkan dulu ke produk backend yang sama persis
    cartManager.linkMissingProductIds();
    final classification = classifyCart(cartManager.items);

    switch (classification.kind) {
      case CartCheckoutKind.empty:
        return;
      case CartCheckoutKind.mixed:
        _showMixedCartDialog(classification.demoItemNames);
        return;
      case CartCheckoutKind.demo:
        _runDemoCheckout(cartManager.grandTotal);
        return;
      case CartCheckoutKind.server:
        await _submitServerOrder();
        return;
    }
  }

  // Alur lama untuk menu contoh (demo): tidak dikirim ke server.
  void _runDemoCheckout(int finalTotal) {
    // Jika metode QRIS dipilih, tampilkan modal popup QRIS
    if (_selectedMethod.toUpperCase().contains('QRIS')) {
      _showQrisDialog(context, finalTotal);
    } else if (_selectedMethod == _codMethod) {
      // Pesanan demo hanya tersimpan di perangkat.
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ValidasiTransaksiPage(
            totalPayment: finalTotal,
            paymentMethod: _selectedMethod,
          ),
        ),
      );
    } else {
      _showSnack(
        'Metode pembayaran ini belum terhubung ke payment gateway.',
        color: const Color(0xFFD97706),
        seconds: 3,
      );
    }
  }

  // Pesanan sungguhan: POST /api/buyer/orders, lalu (non-COD) Midtrans.
  Future<void> _submitServerOrder() async {
    if (!AuthSession.instance.isAuthenticated) {
      await _askToLogin();
      return;
    }

    final metode = backendPaymentMethod(_selectedMethod);
    if (metode == null) {
      _showSnack('Metode pembayaran ini belum didukung. Pilih metode lain.');
      return;
    }

    final profile = UserProfileManager.instance;
    final alamat = composeOrderAddress(profile.address, profile.addressDetail);
    if (alamat.length < kOrderAddressMinLength) {
      _showSnack('Atur alamat pengiriman dulu sebelum memesan.');
      _openAddressModal();
      return;
    }

    final items = [
      for (final item in CartManager.instance.items)
        OrderLineRequest(productId: item.productId!, quantity: item.quantity),
    ];
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Pembayaran online: tab pembayaran dibuka SEKARANG, masih di dalam
    // ketukan tombol (belum ada await sejak tombol ditekan), agar tidak
    // diblokir browser. Tab itu diarahkan ke Midtrans setelah pesanan dan sesi
    // pembayarannya dibuat, atau ditutup bila gagal. Di Android baru dibuka
    // saat diarahkan.
    final paymentWindow = isCashOnDeliveryMethod(metode)
        ? null
        : PaymentWindow.open();
    setState(() => _submitting = true);

    final ServerOrder order;
    try {
      order = await OrderApiService.instance.create(
        items: items,
        metode: metode,
        alamat: alamat,
        lat: profile.addressLat,
        lng: profile.addressLng,
      );
    } on ApiException catch (error) {
      paymentWindow?.close();
      if (!mounted) return;
      setState(() => _submitting = false);
      if (error.statusCode == 401) {
        // Keranjang tetap ada; setelah masuk lagi pesanan bisa dilanjutkan
        _showSnack(
          'Sesi berakhir. Masuk lagi untuk melanjutkan; keranjangmu tetap tersimpan.',
          color: _primaryGreen,
        );
        await _openLogin();
        return;
      }
      _showSnack(error.message, seconds: 5);
      return;
    } catch (error) {
      paymentWindow?.close();
      debugPrint('PilihPembayaranPage: gagal membuat pesanan: $error');
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack('Pesanan belum berhasil dibuat. Coba lagi.');
      return;
    }

    // Pesanan sudah tercatat di server: baru sekarang keranjang dikosongkan
    CartManager.instance.clearCart();
    OrderManager.instance.upsertServerOrder(order);

    String? paymentError;
    var paymentWindowOpened = false;
    if (!order.isCashOnDelivery) {
      try {
        // Pesanan terbaru (batas bayar & status tagihan) ikut tersimpan
        final session = await OrderManager.instance.startPayment(order.kode);
        paymentWindowOpened =
            paymentWindow != null &&
            await paymentWindow.navigate(session.redirectUrl);
        // Diblokir browser: halaman berikut menampilkan "Bayar sekarang"
        if (!paymentWindowOpened) paymentWindow?.close();
      } on ApiException catch (error) {
        paymentWindow?.close();
        paymentError = error.message;
      } catch (error) {
        paymentWindow?.close();
        debugPrint('PilihPembayaranPage: gagal memulai pembayaran: $error');
        paymentError =
            'Halaman pembayaran belum bisa dibuka. Pesananmu tetap '
            'tersimpan; tekan "Bayar sekarang" untuk mencoba lagi.';
      }
    } else {
      paymentWindow?.close();
    }

    if (!mounted) {
      // Halaman sudah ditutup: pesanan tetap ada di Akun > Pesanan aktif
      messenger.showSnackBar(
        SnackBar(
          content: Text('Pesanan ${order.kode} terkirim ke ${order.tokoNama}.'),
          backgroundColor: _primaryGreen,
        ),
      );
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute(
        builder: (context) => ValidasiTransaksiPage(
          serverOrderCode: order.kode,
          paymentError: paymentError,
          paymentWindowOpened: paymentWindowOpened,
        ),
      ),
    );
  }

  Future<void> _askToLogin() async {
    final goToLogin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Masuk untuk memesan'),
        content: const Text(
          'Pesanan dikirim langsung ke warung, jadi perlu akun pembeli. '
          'Keranjangmu tetap tersimpan; setelah masuk kamu bisa melanjutkan '
          'pesanan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Masuk'),
          ),
        ],
      ),
    );
    if (goToLogin == true && mounted) await _openLogin();
  }

  Future<void> _openLogin() async {
    final loggedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => const LoginPage(returnAfterLogin: true),
      ),
    );
    if (!mounted) return;
    if (loggedIn == true && AuthSession.instance.isAuthenticated) {
      _showSnack(
        'Berhasil masuk. Keranjangmu masih ada; tekan "${_confirmLabel()}" '
        'untuk melanjutkan.',
        color: _primaryGreen,
      );
    }
  }

  void _openAddressModal() {
    showDeliveryAddressModal(
      context,
      currentAddress: UserProfileManager.instance.address,
      onAddressSelected: (newAddress) {
        UserProfileManager.instance.updateAddress(newAddress);
      },
    );
  }

  void _showMixedCartDialog(List<String> demoNames) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ada menu contoh di keranjang'),
        content: Text(
          'Menu berikut hanya contoh (demo) dan tidak bisa dikirim ke warung: '
          '${demoNames.join(', ')}.\n\nHapus menu tersebut dari keranjang, '
          'lalu lanjutkan pesanan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.maybePop(context);
            },
            child: const Text('Buka keranjang'),
          ),
        ],
      ),
    );
  }

  // Kartu info di bawah total tagihan, sesuai isi keranjang.
  List<Widget> _buildCheckoutNotices() {
    final classification = _classification;
    switch (classification.kind) {
      case CartCheckoutKind.empty:
        return const [];
      case CartCheckoutKind.demo:
        return [
          const SizedBox(height: 12),
          _noticeCard(
            icon: Icons.science_outlined,
            background: const Color(0xFFFFF7ED),
            border: const Color(0xFFFED7AA),
            color: const Color(0xFF9A3412),
            text:
                'Keranjang berisi menu contoh (demo). Pesanan hanya '
                'disimulasikan di perangkat dan tidak dikirim ke warung.',
          ),
        ];
      case CartCheckoutKind.mixed:
        return [
          const SizedBox(height: 12),
          _noticeCard(
            icon: Icons.error_outline_rounded,
            background: const Color(0xFFFEF2F2),
            border: const Color(0xFFFECACA),
            color: const Color(0xFFB91C1C),
            text:
                'Menu contoh (demo) tidak bisa dikirim ke warung: '
                '${classification.demoItemNames.join(', ')}. Hapus dari '
                'keranjang sebelum memesan.',
          ),
        ];
      case CartCheckoutKind.server:
        return [
          const SizedBox(height: 12),
          _buildAddressCard(),
          if (!AuthSession.instance.isAuthenticated) ...[
            const SizedBox(height: 10),
            _noticeCard(
              icon: Icons.lock_outline_rounded,
              background: const Color(0xFFFFFBEB),
              border: const Color(0xFFFDE68A),
              color: const Color(0xFF92400E),
              text:
                  'Pesanan dikirim langsung ke warung, jadi kamu perlu masuk '
                  'ke akun. Keranjangmu tetap tersimpan.',
              actionLabel: 'Masuk',
              onAction: _submitting ? null : _openLogin,
            ),
          ],
        ];
    }
  }

  Widget _buildAddressCard() {
    final profile = UserProfileManager.instance;
    final detail = profile.addressDetail;
    final isDefault =
        profile.address == UserProfileManager.defaultAddress &&
        !profile.hasAddressLocation;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.location_on_rounded,
                  color: _accentOrange,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Diantar ke',
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profile.address,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Patokan: $detail',
                        style: GoogleFonts.plusJakartaSans(
                          color: _textColorMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TapSurface(
                onTap: _submitting ? null : _openAddressModal,
                color: const Color(0xFFF5EFE3),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Text(
                    'Ubah',
                    style: GoogleFonts.plusJakartaSans(
                      color: _primaryGreen,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (isDefault) ...[
            const SizedBox(height: 10),
            _hintLine(
              Icons.info_outline_rounded,
              'Ini masih alamat contoh bawaan aplikasi. Pastikan alamat '
              'pengirimanmu sudah benar.',
              const Color(0xFFB45309),
            ),
          ] else if (!profile.hasAddressLocation) ...[
            const SizedBox(height: 10),
            _hintLine(
              Icons.map_outlined,
              'Tips: tandai titik alamat di peta (Ubah > Tambah Alamat Baru) '
              'agar warung bisa memanggil GoSend/Grab untuk mengantar.',
              _textColorMuted,
            ),
          ],
        ],
      ),
    );
  }

  Widget _hintLine(IconData icon, String text, Color color) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          style: GoogleFonts.plusJakartaSans(
            color: color,
            fontSize: 11,
            height: 1.35,
          ),
        ),
      ),
    ],
  );

  Widget _noticeCard({
    required IconData icon,
    required Color background,
    required Color border,
    required Color color,
    required String text,
    String? actionLabel,
    VoidCallback? onAction,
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
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.plusJakartaSans(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(width: 8),
            PressableScale(
              pressedScale: 0.94,
              enabled: onAction != null,
              child: FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: _primaryGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  actionLabel,
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Helper Widget: Kartu opsi pembayaran umum (E-wallet / Cash)
  Widget _buildPaymentOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required String value,
  }) {
    final isSelected = _selectedMethod == value;

    final card = Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        // Callback saat memilih opsi pembayaran
        onTap: () {
          setState(() {
            _selectedMethod = value;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? _primaryGreen : _borderColor,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: _primaryGreen, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 12.5,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? _primaryGreen : const Color(0xFFD1D5DB),
                    width: 2,
                  ),
                ),
                child: isSelected
                    ? Center(
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: _primaryGreen,
                          ),
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );

    // Kartu mengecil sedikit saat ditekan (riak InkWell tetap terlihat)
    return PressableScale(pressedScale: 0.98, child: card);
  }

  // Helper Widget: Kartu opsi Transfer Bank
  Widget _buildBankOption({
    required String bankName,
    required String title,
    required String value,
  }) {
    final isSelected = _selectedMethod == value;

    final card = Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        // Callback saat memilih bank virtual account
        onTap: () {
          setState(() {
            _selectedMethod = value;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? _primaryGreen : _borderColor,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: Text(
                  bankName,
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorDark,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    color: _textColorDark,
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  ),
                ),
              ),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? _primaryGreen : const Color(0xFFD1D5DB),
                    width: 2,
                  ),
                ),
                child: isSelected
                    ? Center(
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: _primaryGreen,
                          ),
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );

    // Kartu mengecil sedikit saat ditekan (riak InkWell tetap terlihat)
    return PressableScale(pressedScale: 0.98, child: card);
  }

  // =========================================================================
  // Dialog informasi sampai QRIS terhubung ke payment gateway.
  // =========================================================================
  void _showQrisDialog(BuildContext context, int totalAmount) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header Dialog: Ikon & Judul Scan Kode QRIS
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.qr_code_scanner_rounded,
                              color: Color(0xFFD97706),
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Scan Kode QRIS',
                            style: GoogleFonts.plusJakartaSans(
                              color: _textColorDark,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(
                          Icons.close,
                          color: _textColorMuted,
                          size: 20,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Nominal Tagihan
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 14,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F8F3),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Total Nominal Tagihan',
                          style: GoogleFonts.plusJakartaSans(
                            color: _textColorMuted,
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatCurrency(totalAmount),
                          style: GoogleFonts.plusJakartaSans(
                            color: _primaryGreen,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Placeholder informatif; jangan tampilkan QR statis yang tidak bisa dibayar.
                  Container(
                    width: 220,
                    height: 220,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderColor, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0x0A000000),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        color: const Color(0xFFF9F8F3),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.qr_code_2_rounded,
                              size: 72,
                              color: Color(0xFF9CA3AF),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'QRIS belum tersedia',
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Teks Instruksi
                  Text(
                    'Payment gateway belum terhubung. Jangan lakukan pembayaran dari layar ini.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorMuted,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Close only: payment must be confirmed by the gateway first.
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryGreen,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'Tutup',
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
