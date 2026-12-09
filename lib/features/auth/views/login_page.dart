import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flutter_application_ood/core/motion/motion.dart';
import 'package:flutter_application_ood/core/navigation/page_memory.dart';
import 'package:flutter_application_ood/core/navigation/page_registry.dart';
import 'package:flutter_application_ood/core/services/auth_api_service.dart';
import 'package:flutter_application_ood/core/services/google_auth_service.dart';
import 'package:flutter_application_ood/features/auth/views/widgets/google_sign_in_button.dart';
import 'package:flutter_application_ood/features/auth/viewmodels/user_profile_manager.dart';
import 'package:flutter_application_ood/features/auth/views/email_verification_page.dart';
import 'package:flutter_application_ood/features/auth/views/lupa_sandi_page.dart';
import 'package:flutter_application_ood/features/auth/views/register_page.dart';
import 'package:flutter_application_ood/features/home/views/home_page.dart';

class LoginPage extends StatefulWidget {
  /// true bila dibuka dari checkout: setelah berhasil masuk, halaman ini
  /// ditutup (kembali ke checkout, keranjang tetap ada) alih-alih ke Beranda.
  final bool returnAfterLogin;

  const LoginPage({super.key, this.returnAfterLogin = false});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Form key untuk validasi
  final _formKey = GlobalKey<FormState>();

  // Controller untuk setiap kolom input
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // State untuk toggle visibilitas kata sandi
  bool _obscurePassword = true;
  bool _isSubmitting = false;

  // Skema warna sesuai desain Pasar Oro-Oro Dowo
  static const Color _primaryGreen = Color(0xFF16392A);
  static const Color _bodyBackground = Color(0xFFF9F8F3);
  static const Color _accentOrange = Color(0xFFC67C26);
  static const Color _textColorDark = Color(0xFF1E232A);
  static const Color _textColorMuted = Color(0xFF78716C);
  static const Color _borderColor = Color(0xFFE2E0D8);

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Backend pembeli menerima email sebagai identifier.
  String? _validateIdentifier(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email wajib diisi';
    }

    final input = value.trim();

    final emailRegex = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

    if (!emailRegex.hasMatch(input)) {
      return 'Masukkan alamat email yang valid';
    }

