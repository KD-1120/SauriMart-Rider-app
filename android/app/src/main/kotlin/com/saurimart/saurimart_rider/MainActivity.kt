package com.saurimart.saurimart_rider

import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.StatFs
import android.view.ViewGroup
import android.widget.FrameLayout
import com.google.android.gms.maps.MapView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Free space for offline region downloads (lib/services/device_storage.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "saurimart/storage")
            .setMethodCallHandler { call, result ->
                if (call.method != "freeBytes") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")
                if (path.isNullOrEmpty()) {
                    result.error("BAD_PATH", "A directory path is required", null)
                    return@setMethodCallHandler
                }
                try {
                    result.success(StatFs(path).availableBytes)
                } catch (e: IllegalArgumentException) {
                    result.error("UNAVAILABLE", e.message, null)
                }
            }
        // Facts for the map diagnostics panel (lib/shared/widgets/sauri_map.dart).
        // Never returns the API key itself: only whether it is present and its length.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "saurimart/map_diagnostics")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "info" -> try {
                        result.success(mapDiagnostics())
                    } catch (e: Exception) {
                        result.error("UNAVAILABLE", e.message, null)
                    }
                    "probe" -> probeNativeMap(result)
                    "log" -> Thread {
                        val lines = try { mapLog() } catch (e: Exception) { listOf("log unavailable: ${e.message}") }
                        Handler(Looper.getMainLooper()).post { result.success(lines) }
                    }.start()
                    else -> result.notImplemented()
                }
            }
    }

    private fun mapDiagnostics(): Map<String, Any?> {
        val pm = packageManager
        val meta = pm.getApplicationInfo(packageName, PackageManager.GET_META_DATA).metaData
        val key = meta?.getString("com.google.android.geo.API_KEY").orEmpty()
        val gms = try {
            pm.getPackageInfo("com.google.android.gms", 0).versionName
        } catch (e: PackageManager.NameNotFoundException) {
            null
        }
        return mapOf(
            "package" to packageName,
            "apiKeyPresent" to key.isNotEmpty(),
            "apiKeyLength" to key.length,
            "apiKeyLooksValid" to key.startsWith("AIza"),
            "impellerBackend" to meta?.getString("io.flutter.embedding.android.ImpellerBackend"),
            "signingSha1" to signingSha1(),
            "playServices" to gms,
            "device" to "${Build.MANUFACTURER} ${Build.MODEL}",
            "android" to "${Build.VERSION.RELEASE} (SDK ${Build.VERSION.SDK_INT})",
        )
    }

    /**
     * Creates a plain Google MapView outside Flutter and reports whether it
     * becomes ready. Ready here but not in Flutter points at the platform-view
     * embedding; never ready points at the Maps SDK, key or device.
     */
    private fun probeNativeMap(result: MethodChannel.Result) {
        val started = System.currentTimeMillis()
        val root = window.decorView as ViewGroup
        val view = MapView(this)
        var done = false
        fun finish(message: String) {
            if (done) return
            done = true
            try {
                view.onPause(); view.onStop(); view.onDestroy()
                root.removeView(view)
            } catch (_: Exception) {}
            result.success(message)
        }
        try {
            view.onCreate(null)
            view.onStart()
            view.onResume()
            root.addView(view, FrameLayout.LayoutParams(4, 4))
            view.getMapAsync { finish("ready after ${System.currentTimeMillis() - started} ms") }
        } catch (e: Throwable) {
            finish("ERROR ${e.javaClass.simpleName}: ${e.message}")
            return
        }
        Handler(Looper.getMainLooper()).postDelayed({ finish("NOT ready after 20 s") }, 20_000)
    }

    /** This app's own recent log lines about maps, navigation, views and errors. */
    private fun mapLog(): List<String> {
        val proc = ProcessBuilder("logcat", "-d", "-v", "time", "-t", "3000", "--pid=${Process.myPid()}")
            .redirectErrorStream(true).start()
        val pattern = Regex("(?i)maps|navigation|gms|mapview|platformview|platform_view|surface|vulkan|opengl|egl|impeller|exception|fatal|denied|authoriz|api key|SauriMap|google_navigation| E/| F/")
        val lines = proc.inputStream.bufferedReader().readLines().filter { pattern.containsMatchIn(it) }
        proc.waitFor()
        // Strip bearer tokens and keys if any line happens to carry one.
        val secret = Regex("""(?i)(bearer\s+|key=|AIza)[A-Za-z0-9._\-]+""")
        return lines.takeLast(150).map { it.replace(secret, "\$1[hidden]").take(400) }
    }

    private fun signingSha1(): String? {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                .signingInfo?.apkContentsSigners
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES).signatures
        }
        val cert = signatures?.firstOrNull() ?: return null
        return MessageDigest.getInstance("SHA-1").digest(cert.toByteArray())
            .joinToString(":") { "%02X".format(it) }
    }
}
