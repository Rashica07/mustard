package com.kiqa.mustard.core

import com.kiqa.mustard.core.generated.Season
import com.kiqa.mustard.core.generated.SeasonCalendar
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put

@Suppress("EnumEntryName") enum class Theme { system, light, dark }

/** Choices about how the app looks. Nothing personal, so they are not in the encrypted database. Text size comes from Android. */
data class AppSettings(
    val theme: Theme = Theme.system,
    val season: Season? = null,
    val hemisphere: Hemisphere = Hemisphere.auto,
    val calendar: SeasonCalendar = SeasonCalendar.standard,
    val christmas: Boolean = true,
    val sounds: Boolean = false,
    val stillness: Boolean = false,
    val welcomed: Boolean = false,
) {
    val engine get() = SeasonEngine(calendar, hemisphere, christmas, season)

    val data get() = buildJsonObject {
        put("theme", theme.name); season?.let { put("season", it.name) }; put("hemisphere", hemisphere.name); put("calendar", calendar.name)
        put("christmas", christmas); put("sounds", sounds); put("stillness", stillness); put("welcomed", welcomed)
    }.toString()

    companion object {
        /** A missing or unknown value falls back to the default instead of losing every setting. */
        fun read(text: String?): AppSettings {
            val o = text?.let { runCatching { Json.parseToJsonElement(it) as? JsonObject }.getOrNull() } ?: return AppSettings()
            fun word(k: String) = runCatching { o[k]?.jsonPrimitive?.contentOrNull }.getOrNull()
            fun flag(k: String, fallback: Boolean) = runCatching { o[k]?.jsonPrimitive?.booleanOrNull }.getOrNull() ?: fallback
            val d = AppSettings()
            return AppSettings(
                Theme.entries.find { it.name == word("theme") } ?: d.theme, Season.entries.find { it.name == word("season") },
                Hemisphere.entries.find { it.name == word("hemisphere") } ?: d.hemisphere, SeasonCalendar.entries.find { it.name == word("calendar") } ?: d.calendar,
                flag("christmas", d.christmas), flag("sounds", d.sounds), flag("stillness", d.stillness), flag("welcomed", d.welcomed),
            )
        }
    }
}
