// Penyimpanan per tab browser (window.sessionStorage).
//
// Dipakai agar halaman terakhir dan sesi login tetap ada saat browser
// di-refresh, tetapi hilang saat tab/browser ditutup (lebih aman daripada
// localStorage untuk token). Di Android/iOS/desktop semua fungsi tidak
// melakukan apa-apa, jadi perilaku aplikasi native tidak berubah.
export 'browser_session_storage_stub.dart'
    if (dart.library.js_interop) 'browser_session_storage_web.dart';
