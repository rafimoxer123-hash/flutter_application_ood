package com.example.flutter_application_ood

import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Dart (MapsConfig) perlu tahu apakah kunci Google Maps Android terisi:
        // dengan kunci kosong peta tidak dibuat dan diganti pesan penjelasan.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MAPS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasApiKey" ->
                        try {
                            result.success(hasMapsApiKey())
                        } catch (e: Exception) {
                            Log.w(TAG, "Meta-data kunci Maps tidak dapat dibaca", e)
                            result.error(
                                "META_DATA_UNAVAILABLE",
                                "Meta-data aplikasi tidak dapat dibaca.",
                                null,
                            )
                        }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * true bila meta-data com.google.android.geo.API_KEY (diisi dari MAPS_API_KEY
     * di android/local.properties) berisi kunci. Nilai kunci tidak pernah dicatat.
     */
    private fun hasMapsApiKey(): Boolean =
        !readApplicationInfo().metaData?.getString(MAPS_API_KEY_META_DATA).isNullOrBlank()

    private fun readApplicationInfo(): ApplicationInfo =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getApplicationInfo(
                packageName,
                PackageManager.ApplicationInfoFlags.of(PackageManager.GET_META_DATA.toLong()),
            )
        } else {
            readApplicationInfoLegacy()
        }

    // Android 12L ke bawah hanya punya varian flags Int (usang sejak API 33)
    @Suppress("DEPRECATION")
    private fun readApplicationInfoLegacy(): ApplicationInfo =
        packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA)

    private companion object {
        const val TAG = "MainActivity"
        const val MAPS_CHANNEL = "ood/maps"
        const val MAPS_API_KEY_META_DATA = "com.google.android.geo.API_KEY"
    }
}
