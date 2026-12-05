package com.phonebiography.phone_biography_channels

import android.app.Activity
import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.BatteryManager
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeParseException
import java.util.Calendar
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Collects one local calendar day of coarse facts for the Dart facts channel.
 *
 * Timed usage events are only ever held in a local list while the result map is
 * built; they are cleared immediately and never written to storage.
 *
 * The channel itself is registered by [PhoneBiographyChannelsPlugin] on every
 * engine, so this class is only the handler.
 */
class FactCollector(
    private val context: Context,
    private val activityProvider: () -> Activity?,
) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL_NAME = "com.phonebiography/facts"
        private const val ARG_DAY_KEY = "dayKey"
        private const val METHOD_COLLECT_DAY_FACTS = "collectDayFacts"
        private const val METHOD_HAS_USAGE_ACCESS = "hasUsageAccess"
        private const val METHOD_OPEN_USAGE_SETTINGS = "openUsageSettings"
        private const val METHOD_OPEN_BATTERY_SETTINGS = "openBatteryOptimizationSettings"
        private const val METHOD_DEVICE_STATE = "deviceState"
        private const val MINUTES_PER_DAY = 24 * 60
    }

    private val worker = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "phone-biography-facts")
    }

    // Only coarse, in-memory baselines are retained between calls, never timed events.
    private var lastStepCount: Float? = null
    private var lastStepSampleMillis: Long = 0L

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        worker.execute {
            try {
                when (call.method) {
                    METHOD_COLLECT_DAY_FACTS -> {
                        val dayKey = call.argument<String>(ARG_DAY_KEY)
                        if (dayKey == null) {
                            result.error("INVALID_ARGUMENT", "dayKey is required", null)
                        } else {
                            result.success(collectDayFacts(dayKey))
                        }
                    }
                    METHOD_HAS_USAGE_ACCESS -> result.success(hasUsageAccess())
                    METHOD_OPEN_USAGE_SETTINGS -> {
                        openUsageSettings()
                        result.success(null)
                    }
                    METHOD_OPEN_BATTERY_SETTINGS -> {
                        result.success(openBatteryOptimizationSettings())
                    }
                    METHOD_DEVICE_STATE -> result.success(deviceState())
                    else -> result.notImplemented()
                }
            } catch (error: DateTimeParseException) {
                result.error("INVALID_DAY_KEY", error.message, null)
            } catch (error: SecurityException) {
                result.error("PERMISSION_DENIED", error.message, null)
            } catch (error: Exception) {
                result.error("FACT_COLLECTION_FAILED", error.message, null)
            }
        }
    }

    /** Releases the collector thread when the engine is torn down. */
    fun dispose() {
        worker.shutdown()
    }

    /** Builds the exact JSON shape consumed by `DayFacts.fromJson`. */
    fun collectDayFacts(dayKey: String): Map<String, Any?> {
        val zone = ZoneId.systemDefault()
        val day = LocalDate.parse(dayKey)
        val dayStart = day.atStartOfDay(zone).toInstant().toEpochMilli()
        val dayEnd = day.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
        val now = System.currentTimeMillis()

        val rawEvents = mutableListOf<UsageEvent>()
        val calendar = Calendar.getInstance()
        var screenOnMillis = 0L
        var screenOnStart: Long? = null
        var hasUsageData = false

        if (hasUsageAccess()) {
            val usageStats =
                context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
            val query = usageStats?.queryEvents(dayStart, dayEnd)
            try {
                while (query?.hasNextEvent() == true) {
                    val native = UsageEvents.Event()
                    query.getNextEvent(native)
                    hasUsageData = true
                    calendar.timeInMillis = native.timeStamp
                    when (native.eventType) {
                        UsageEvents.Event.ACTIVITY_RESUMED -> rawEvents.add(
                            RawEvent(
                                calendar.get(Calendar.HOUR_OF_DAY),
                                rawEvents.size,
                                UsageEventAggregator.FOREGROUND,
                            ),
                        )
                        UsageEvents.Event.ACTIVITY_PAUSED,
                        UsageEvents.Event.ACTIVITY_STOPPED,
                        -> rawEvents.add(
                            RawEvent(
                                calendar.get(Calendar.HOUR_OF_DAY),
                                rawEvents.size,
                                UsageEventAggregator.BACKGROUND,
                            ),
                        )
                        UsageEvents.Event.SCREEN_INTERACTIVE -> {
                            if (screenOnStart == null) screenOnStart = native.timeStamp
                        }
                        UsageEvents.Event.SCREEN_NON_INTERACTIVE -> {
                            val start = screenOnStart
                            if (start != null) {
                                screenOnMillis += (native.timeStamp - start).coerceAtLeast(0L)
                                screenOnStart = null
                            }
                        }
                    }
                }
            } catch (_: SecurityException) {
                // Without usage access all timed facts stay at their zero defaults.
            }
        }

        // PowerManager closes an interactive interval that is still open at query time.
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val openScreenStart = screenOnStart
        if (openScreenStart != null &&
            day == LocalDate.now(zone) &&
            powerManager?.isInteractive == true
        ) {
            screenOnMillis += (minOf(now, dayEnd) - openScreenStart).coerceAtLeast(0L)
        }

        val pickups = UsageEventAggregator.aggregatePickups(rawEvents)
        val busiestPhase = busiestPhase(UsageEventAggregator.aggregatePickupHours(rawEvents))
        rawEvents.clear()

        val screenOnMinutes = (screenOnMillis / 60_000L).toInt().coerceIn(0, MINUTES_PER_DAY)
        val battery = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = battery?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
        val batteryLevel =
            if (level >= 0 && scale > 0) (level * 100 / scale).coerceIn(0, 100) else 0
        val plugged = isPluggedIn(battery)

        return mapOf(
            "dayKey" to dayKey,
            "pickups" to pickups,
            "screenOnMinutes" to screenOnMinutes,
            "screenOffMinutes" to UsageEventAggregator.screenOffMinutes(
                screenOnMinutes,
                hasUsageData,
            ),
            // No face-down history is available without all-day sensor collection.
            "faceDownMinutes" to 0,
            "movingMinutes" to movementMinutes(dayStart, dayEnd, now),
            "lightBucket" to coarseLightBucket(readSensorValue(Sensor.TYPE_LIGHT)),
            "batteryLevel" to batteryLevel,
            "wasCharging" to plugged,
            "busiestPhase" to busiestPhase,
        )
    }

    /**
     * Live device signals for the nightly gate.
     *
     * Charging comes from the same sticky battery broadcast used for facts,
     * idle from PowerManager, and Wi-Fi from the active network's transport.
     * ACCESS_NETWORK_STATE is declared by the host app (M1) because reading the
     * active network requires it. All three values are sampled at call time and
     * never persisted.
     */
    fun deviceState(): Map<String, Any?> {
        val battery = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val connectivity =
            context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        val capabilities = connectivity?.activeNetwork
            ?.let { connectivity.getNetworkCapabilities(it) }
        return mapOf(
            "isCharging" to isPluggedIn(battery),
            "isIdle" to (powerManager?.isInteractive == false),
            "isWifi" to (capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true),
        )
    }

    /** Charging state from the sticky battery broadcast, or false when absent. */
    private fun isPluggedIn(battery: android.content.Intent?): Boolean =
        (battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0) != 0

    /** True when the user has granted Android usage access to this app. */
    fun hasUsageAccess(): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager
            ?: return false
        val mode = appOps.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            Process.myUid(),
            context.packageName,
        )
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /** Opens the system screen where the user can grant usage access. */
    fun openUsageSettings() {
        val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            context.startActivity(intent)
        } catch (_: ActivityNotFoundException) {
            // Some devices have no such settings screen; nothing else to do.
        }
    }

    /**
     * Opens this app's battery settings so the owner can switch between
     * Optimized and Unrestricted.
     *
     * The first intent is the battery-optimization settings screen for this
     * package; devices without it fall back to App info, whose Battery row
     * leads to the same choice. Returns true when an intent was handed to
     * the system. The launch must happen on the UI thread, so the worker
     * calling this waits briefly for the outcome. The one-shot exemption
     * dialog is deliberately not used: it does nothing once the app is
     * exempt and cannot undo an exemption.
     */
    fun openBatteryOptimizationSettings(): Boolean {
        val activity = activityProvider()
        val latch = CountDownLatch(1)
        val launched = AtomicBoolean(false)
        val launch = Runnable {
            launched.set(tryStartBatterySettings(activity))
            latch.countDown()
        }
        if (activity != null) {
            activity.runOnUiThread(launch)
        } else {
            Handler(Looper.getMainLooper()).post(launch)
        }
        latch.await(2, TimeUnit.SECONDS)
        return launched.get()
    }

    private fun tryStartBatterySettings(activity: Activity?): Boolean {
        val intents = listOf(
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.parse("package:${context.packageName}")),
        )
        for (intent in intents) {
            try {
                if (activity != null) {
                    activity.startActivity(intent)
                } else {
                    context.startActivity(
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                }
                return true
            } catch (_: ActivityNotFoundException) {
                // No handler for this screen; try the next one.
            } catch (_: SecurityException) {
                // The device refused this screen; try the next one.
            }
        }
        return false
    }

    private data class RawEvent(
        override val timeHour: Int,
        override val order: Int,
        override val kind: Int,
    ) : UsageEvent

    private fun busiestPhase(pickupsByHour: Map<Int, Int>): Int {
        val counts = IntArray(4) // early, afternoon, evening, afterDark
        for ((hour, count) in pickupsByHour) {
            counts[phaseIndex(hour)] += count
        }
        var best = 0
        for (index in 1 until counts.size) {
            if (counts[index] > counts[best]) best = index
        }
        return best
    }

    private fun phaseIndex(hour: Int): Int = when (hour) {
        in 5..11 -> 0 // early
        in 12..17 -> 1 // afternoon
        in 18..21 -> 2 // evening
        else -> 3 // afterDark
    }

    private fun coarseLightBucket(lux: Float?): Int = when {
        lux == null || lux < 10f -> 0
        lux < 100f -> 1
        lux < 1000f -> 2
        else -> 3
    }

    /** Coarse movement estimate from in-memory step-counter samples, if available. */
    private fun movementMinutes(dayStart: Long, dayEnd: Long, now: Long): Int {
        if (!context.packageManager.hasSystemFeature(PackageManager.FEATURE_SENSOR_STEP_COUNTER)) {
            return 0
        }
        val steps = readSensorValue(Sensor.TYPE_STEP_COUNTER) ?: return 0
        val previousSteps = lastStepCount
        val previousMillis = lastStepSampleMillis
        lastStepCount = steps
        lastStepSampleMillis = now
        if (previousSteps == null || previousMillis <= 0L || steps < previousSteps) return 0

        val overlapStart = maxOf(previousMillis, dayStart)
        val overlapEnd = minOf(now, dayEnd)
        val elapsedMinutes = ((overlapEnd - overlapStart).coerceAtLeast(0L) / 60_000L).toInt()
        return ((steps - previousSteps) / 100f).toInt().coerceIn(0, elapsedMinutes)
    }

    /** One short sensor sample; returns null when the sensor or a reading is unavailable. */
    private fun readSensorValue(type: Int): Float? {
        val manager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
            ?: return null
        val sensor = manager.getDefaultSensor(type) ?: return null
        val latch = CountDownLatch(1)
        val reading = FloatArray(1) { Float.NaN }
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                if (event.sensor.type == type && reading[0].isNaN()) {
                    reading[0] = event.values[0]
                    latch.countDown()
                }
            }

            override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
        }
        manager.registerListener(
            listener,
            sensor,
            SensorManager.SENSOR_DELAY_NORMAL,
            Handler(Looper.getMainLooper()),
        )
        try {
            latch.await(150, TimeUnit.MILLISECONDS)
        } finally {
            manager.unregisterListener(listener)
        }
        return if (reading[0].isNaN()) null else reading[0]
    }
}
