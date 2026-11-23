package com.phonebiography.phone_biography

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * One-shot "story ready" notifications on `com.phonebiography/notifications`.
 *
 * Deliberately tiny: a low-importance channel and a single auto-cancelled
 * notification whose tap reopens MainActivity. There is no foreground service,
 * no all-day/persistent notification, and no error notification for skipped
 * nights — [showStoryNotification] is called only after a story was archived.
 */
class NotificationHelper(
    private val context: Context,
    private val activity: Activity? = context as? Activity,
) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL_NAME = "com.phonebiography/notifications"
        private const val CHANNEL_ID = "phone_biography_stories"
        private const val CHANNEL_NAME_VISIBLE = "Stories"
        private const val NOTIFICATION_ID = 1
        private const val REQUEST_CODE_NOTIFICATIONS = 42
        private const val METHOD_SHOW = "showStoryNotification"
        private const val METHOD_REQUEST_PERMISSION = "requestPermission"
        private const val ARG_TITLE = "title"
        private const val ARG_BODY = "body"

        fun register(engine: FlutterEngine, activity: Activity) {
            MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
                .setMethodCallHandler(
                    NotificationHelper(activity.applicationContext, activity),
                )
        }
    }

    private val appContext: Context = context.applicationContext

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_REQUEST_PERMISSION -> {
                requestPermission()
                result.success(null)
            }
            METHOD_SHOW -> {
                val title = call.argument<String>(ARG_TITLE) ?: "Phone Biography"
                val body = call.argument<String>(ARG_BODY) ?: "Your story is ready."
                showStoryNotification(title, body)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Asks for POST_NOTIFICATIONS once, after onboarding consent is answered. */
    fun requestPermission() {
        val currentActivity = activity ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (currentActivity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        currentActivity.requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE_NOTIFICATIONS,
        )
    }

    /** Shows the single story-ready notification; no-ops without permission. */
    fun showStoryNotification(title: String, body: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            appContext.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        createChannel()
        val manager =
            appContext.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return
        val notification = Notification.Builder(appContext, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(openAppIntent())
            .setAutoCancel(true)
            .build()
        manager.notify(NOTIFICATION_ID, notification)
    }

    private fun createChannel() {
        val manager =
            appContext.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME_VISIBLE,
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "One notification when tonight's story is ready."
        }
        manager.createNotificationChannel(channel)
    }

    private fun openAppIntent(): PendingIntent {
        val intent = Intent(appContext, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        return PendingIntent.getActivity(
            appContext,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
