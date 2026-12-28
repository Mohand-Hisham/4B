package com.fourb.driver

import android.view.WindowManager.LayoutParams.FLAG_SECURE
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Document screens can't be captured, and are blank in recent apps.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fourb/secure_screen")
            .setMethodCallHandler { call, result ->
                if (call.arguments == true) {
                    window.addFlags(FLAG_SECURE)
                } else {
                    window.clearFlags(FLAG_SECURE)
                }
                result.success(null)
            }
    }
}
