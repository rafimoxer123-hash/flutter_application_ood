import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/services/address_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/auth_session.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';
import 'package:flutter_application_ood/features/cart/views/address_picker_page.dart';
import 'package:google_fonts/google_fonts.dart';

const Color _primaryGreen = Color(0xFF16392A);
const Color _textColorDark = Color(0xFF1E232A);
const Color _textColorMuted = Color(0xFF78716C);
const Color _borderColor = Color(0xFFE5E2D9);
const Color _selectedBackground = Color(0xFFF1F8F4);
const Color _warnBackground = Color(0xFFFFF7E6);
const Color _warnBorder = Color(0xFFF1D9A6);
const Color _warnText = Color(0xFF7A4E00);

/// Modal Bottom Sheet untuk mengubah atau memilih alamat pengiriman.
///
/// - Sudah login: daftar alamat tersimpan dari akun (GET /api/buyer/addresses);
///   memilih alamat menjadikannya alamat utama, alamat bisa dihapus.
/// - Belum login: hanya alamat aktif + ajakan masuk untuk menyimpan alamat.
/// - "Tambah Alamat Baru" membuka pemilih alamat berbasis peta.
/// - "Ketik manual" tetap tersedia untuk menulis alamat tanpa peta.
void showDeliveryAddressModal(
  BuildContext context, {
  String currentAddress = 'Jl. Veteran No. 12, Malang',
  Function(String newAddress)? onAddressSelected,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => _DeliveryAddressSheet(
      hostContext: context,
      currentAddress: currentAddress,
      onAddressSelected: onAddressSelected,
    ),
  );
}

class _DeliveryAddressSheet extends StatefulWidget {
  const _DeliveryAddressSheet({
    required this.hostContext,
    required this.currentAddress,
    this.onAddressSelected,
  });

  /// Context halaman pemanggil (untuk dialog ketik manual setelah sheet ditutup).
  final BuildContext hostContext;
  final String currentAddress;
  final Function(String newAddress)? onAddressSelected;

  @override
  State<_DeliveryAddressSheet> createState() => _DeliveryAddressSheetState();
}

class _DeliveryAddressSheetState extends State<_DeliveryAddressSheet> {
  List<SavedAddress> _addresses = const [];
  bool _loading = false;
  String? _loadError;

  /// Pesan galat aksi (jadikan utama / hapus) yang ditampilkan di dalam sheet.
  String? _notice;
  int? _busyId;
  bool _openingPicker = false;

  bool get _loggedIn => AuthSession.instance.isAuthenticated;

  String get _current => widget.currentAddress.trim();

  @override
  void initState() {
    super.initState();
    if (_loggedIn) {
      _loading = true;
      unawaited(_fetchAddresses());
    }
  }

  void _reload() {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    unawaited(_fetchAddresses());
  }

