package com.phonebiography.phone_biography_channels

import org.junit.Assert.assertEquals
import org.junit.Test

private const val BACKGROUND = 0
private const val FOREGROUND = 1

private data class Event(
    override val timeHour: Int,
    override val order: Int,
    override val kind: Int,
) : UsageEvent

class UsageEventAggregatorTest {
    @Test
    fun `counts only background to foreground transitions as pickups`() {
        val events = listOf(
            Event(9, 0, BACKGROUND),
            Event(9, 1, FOREGROUND),
            Event(9, 2, FOREGROUND),
            Event(9, 3, BACKGROUND),
            Event(9, 4, FOREGROUND),
        )

        assertEquals(2, UsageEventAggregator.aggregatePickups(events))
    }

    @Test
    fun `ignores unknown kinds and sorts by hour then order`() {
        val events = listOf(
            Event(10, 1, FOREGROUND),
            Event(9, 4, FOREGROUND),
            Event(9, 0, BACKGROUND),
            Event(9, 3, BACKGROUND),
            Event(9, 2, 99),
        )

        assertEquals(1, UsageEventAggregator.aggregatePickups(events))
        assertEquals(0, UsageEventAggregator.aggregatePickups(emptyList()))
    }

    @Test
    fun `screen off is unknown without usage data`() {
        assertEquals(0, UsageEventAggregator.screenOffMinutes(0, false))
        assertEquals(0, UsageEventAggregator.screenOffMinutes(210, false))
        assertEquals(1230, UsageEventAggregator.screenOffMinutes(210, true))
    }
}
