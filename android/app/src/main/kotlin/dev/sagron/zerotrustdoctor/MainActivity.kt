package dev.sagron.zerotrustdoctor

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

// FlutterFragmentActivity, as in the other Zero-Trust apps: the shared
// core's unlock prompt needs it the day Doctor gets an account.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val health = DeviceHealth(applicationContext)
        // Read by lib/app/android_probe.dart. Off the main thread, so the
        // screen never waits for it.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zt_doctor/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "read" -> thread {
                        val outcome = runCatching { health.read() }
                        runOnUiThread {
                            outcome.fold(
                                { result.success(it) },
                                { result.error("read_failed", it.toString(), null) },
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
