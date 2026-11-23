package com.phonebiography.phone_biography

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        FactCollectorPlugin.register(flutterEngine, this)
        NotificationHelper.register(flutterEngine, this)
    }
}