  Future<void> _fetchAddresses() async {
    try {
      final list = await AddressApiService.instance.list();
      if (!mounted) return;
      setState(() {
        _addresses = list;
        _loading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      if (error is! ApiException) {
        debugPrint('DeliveryAddressSheet: gagal memuat alamat: $error');
      }
      setState(() {
        _loading = false;
        _loadError = error is ApiException
            ? error.message
            : 'Alamat tersimpan belum dapat dimuat. Coba lagi.';
      });
    }
  }

  Future<void> _selectSaved(SavedAddress address) async {
    if (_busyId != null) return;
    String? primaryWarning;
    if (_loggedIn && !address.utama) {
      setState(() {
        _busyId = address.id;
        _notice = null;
      });
      try {
        await AddressApiService.instance.setPrimary(address.id);
      } catch (error) {
        // Tidak fatal: alamat tetap dipakai untuk pengiriman di perangkat ini
        primaryWarning = error is ApiException
            ? error.message
            : 'Alamat utama di akun belum diperbarui.';
        if (error is! ApiException) {
          debugPrint('DeliveryAddressSheet: gagal set utama: $error');
        }
      }
      if (!mounted) return;
    }

    // Profil diperbarui lebih dulu (beserta titik koordinat) agar
    // updateAddress() dari pemanggil tidak mengosongkan koordinatnya.
    UserProfileManager.instance.updateAddressWithLocation(
      address.alamat,
      lat: address.lat,
      lng: address.lng,
      detail: address.detail,
    );
    widget.onAddressSelected?.call(address.alamat);

    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          primaryWarning == null
              ? 'Alamat pengiriman: ${address.label}'
              : 'Alamat dipakai, tetapi belum menjadi alamat utama di akun. '
                    '$primaryWarning',
        ),
        backgroundColor: _primaryGreen,
        duration: Duration(seconds: primaryWarning == null ? 2 : 4),
      ),
    );
  }

  Future<void> _deleteSaved(SavedAddress address) async {
    if (_busyId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Hapus alamat?',
          style: GoogleFonts.plusJakartaSans(
            color: _textColorDark,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Alamat "${address.label}" (${address.alamat}) akan dihapus dari '
          'akun Anda.',
          style: GoogleFonts.plusJakartaSans(
            color: _textColorDark,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'Batal',
              style: GoogleFonts.plusJakartaSans(
                color: _textColorMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFB42318),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Hapus',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busyId = address.id;
      _notice = null;
    });
    try {
      final list = await AddressApiService.instance.delete(address.id);
      if (!mounted) return;
      setState(() {
        _addresses = list;
        _busyId = null;
      });
    } catch (error) {
      if (!mounted) return;
      if (error is! ApiException) {
        debugPrint('DeliveryAddressSheet: gagal menghapus alamat: $error');
      }
      setState(() {
        _busyId = null;
        _notice = error is ApiException
            ? error.message
            : 'Alamat belum dapat dihapus. Coba lagi.';
      });
    }
  }

  Future<void> _openPicker() async {
    if (_openingPicker) return;
    _openingPicker = true;
    final onSelected = widget.onAddressSelected;
    final result = await AddressPickerPage.open(context);
    _openingPicker = false;

    // null = dibatalkan; sheet tetap terbuka agar bisa memilih alamat lain
    final address = result?.trim() ?? '';
    if (address.isEmpty) return;
    // Profil (beserta koordinat) sudah diperbarui oleh AddressPickerPage
    onSelected?.call(address);
    if (mounted) Navigator.of(context).pop();
  }

  void _openManualInput() {
    final host = widget.hostContext;
    final onSelected = widget.onAddressSelected;
    Navigator.of(context).pop();
    if (host.mounted) _showAddCustomAddressDialog(host, onSelected);
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Garis handle atas
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Judul Modal
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Pilih Alamat Pengiriman',
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Tutup',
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
              const SizedBox(height: 6),
              Text(
                'Pesanan kuliner pasar akan dikirimkan ke alamat ini.',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),

              // Daftar alamat (dapat digulir bila panjang)
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: _buildListContent(),
                ),
              ),

              const SizedBox(height: 8),

              // Tombol Tambah Alamat Baru (pemilih peta)
              PressableScale(
                pressedScale: 0.96,
                enabled: _busyId == null,
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: _busyId != null
                        ? null
                        : () => unawaited(_openPicker()),
                    icon: const Icon(
                      Icons.add_location_alt_outlined,
                      size: 18,
                      color: _primaryGreen,
                    ),
                    label: Text(
                      'Tambah Alamat Baru',
                      style: GoogleFonts.plusJakartaSans(
                        color: _primaryGreen,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: _primaryGreen),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton.icon(
                  onPressed: _busyId != null ? null : _openManualInput,
                  icon: const Icon(
                    Icons.keyboard_outlined,
                    size: 16,
                    color: _textColorMuted,
                  ),
                  label: Text(
                    'Ketik manual',
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorMuted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildListContent() {
    final children = <Widget>[];
    final notice = _notice;
    if (notice != null) children.add(_messageBox(notice));

    if (!_loggedIn) {
      children.add(_currentAddressCard(title: 'Alamat aktif'));
      children.add(
        _hintRow(
          Icons.lock_outline,
          'Masuk ke akun untuk menyimpan beberapa alamat dan memilihnya lagi '
          'dengan cepat di pesanan berikutnya.',
        ),
      );
      return children;
    }

    if (_loading) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _primaryGreen,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Memuat alamat tersimpan...',
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorMuted,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      );
      return children;
    }

    final loadError = _loadError;
    if (loadError != null) {
      children.add(_messageBox(loadError, onRetry: _reload));
      if (_current.isNotEmpty) {
        children.add(_currentAddressCard(title: 'Alamat aktif'));
      }
      return children;
    }

    final activeIsSaved = _addresses.any((a) => a.alamat == _current);
    if (!activeIsSaved && _current.isNotEmpty) {
      children.add(_currentAddressCard(title: 'Alamat aktif (belum disimpan)'));
    }
    if (_addresses.isEmpty) {
      children.add(
        _hintRow(
          Icons.info_outline,
          'Belum ada alamat tersimpan. Tambahkan alamat baru lewat peta agar '
          'mudah dipilih lagi.',
        ),
      );
    }
    children.addAll(_addresses.map(_savedAddressTile));
    return children;
  }

  Widget _savedAddressTile(SavedAddress address) {
    final isActive = address.alamat == _current;
    final busy = _busyId == address.id;
    final detail = address.detail;
    return _tileShell(
      highlighted: isActive,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: isActive ? _primaryGreen : const Color(0xFFF3F4F6),
          child: Icon(
            _iconForLabel(address.label),
            color: isActive ? Colors.white : _textColorMuted,
            size: 18,
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                address.label.isEmpty ? 'Alamat' : address.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (address.utama) ...[
              const SizedBox(width: 6),
              _badge('Utama', filled: false),
            ],
            if (isActive) ...[
              const SizedBox(width: 6),
              _badge('Aktif', filled: true),
            ],
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              address.alamat,
              style: GoogleFonts.plusJakartaSans(
                color: _textColorDark,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (detail != null && detail.isNotEmpty)
              Text(
                detail,
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorMuted,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        trailing: busy
            ? const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _primaryGreen,
                  ),
                ),
              )
            : IconButton(
                tooltip: 'Hapus alamat',
                onPressed: _busyId != null
                    ? null
                    : () => unawaited(_deleteSaved(address)),
                icon: const Icon(
                  Icons.delete_outline,
                  color: _textColorMuted,
                  size: 20,
                ),
              ),
        onTap: _busyId != null ? null : () => unawaited(_selectSaved(address)),
      ),
    );
  }

  /// Kartu alamat yang sedang dipakai (belum tentu tersimpan di akun).
  Widget _currentAddressCard({required String title}) {
    final profile = UserProfileManager.instance;
    final detail = profile.address.trim() == _current
        ? profile.addressDetail
        : null;
    return _tileShell(
      highlighted: true,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: const CircleAvatar(
          radius: 18,
          backgroundColor: _primaryGreen,
          child: Icon(Icons.location_on_rounded, color: Colors.white, size: 18),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorDark,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 6),
            _badge('Aktif', filled: true),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              _current.isEmpty ? 'Belum ada alamat pengiriman.' : _current,
              style: GoogleFonts.plusJakartaSans(
                color: _textColorDark,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (detail != null && detail.isNotEmpty)
              Text(
                detail,
                style: GoogleFonts.plusJakartaSans(
                  color: _textColorMuted,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        onTap: () => Navigator.pop(context),
      ),
    );
  }

  /// Bingkai kartu alamat. Memakai Material (bukan Container berwarna) agar
  /// latar & efek sentuh ListTile tetap terlihat.
  Widget _tileShell({required bool highlighted, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: highlighted ? _selectedBackground : Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: highlighted ? _primaryGreen : _borderColor,
            width: highlighted ? 1.5 : 1,
          ),
        ),
        child: child,
      ),
    );
  }

  Widget _badge(String text, {required bool filled}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: filled ? _primaryGreen : Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _primaryGreen),
      ),
      child: Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          color: filled ? Colors.white : _primaryGreen,
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _hintRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _textColorMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.plusJakartaSans(
                color: _textColorMuted,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageBox(String message, {VoidCallback? onRetry}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: _warnBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _warnBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 16, color: _warnText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.plusJakartaSans(
                color: _warnText,
                fontSize: 12,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: _warnText,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(
                'Coba lagi',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static IconData _iconForLabel(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('rumah')) return Icons.home_outlined;
    if (lower.contains('kantor') || lower.contains('kampus')) {
      return Icons.work_outline;
    }
    if (lower.contains('kos')) return Icons.bed_outlined;
    return Icons.location_on_rounded;
  }
}

/// Dialog input manual alamat kustom baru
void _showAddCustomAddressDialog(
  BuildContext context,
  Function(String newAddress)? onAddressSelected,
) {
  showDialog<void>(
    context: context,
    builder: (dialogCtx) => _ManualAddressDialog(
      onSubmit: (newAddr) {
        if (onAddressSelected != null) {
          onAddressSelected(newAddr);
        }
        if (context.mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text('Alamat pengiriman diubah ke: $newAddr'),
              backgroundColor: _primaryGreen,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
    ),
  );
}

/// Isi dialog ketik manual. Controller dimiliki State ini agar baru dibuang
/// setelah animasi tutup dialog selesai.
class _ManualAddressDialog extends StatefulWidget {
  const _ManualAddressDialog({required this.onSubmit});

  final ValueChanged<String> onSubmit;

  @override
  State<_ManualAddressDialog> createState() => _ManualAddressDialogState();
}

class _ManualAddressDialogState extends State<_ManualAddressDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    // Dibersihkan agar lolos validasi alamat pesanan di backend
    final newAddr = AddressApiService.sanitizeText(_controller.text);
    if (newAddr.length < 5) {
      setState(
        () => _errorText = 'Tulis alamat minimal 5 karakter (huruf/angka).',
      );
      return;
    }
    Navigator.pop(context);
    widget.onSubmit(newAddr);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        'Tambah Alamat Baru',
        style: GoogleFonts.plusJakartaSans(
          color: _textColorDark,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Masukkan alamat lengkap pengiriman:',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            maxLines: 2,
            maxLength: AddressApiService.maxAlamatLength,
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
            style: GoogleFonts.plusJakartaSans(
              color: _textColorDark,
              fontSize: 13,
            ),
            decoration: InputDecoration(
              hintText: 'Contoh: Jl. Ijen No. 10, Malang',
              errorText: _errorText,
              counterText: '',
              filled: true,
              fillColor: const Color(0xFFF9F8F3),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _primaryGreen, width: 1.5),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Batal',
            style: GoogleFonts.plusJakartaSans(
              color: _textColorMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryGreen,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            'Gunakan Alamat',
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
