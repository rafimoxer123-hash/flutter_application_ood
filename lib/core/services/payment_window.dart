// Jendela halaman pembayaran Midtrans Snap.
//
// Web: browser hanya mengizinkan tab baru yang dibuka langsung dari ketukan
// pembeli. Karena itu PaymentWindow.open() WAJIB dipanggil sinkron di dalam
// handler ketukan, sebelum await apa pun. Tab kosong itu menampilkan
// "Menyiapkan halaman pembayaran…" lalu diarahkan ke halaman Snap
// (navigate) setelah server selesai membuat sesi pembayaran. Bila browser
// tetap memblokirnya, opened bernilai false. `opener` tab itu dikosongkan
// begitu dibuka, agar halaman pembayaran/bank tidak bisa mengarahkan tab toko.
//
// Android/iOS/desktop: open() hanya menyiapkan pegangan. navigate() membuka
// halaman di browser dalam aplikasi (Custom Tabs/SFSafariViewController),
// atau di browser biasa bila tidak tersedia.
//
// Pola pemakaian:
// ```dart
// void _onPayPressed() {
//   final window = PaymentWindow.open(); // sinkron, sebelum await
//   unawaited(_pay(window));
// }
//
// Future<void> _pay(PaymentWindow window) async {
//   try {
//     final session = await OrderManager.instance.startPayment(kode);
//     if (!await window.navigate(session.redirectUrl)) window.close();
//   } catch (_) {
//     window.close(); // tutup tab kosong bila gagal
//   }
// }
// ```
export 'payment_window_stub.dart'
    if (dart.library.js_interop) 'payment_window_web.dart';
