// Memuat Maps JavaScript API (hanya di web).
//
// Di web, <script> Google Maps disisipkan sekali saat peta pertama kali
// dibutuhkan, memakai kunci browser dari backend (GET /api/public/maps-config),
// jadi kunci tidak perlu ditulis di web/index.html. Di Android/iOS/desktop
// fungsi-fungsi ini tidak melakukan apa-apa (kunci Android ada di manifest).
export 'maps_script_loader_stub.dart'
    if (dart.library.js_interop) 'maps_script_loader_web.dart';
