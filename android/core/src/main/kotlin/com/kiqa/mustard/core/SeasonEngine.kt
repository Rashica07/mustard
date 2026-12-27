package com.kiqa.mustard.core

import com.kiqa.mustard.core.generated.Season
import com.kiqa.mustard.core.generated.SeasonCalendar
import com.kiqa.mustard.core.generated.SeasonFacts
import java.time.LocalDate

data class MonthDay(val month: Int, val day: Int) : Comparable<MonthDay> {
    override fun compareTo(other: MonthDay) = compareValuesBy(this, other, MonthDay::month, MonthDay::day)
}

@Suppress("EnumEntryName") enum class Hemisphere { auto, north, south }

/** Works out which season to show. Order: picked by hand, then Christmas, then the calendar. */
data class SeasonEngine(
    val calendar: SeasonCalendar = SeasonCalendar.standard,
    val hemisphere: Hemisphere = Hemisphere.auto,
    val christmas: Boolean = true,
    val choice: Season? = null,
) {
    fun isSouthern(region: String) = when (hemisphere) {
        Hemisphere.north -> false
        Hemisphere.south -> true
        Hemisphere.auto -> region.uppercase() in SeasonFacts.southernRegions
    }

    fun season(on: MonthDay, region: String): Season {
        if (choice != null) return choice
        if (christmas && contains(on, SeasonFacts.christmasFrom, SeasonFacts.christmasTo)) return Season.christmas
        // The season that started last. Before the first start of the year it is still the one from last year.
        val starts = calendar.starts.sortedBy { it.second }
        val north = (starts.lastOrNull { it.second <= on } ?: starts.last()).first
        return if (isSouthern(region)) opposite(north) else north
    }

    fun season(on: LocalDate, region: String) = season(MonthDay(on.monthValue, on.dayOfMonth), region)

    companion object {
        /** Also right for ranges that cross New Year. */
        fun contains(day: MonthDay, from: MonthDay, to: MonthDay) = if (from <= to) day in from..to else day >= from || day <= to

        fun opposite(s: Season) = when (s) {
            Season.winter -> Season.summer
            Season.summer -> Season.winter
            Season.spring -> Season.autumn
            Season.autumn -> Season.spring
            Season.christmas -> Season.christmas
        }
    }
}
