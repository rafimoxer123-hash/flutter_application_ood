import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';
import 'package:flutter_application_ood/features/home/views/home_page.dart';

class EmailVerificationPage extends StatefulWidget {
  final String email;
  final String initialMode;
  final String name;
  final String phone;
  final int expiryMinutes;
  final int initialResendCooldownSeconds;

  const EmailVerificationPage({
    super.key,
    required this.email,
    this.initialMode = 'email',
    this.name = '',
    this.phone = '',
    this.expiryMinutes = 10,
    this.initialResendCooldownSeconds = 60,
  });

  @override
  State<EmailVerificationPage> createState() => _EmailVerificationPageState();
}

class _EmailVerificationPageState extends State<EmailVerificationPage> {
  final _codeController = TextEditingController();
  bool _isVerifying = false;
  bool _isResending = false;
  late int _resendSeconds;
  Timer? _cooldownTimer;

  static const _primaryGreen = Color(0xFF16392A);

  @override
  void initState() {
    super.initState();
    _resendSeconds = widget.initialResendCooldownSeconds;
    _startCooldown();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    if (_resendSeconds <= 0) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_resendSeconds > 0) _resendSeconds--;
      });
      if (_resendSeconds == 0) timer.cancel();
    });
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _showMessage('Masukkan kode verifikasi 6 digit.');
      return;
    }

    setState(() => _isVerifying = true);
    try {
      final response = await AuthApiService.instance.verifyEmail(
        email: widget.email,
        code: code,
      );
      AuthApiService.instance.saveSession(response);
      final data = response['data'] as Map<String, dynamic>;
      final user = Map<String, dynamic>.from(data['user'] as Map);
      await UserProfileManager.instance.setRegisteredUser(
        name: user['nama'] as String? ?? widget.name,
        phone: user['telepon'] as String? ?? widget.phone,
        email: user['email'] as String? ?? widget.email,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomePage()),
        (_) => false,
      );
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Verifikasi gagal. Periksa koneksi lalu coba lagi.');
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _isResending = true);
    try {
      final response = await AuthApiService.instance.resendVerification(
        widget.email,
      );
      final data = response['data'];
      final mode = data is Map ? data['mode'] as String? ?? 'email' : 'email';
      _resendSeconds = 60;
      _startCooldown();
      if (!mounted) return;
      setState(() {});
      _showMessage(
        mode == 'log'
            ? 'Kode dibuat. Periksa log backend untuk kode pengembangan.'
            : 'Kode verifikasi dikirim ulang ke ${widget.email}.',
      );
    } on ApiException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final developmentMode = widget.initialMode == 'log';
    // Dicatat agar halaman ini dibuka kembali setelah browser di-refresh
    return RememberPage(
      name: PageNames.emailVerification,
      args: {
        'email': widget.email,
        'mode': widget.initialMode,
        'name': widget.name,
        'phone': widget.phone,
        'expiryMinutes': widget.expiryMinutes,
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF9F8F3),
        appBar: AppBar(
          backgroundColor: _primaryGreen,
          foregroundColor: Colors.white,
          title: const Text('Verifikasi Email'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 28),
            const Icon(
              Icons.mark_email_read_outlined,
              color: _primaryGreen,
              size: 64,
            ),
            const SizedBox(height: 20),
            Text(
              'Masukkan kode verifikasi',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold, color: _primaryGreen),
            ),
            const SizedBox(height: 10),
            Text(
              'Kode 6 digit dikirim ke ${widget.email}. Kode berlaku ${widget.expiryMinutes} menit.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54, height: 1.5),
            ),
            if (developmentMode) ...[
              const SizedBox(height: 14),
              const Text(
                'Mode pengembangan: cek terminal backend untuk melihat kode.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF9A3412), fontSize: 12),
              ),
            ],
            const SizedBox(height: 28),
            TextField(
              controller: _codeController,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(
                labelText: 'Kode verifikasi',
                hintText: '123456',
                counterText: '',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            PressableScale(
              pressedScale: 0.98,
              enabled: !_isVerifying,
              child: SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _isVerifying ? null : _verify,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryGreen,
                    foregroundColor: Colors.white,
                  ),
                  child: _isVerifying
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Verifikasi dan Masuk'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _isResending || _resendSeconds > 0 ? null : _resend,
              child: _isResending
                  ? const Text('Mengirim ulang...')
                  : Text(
                      _resendSeconds > 0
                          ? 'Kirim ulang kode ($_resendSeconds dtk)'
                          : 'Kirim ulang kode',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
