// Tombol resmi Google untuk web (GIS renderButton). Di platform lain tidak
// dipakai; conditional import mencegah google_sign_in_web ikut dikompilasi.
export 'google_web_button_stub.dart'
    if (dart.library.js_interop) 'google_web_button_web.dart';
