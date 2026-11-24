package com.phonebiography.phone_biography_channels

import android.app.Activity
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodChannel

/**
 * Registers both app-local MethodChannels on **every** Flutter engine.
 *
 * WorkManager creates a fresh `FlutterEngine(context)` for the nightly job;
 * Flutter auto-registers pub.dev plugins through `GeneratedPluginRegistrant`,
 * so putting registration here (rather than in `MainActivity.configureFlutterEngine`)
 * is what makes `deviceState()`, `collectDayFacts()` and `showStoryNotification()`
 * available in the background as well as in the UI engine.
 */
class PhoneBiographyChannelsPlugin : FlutterPlugin, ActivityAware {
    private var factChannel: MethodChannel? = null
    private var notificationChannel: MethodChannel? = null
    private var factCollector: FactCollector? = null
    private var activity: Activity? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val messenger = binding.binaryMessenger
        val context = binding.applicationContext

        val collector = FactCollector(context) { activity }
        factCollector = collector
        factChannel = MethodChannel(messenger, FactCollector.CHANNEL_NAME).also {
            it.setMethodCallHandler(collector)
        }

        notificationChannel = MethodChannel(messenger, NotificationHelper.CHANNEL_NAME).also {
            it.setMethodCallHandler(NotificationHelper(context) { activity })
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        factChannel?.setMethodCallHandler(null)
        notificationChannel?.setMethodCallHandler(null)
        factCollector?.dispose()
        factChannel = null
        notificationChannel = null
        factCollector = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        activity = null
    }
}
