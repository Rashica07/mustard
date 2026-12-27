// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.
@file:Suppress("EnumEntryName", "MagicNumber", "MaxLineLength")

package com.kiqa.mustard.core.generated

import com.kiqa.mustard.core.MonthDay

enum class SeasonCalendar(val starts: List<Pair<Season, MonthDay>>) {
    meteorological(listOf(Season.spring to MonthDay(3, 1), Season.summer to MonthDay(6, 1), Season.autumn to MonthDay(9, 1), Season.winter to MonthDay(12, 1))),
    astronomical(listOf(Season.spring to MonthDay(3, 20), Season.summer to MonthDay(6, 21), Season.autumn to MonthDay(9, 22), Season.winter to MonthDay(12, 21))),
    ;

    companion object {
        val standard = meteorological
    }
}

object SeasonFacts {
    val christmasFrom = MonthDay(12, 8)
    val christmasTo = MonthDay(1, 6)
    val southernRegions = setOf("AR", "AU", "BO", "BR", "BW", "CL", "FJ", "LS", "MG", "MU", "MZ", "NA", "NC", "NZ", "PE", "PF", "PG", "PY", "RE", "SZ", "UY", "WS", "ZA", "ZM", "ZW")
}
