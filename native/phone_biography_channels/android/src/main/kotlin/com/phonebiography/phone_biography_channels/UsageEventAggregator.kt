package com.phonebiography.phone_biography_channels

/** A coarse, in-memory usage event: hour of day, sequence order and kind. */
interface UsageEvent {
    val timeHour: Int
    val order: Int
    val kind: Int
}

/**
 * Pure aggregation of usage events. No Android APIs, I/O or persistence are
 * used here, so the pickup rule can be unit tested in isolation.
 */
object UsageEventAggregator {
    const val BACKGROUND = 0
    const val FOREGROUND = 1
    const val MINUTES_PER_DAY = 24 * 60

    /** Screen-off time is unknown (zero) when no usage data was available. */
    fun screenOffMinutes(screenOnMinutes: Int, hasUsageData: Boolean): Int {
        if (!hasUsageData) return 0
        return (MINUTES_PER_DAY - screenOnMinutes.coerceIn(0, MINUTES_PER_DAY))
    }

    /** Counts only transitions from background into foreground. */
    fun aggregatePickups(events: List<UsageEvent>): Int {
        var previous = BACKGROUND
        var pickups = 0
        for (event in ordered(events)) {
            when (event.kind) {
                BACKGROUND -> previous = BACKGROUND
                FOREGROUND -> {
                    if (previous == BACKGROUND) pickups++
                    previous = FOREGROUND
                }
            }
        }
        return pickups
    }

    /** Pickups per hour of day, used to pick a coarse busiest phase. */
    fun aggregatePickupHours(events: List<UsageEvent>): Map<Int, Int> {
        val hours = mutableMapOf<Int, Int>()
        var previous = BACKGROUND
        for (event in ordered(events)) {
            when (event.kind) {
                BACKGROUND -> previous = BACKGROUND
                FOREGROUND -> {
                    if (previous == BACKGROUND) {
                        hours[event.timeHour] = (hours[event.timeHour] ?: 0) + 1
                    }
                    previous = FOREGROUND
                }
            }
        }
        return hours
    }

    private fun ordered(events: List<UsageEvent>): List<UsageEvent> =
        events.sortedWith(compareBy<UsageEvent> { it.timeHour }.thenBy { it.order })
}
