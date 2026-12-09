import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/features/auth/views/email_verification_page.dart';

/// Atur ulang kata sandi dalam dua langkah:
/// (1) masukkan email → kode 6 angka dikirim ke email (POST /api/buyer/forgot);
/// (2) masukkan kode dan kata sandi baru (POST /api/buyer/reset).
/// Setelah berhasil, halaman menutup dengan hasil true.
///
/// Dipindahkan dari lib/views/lupa_sandi_page.dart (branch backup-lokal) ke
/// struktur features/ dan AuthApiService yang dipakai sekarang.
class LupaSandiPage extends StatefulWidget {
  final String emailAwal;

  const LupaSandiPage({super.key, this.emailAwal = ''});

  @override
  State<LupaSandiPage> createState() => _LupaSandiPageState();
}

class _LupaSandiPageState extends State<LupaSandiPage> {
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _bodyBackground = Color(0xFFF9F8F3);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE2E0D8);
  static const int _jedaKirim = 60;

  late final TextEditingController _email = TextEditingController(
    text: widget.emailAwal,
  );
  final TextEditingController _kode = TextEditingController();
  final TextEditingController _sandi = TextEditingController();
  final TextEditingController _ulangSandi = TextEditingController();
  Timer? _timer;
  int _sisaDetik = 0;
  bool _langkahKode = false;
  bool _proses = false;
  bool _lihatSandi = false;
  Map<String, String> _errors = {};
  String? _info;

  /// Galat dari server (mis. jeda kirim ulang, batas per jam). Ditampilkan di kedua langkah.
  String? _galatUmum;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _kode.dispose();
    _sandi.dispose();
    _ulangSandi.dispose();
    super.dispose();
  }

  void _mulaiHitungMundur([int detik = _jedaKirim]) {
    _timer?.cancel();
    setState(() => _sisaDetik = detik);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _sisaDetik = _sisaDetik > 0 ? _sisaDetik - 1 : 0);
      if (_sisaDetik == 0) t.cancel();
    });
  }

  bool get _emailValid =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(_email.text.trim());

  /// Galat per kolom dari backend ({errors: {email|kode|password: pesan}}).
  static Map<String, String> _kolomGalat(ApiException e) {
    final errors = e.responseBody['errors'];
    if (errors is! Map) return {};
    return {
      for (final entry in errors.entries)
        if (entry.value is String) '${entry.key}': entry.value as String,
    };
  }

  Future<void> _kirimKode() async {
    FocusScope.of(context).unfocus();
    if (_proses) return;
    if (!_emailValid) {
      setState(() => _errors = {'email': 'Format email tidak valid.'});
      return;
    }
    setState(() {
      _proses = true;
      _errors = {};
      _info = null;
      _galatUmum = null;
    });
    try {
      await AuthApiService.instance.forgotPassword(_email.text);
      if (!mounted) return;
      setState(() {
        _langkahKode = true;
        _info = 'Kode sudah dikirim ke emailmu. Periksa juga folder spam.';
      });
      _mulaiHitungMundur();
    } on ApiException catch (e) {
      if (!mounted) return;
      // Email terdaftar tetapi belum diverifikasi: lanjutkan ke verifikasi pendaftaran
      if (e.responseBody['perluVerifikasi'] == true) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => EmailVerificationPage(
              email:
                  e.responseBody['email'] as String? ??
                  _email.text.trim().toLowerCase(),
              initialResendCooldownSeconds: 0,
            ),
          ),
        );
        return;
      }
      setState(() {
        _errors = {'email': e.message};
        _galatUmum = e.message;
      });
      // Jeda belum habis di server: ikuti sisa detik yang disebut server
      final sisa = RegExp(r'Tunggu (\d+) detik')
          .firstMatch(e.message)
          ?.group(1);
      if (e.statusCode == 429 && sisa != null) {
        _mulaiHitungMundur(int.parse(sisa));
      }
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  bool _sandiKuat(String v) =>
      v.length >= 8 &&
      RegExp(r'[A-Za-z]').hasMatch(v) &&
      RegExp(r'\d').hasMatch(v) &&
      RegExp(r'[^A-Za-z0-9\s]').hasMatch(v);

  Future<void> _aturUlang() async {
    FocusScope.of(context).unfocus();
    if (_proses) return;
    final e = <String, String>{};
    if (_kode.text.trim().length != 6) {
      e['kode'] = 'Masukkan 6 angka kode dari email.';
    }
    if (!_sandiKuat(_sandi.text)) {
      e['password'] = 'Minimal 8 karakter dengan huruf, angka, dan karakter khusus (mis. ! @ #).';
    }
    // Kata sandi baru diketik dua kali agar salah ketik (kolom tersembunyi) tidak lolos
    if (_ulangSandi.text != _sandi.text) {
      e['ulang'] = 'Kata sandi tidak sama. Ketik ulang kata sandi baru.';
    }
    setState(() => _errors = e);
    if (e.isNotEmpty) return;

    setState(() {
      _proses = true;
      _info = null;
    });
    try {
      await AuthApiService.instance.resetPassword(
        email: _email.text,
        code: _kode.text,
        password: _sandi.text,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (err) {
      if (!mounted) return;
      final kolom = _kolomGalat(err);
      setState(() {
        _errors = kolom.isNotEmpty ? kolom : {'kode': err.message};
        _galatUmum = null;
      });
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  InputDecoration _dekor(String hint, {String? error, Widget? suffix}) =>
      InputDecoration(
        hintText: hint,
        errorText: error,
        errorMaxLines: 3,
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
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
      );

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      t,
      style: GoogleFonts.plusJakartaSans(
        color: _textColorDark,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _tombol(String teks, VoidCallback? onPressed) => PressableScale(
    pressedScale: 0.98,
    enabled: !_proses && onPressed != null,
    child: SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: _proses ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryGreen,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: _proses
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                teks,
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Diingat agar refresh browser kembali ke halaman ini (langkah 1, email terisi)
    return RememberPage(
      name: PageNames.lupaSandi,
      args: {'email': _email.text.trim()},
      child: Scaffold(
        backgroundColor: _bodyBackground,
        appBar: AppBar(
          backgroundColor: _primaryGreen,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text(
            'Lupa Kata Sandi',
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
                children: [
                  const Icon(
                    Icons.lock_reset_rounded,
                    size: 52,
                    color: _primaryGreen,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _langkahKode
                        ? 'Buat kata sandi baru'
                        : 'Atur ulang kata sandi',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorDark,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _langkahKode
                        ? 'Masukkan kode 6 angka yang dikirim ke\n${_email.text.trim()} dan kata sandi barumu.'
                        : 'Masukkan email akun pembeli-mu. Kami akan mengirim kode untuk mengatur ulang kata sandi.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: _textColorMuted,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (!_langkahKode) ...[
                    _label('Email'),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofocus: true,
                      onSubmitted: (_) => _kirimKode(),
                      onChanged: (_) {
                        if (_errors.isNotEmpty) setState(() => _errors = {});
                      },
                      decoration: _dekor(
                        'nama@email.com',
                        error: _errors['email'],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _tombol('Kirim Kode', _kirimKode),
                  ] else ...[
                    _label('Kode dari email'),
                    TextField(
                      controller: _kode,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorDark,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 10,
                      ),
                      onChanged: (_) {
                        if (_errors.containsKey('kode')) {
                          setState(
                            () => _errors = Map.of(_errors)..remove('kode'),
                          );
                        }
                      },
                      decoration: _dekor(
                        '------',
                        error: _errors['kode'],
                      ).copyWith(counterText: ''),
                    ),
                    const SizedBox(height: 16),
                    _label('Kata sandi baru'),
                    TextField(
                      controller: _sandi,
                      obscureText: !_lihatSandi,
                      onSubmitted: (_) => _aturUlang(),
                      onChanged: (_) {
                        if (_errors.containsKey('password')) {
                          setState(
                            () => _errors = Map.of(_errors)..remove('password'),
                          );
                        }
                      },
                      decoration: _dekor(
                        'Minimal 8 karakter',
                        error: _errors['password'],
                        suffix: IconButton(
                          icon: Icon(
                            _lihatSandi
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 20,
                          ),
                          onPressed: () =>
                              setState(() => _lihatSandi = !_lihatSandi),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Gunakan huruf, angka, dan karakter khusus (mis. ! @ #).',
                      style: GoogleFonts.plusJakartaSans(
                        color: _textColorMuted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _label('Ulangi kata sandi baru'),
                    TextField(
                      controller: _ulangSandi,
                      obscureText: !_lihatSandi,
                      onSubmitted: (_) => _aturUlang(),
                      onChanged: (_) {
                        if (_errors.containsKey('ulang')) {
                          setState(
                            () => _errors = Map.of(_errors)..remove('ulang'),
                          );
                        }
                      },
                      decoration: _dekor(
                        'Ketik sekali lagi',
                        error: _errors['ulang'],
                      ),
                    ),
                    if (_info != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _info!,
                        style: GoogleFonts.plusJakartaSans(
                          color: _primaryGreen,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (_galatUmum != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _galatUmum!,
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.red.shade700,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    _tombol('Ubah Kata Sandi', _aturUlang),
                    const SizedBox(height: 10),
                    Center(
                      child: _sisaDetik > 0
                          ? Text(
                              'Kirim ulang kode dalam $_sisaDetik detik',
                              style: GoogleFonts.plusJakartaSans(
                                color: _textColorMuted,
                                fontSize: 12.5,
                              ),
                            )
                          : TextButton(
                              onPressed: _proses ? null : _kirimKode,
                              child: Text(
                                'Kirim ulang kode',
                                style: GoogleFonts.plusJakartaSans(
                                  color: _primaryGreen,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                    ),
                    Center(
                      child: TextButton(
                        onPressed: () => setState(() {
                          _langkahKode = false;
                          _errors = {};
                          _info = null;
                          _galatUmum = null;
                        }),
                        child: Text(
                          'Salah email? Ubah email',
                          style: GoogleFonts.plusJakartaSans(
                            color: _textColorMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