    return null;
  }

  // Validator Kata Sandi
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi';
    }

    if (value.length < 8) {
      return 'Kata sandi minimal 8 karakter';
    }

    return null;
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();

    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final response = await AuthApiService.instance.login(
        email: _identifierController.text,
        password: _passwordController.text,
      );
      AuthApiService.instance.saveSession(response);
      final data = response['data'] as Map<String, dynamic>;
      final user = Map<String, dynamic>.from(data['user'] as Map);
      await UserProfileManager.instance.setRegisteredUser(
        name: user['nama'] as String? ?? '',
        phone: user['telepon'] as String? ?? '',
        email: user['email'] as String? ?? _identifierController.text.trim(),
      );
      if (!mounted) return;
      _continueAfterLogin();
    } on ApiException catch (error) {
      if (error.responseBody['perluVerifikasi'] == true) {
        final email =
            error.responseBody['email'] as String? ??
            _identifierController.text.trim();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EmailVerificationPage(
              email: email,
              initialResendCooldownSeconds: 0,
            ),
          ),
        );
      } else {
        _showLoginError(error.message);
      }
    } catch (error) {
      _showLoginError('Login gagal: $error');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Masuk dengan akun Google: tukar ID token ke backend (akun pembeli dibuat
  /// atau ditautkan otomatis berdasarkan email Google), lalu ke Beranda.
  Future<void> _loginWithGoogle(String idToken) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final response = await AuthApiService.instance.loginWithGoogle(idToken);
      AuthApiService.instance.saveSession(response);
      final data = response['data'] as Map<String, dynamic>;
      final user = Map<String, dynamic>.from(data['user'] as Map);
      await UserProfileManager.instance.setRegisteredUser(
        name: user['nama'] as String? ?? '',
        phone: user['telepon'] as String? ?? '',
        email: user['email'] as String? ?? '',
      );
      if (!mounted) return;
      _continueAfterLogin();
    } on ApiException catch (error) {
      _showLoginError(error.message);
      // Sesi Google dilepas agar pengguna bisa memilih akun Google lain
      await GoogleAuthService.instance.signOut();
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Setelah berhasil masuk: kembali ke checkout bila dibuka dari sana,
  /// selain itu ke Beranda (perilaku lama).
  void _continueAfterLogin() {
    if (widget.returnAfterLogin && Navigator.canPop(context)) {
      Navigator.pop(context, true);
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const HomePage()),
    );
  }

  void _showLoginError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    // Dicatat agar halaman ini dibuka kembali setelah browser di-refresh
    return RememberPage(
      name: PageNames.login,
      args: {if (widget.returnAfterLogin) 'kembali': true},
      child: Scaffold(
        backgroundColor: _bodyBackground,
        body: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ==========================================
                      // 1. HEADER SECTION
                      // ==========================================
                      Container(
                        width: double.infinity,
                        color: _primaryGreen,
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Tombol Kembali dan Logo
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () {
                                          if (Navigator.canPop(context)) {
                                            Navigator.pop(context);
                                          }
                                        },
                                        borderRadius: BorderRadius.circular(10),
                                        child: Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: const Color(0x0FFFFFFF),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: const Color(0x33FFFFFF),
                                              width: 1,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.arrow_back,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Logo & nama pasar (di layar sangat
                                    // sempit nama dipotong "…" agar tidak
                                    // meluber ke kanan)
                                    Flexible(
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          left: 12,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Transform.rotate(
                                              angle: -0.25,
                                              child: const Icon(
                                                Icons.eco_rounded,
                                                color: Color(0xFF86EFAC),
                                                size: 19,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                'Pasar Oro-Oro Dowo',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                      color: Colors.white,
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: 0.2,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 24),

                                // Aksen Garis Oranye
                                Container(
                                  width: 34,
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    color: _accentOrange,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),

                                const SizedBox(height: 14),

                                // Judul Halaman
                                Text(
                                  'Selamat Datang Kembali!',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 27,
                                    fontWeight: FontWeight.bold,
                                    height: 1.2,
                                  ),
                                ),

                                const SizedBox(height: 8),

                                // Subjudul
                                Text(
                                  'Masuk untuk mulai memesan kuliner Pasar Oro-Oro Dowo.',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: const Color(0xFFBACBC2),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w400,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // ==========================================
                      // 2. FORM BODY SECTION
                      // ==========================================
                      Expanded(
                        child: Container(
                          color: _bodyBackground,
                          child: SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 24,
                              ),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      margin: const EdgeInsets.only(bottom: 18),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF7ED),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: const Color(0xFFFED7AA),
                                        ),
                                      ),
                                      child: Text(
                                        'Masuk menggunakan akun pembeli yang terdaftar dan sudah diverifikasi.',
                                        style: GoogleFonts.plusJakartaSans(
                                          color: const Color(0xFF9A3412),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ),

                                    // Kolom Nomor HP / Email
                                    _buildFieldLabel('Email'),
                                    const SizedBox(height: 8),

                                    _buildTextField(
                                      controller: _identifierController,
                                      hintText: 'Masukkan email akun',
                                      keyboardType: TextInputType.emailAddress,
                                      validator: _validateIdentifier,
                                    ),

                                    const SizedBox(height: 18),

                                    // Kolom Kata Sandi
                                    _buildFieldLabel('Kata Sandi'),
                                    const SizedBox(height: 8),

                                    _buildTextField(
                                      controller: _passwordController,
                                      hintText: 'Masukkan kata sandi',
                                      obscureText: _obscurePassword,
                                      validator: _validatePassword,
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          color: const Color(0xFF6B7280),
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            _obscurePassword =
                                                !_obscurePassword;
                                          });
                                        },
                                      ),
                                    ),

                                    const SizedBox(height: 10),

                                    // Link Lupa Kata Sandi
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: GestureDetector(
                                        // Buka halaman atur ulang kata sandi
                                        // (email yang sudah diketik ikut terisi)
                                        onTap: () async {
                                          final email = _identifierController
                                              .text
                                              .trim()
                                              .toLowerCase();
                                          final berhasil =
                                              await Navigator.push<bool>(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      LupaSandiPage(
                                                        emailAwal: email,
                                                      ),
                                                ),
                                              );
                                          if (berhasil == true &&
                                              context.mounted) {
                                            _passwordController.clear();
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Kata sandi diubah. Silakan masuk dengan kata sandi baru.',
                                                ),
                                                duration: Duration(seconds: 3),
                                              ),
                                            );
                                          }
                                        },
                                        child: Text(
                                          'Lupa Kata Sandi?',
                                          style: GoogleFonts.plusJakartaSans(
                                            color: _accentOrange,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 22),

                                    // Tombol Masuk
                                    PressableScale(
                                      pressedScale: 0.98,
                                      enabled: !_isSubmitting,
                                      child: SizedBox(
                                        height: 48,
                                        child: ElevatedButton(
                                          onPressed: _isSubmitting
                                              ? null
                                              : _login,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: _primaryGreen,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          child: _isSubmitting
                                              ? const SizedBox.square(
                                                  dimension: 20,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: Colors.white,
                                                      ),
                                                )
                                              : Text(
                                                  'Masuk',
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        color: Colors.white,
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 22),

                                    // Pembatas
                                    Row(
                                      children: [
                                        const Expanded(
                                          child: Divider(
                                            color: Color(0xFFDEDBD2),
                                            thickness: 1,
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                          child: Text(
                                            'atau masuk dengan',
                                            style: GoogleFonts.plusJakartaSans(
                                              color: _textColorMuted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        const Expanded(
                                          child: Divider(
                                            color: Color(0xFFDEDBD2),
                                            thickness: 1,
                                          ),
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 18),

                                    // Masuk dengan akun Google
                                    GoogleSignInButton(
                                      busy: _isSubmitting,
                                      onIdToken: _loginWithGoogle,
                                      onError: _showLoginError,
                                    ),

                                    const SizedBox(height: 22),

                                    // Tautan ke Halaman Daftar
                                    Center(
                                      child: GestureDetector(
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const RegisterPage(),
                                            ),
                                          );
                                        },
                                        child: RichText(
                                          text: TextSpan(
                                            text: 'Belum punya akun? ',
                                            style: GoogleFonts.plusJakartaSans(
                                              color: const Color(0xFF4B5563),
                                              fontSize: 13,
                                            ),
                                            children: [
                                              TextSpan(
                                                text: 'Daftar Sekarang',
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                      color: _textColorDark,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      decoration: TextDecoration
                                                          .underline,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Spacer untuk footer
                                    const Spacer(),
                                    const SizedBox(height: 32),

                                    // Footer Slogan
                                    Column(
                                      children: [
                                        Text(
                                          'Dari pasar, untuk kamu.',
                                          style: GoogleFonts.plusJakartaSans(
                                            color: _primaryGreen,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Pasar Oro-Oro Dowo · Malang',
                                          style: GoogleFonts.plusJakartaSans(
                                            color: _textColorMuted,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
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
        ),
      ),
    );
  }

  // Helper Widget: Label Kolom Input
  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.plusJakartaSans(
        color: _textColorDark,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  // Helper Widget: Input Text Field dengan Validator
  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      style: GoogleFonts.plusJakartaSans(color: _textColorDark, fontSize: 13.5),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: GoogleFonts.plusJakartaSans(
          color: const Color(0xFF9CA3AF),
          fontSize: 13.5,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        suffixIcon: suffixIcon,
        errorStyle: GoogleFonts.plusJakartaSans(
          fontSize: 11.5,
          color: Colors.red.shade700,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _borderColor, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _primaryGreen, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.red, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
      ),
    );
  }
}
