import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/core/services/google_auth_service.dart';
import 'package:flutter_application_ood/features/auth/views/widgets/google_web_button.dart';

/// Tombol "Masuk dengan Google".
///
/// Menyiapkan Google Sign-In, lalu menampilkan tombol resmi Google (web) atau
/// tombol biasa (Android/iOS). Saat pengguna memilih akun, [onIdToken]
/// dipanggil dengan ID token; galat dikirim ke [onError].
class GoogleSignInButton extends StatefulWidget {
  final Future<void> Function(String idToken) onIdToken;
  final void Function(String message) onError;

  /// true selama halaman sedang memproses login (tombol dinonaktifkan)
  final bool busy;

  const GoogleSignInButton({
    super.key,
    required this.onIdToken,
    required this.onError,
    this.busy = false,
  });

  @override
  State<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<GoogleSignInButton> {
  final _service = GoogleAuthService.instance;
  late Future<bool> _ready;
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<String>? _errorSub;

  @override
  void initState() {
    super.initState();
    _ready = _service.ensureInitialized();
    _tokenSub = _service.idTokens.listen((token) {
      if (mounted && !widget.busy) widget.onIdToken(token);
    });
    _errorSub = _service.errors.listen((message) {
      if (mounted) widget.onError(message);
    });
  }

  @override
  void dispose() {
    _tokenSub?.cancel();
    _errorSub?.cancel();
    super.dispose();
  }

  void _retry() => setState(() => _ready = _service.ensureInitialized());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _ready,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 44,
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        if (snapshot.data != true) {
          return Column(
            children: [
              Text(
                _service.unavailableReason ??
                    'Masuk dengan Google tidak tersedia.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF78716C),
                  fontSize: 12,
                ),
              ),
              TextButton(onPressed: _retry, child: const Text('Coba lagi')),
            ],
          );
        }

        final Widget button = kIsWeb
            ? SizedBox(height: 44, child: Center(child: buildGoogleWebButton()))
            : SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: widget.busy ? null : _service.signInNative,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFE2E0D8)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'G',
                        style: GoogleFonts.roboto(
                          color: const Color(0xFF4285F4),
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Masuk dengan Google',
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF1E232A),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );

        // Saat login sedang diproses, tombol (termasuk tombol web) tidak bisa diklik
        return AbsorbPointer(
          absorbing: widget.busy,
          child: Opacity(opacity: widget.busy ? 0.5 : 1, child: button),
        );
      },
    );
  }
}
