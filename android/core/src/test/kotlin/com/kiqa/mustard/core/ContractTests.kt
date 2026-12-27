package com.kiqa.mustard.core

import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.OrbState
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.Season
import com.kiqa.mustard.core.generated.SeasonCalendar
import com.kiqa.mustard.core.generated.copy
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import java.time.LocalDate
import kotlin.math.abs
import kotlin.math.round
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

/** The same files the Mac tests read. */
private fun text(name: String) = File(System.getProperty("contracts"), name).readText()
private fun cases(name: String, key: String = "cases"): List<JsonObject> = Json.parseToJsonElement(text("fixtures/$name")).jsonObject.getValue(key).jsonArray.map { it.jsonObject }
private fun JsonObject.s(k: String) = this[k]?.jsonPrimitive?.content
private fun JsonObject.b(k: String) = this[k]?.jsonPrimitive?.boolean
private fun JsonObject.words(k: String) = (this.getValue(k) as JsonArray).map { it.jsonPrimitive.content }

class ContractTests {
    @Test fun seasons() {
        val all = cases("seasons.json")
        assertTrue(all.size >= 25)
        for (c in all) {
            val e = SeasonEngine(
                c.s("calendar")?.let(SeasonCalendar::valueOf) ?: SeasonCalendar.standard, c.s("hemisphere")?.let(Hemisphere::valueOf) ?: Hemisphere.auto,
                c.b("christmas") ?: true, c.s("choice")?.let(Season::valueOf),
            )
            assertEquals(c.s("expect"), e.season(LocalDate.parse(c.s("date")), c.s("region")!!).name, c.s("name"))
        }
    }

    @Test fun orbStates() {
        for (c in cases("orb-states.json")) assertEquals(c.s("expect"), OrbSignals(c.words("on").map(OrbState::valueOf).toSet()).state.name, "${c.words("on")}")
        for (c in cases("orb-states.json", "fps")) {
            assertEquals(c.getValue("expect").jsonPrimitive.int, OrbQuality.fps(OrbState.valueOf(c.s("state")!!), c.b("visible")!!, c.b("still")!!, c.b("saver")!!), "$c")
        }
        assertEquals(OrbState.entries.toSet(), OrbState.priority.toSet())
    }

    @Test fun navigation() {
        val all = cases("navigation.json")
        assertTrue(all.size >= 16)
        for (c in all) {
            var nav = Navigator(listOf(Route.valueOf(c.s("start")!!)))
            var exit = false
            for (s in c.words("steps")) {
                if (s == "back") { val next = nav.back(); exit = next == null; nav = next ?: nav } else { exit = false; nav = nav.open(Route.valueOf(s.removePrefix("open:"))) }
            }
            assertEquals(c.words("stack"), nav.stack.map { it.name }, c.s("name"))
            assertEquals(c.b("exit"), exit, c.s("name"))
        }
    }

    @Test fun corners() {
        for (c in cases("pixel-corners.json")) assertEquals(c.getValue("insets").jsonArray.map { it.jsonPrimitive.int }, Pixels.insets(c.getValue("radius").jsonPrimitive.int))
    }

    @Test fun samplesDecode() {
        val s = Samples.read(text("design/samples.json"))
        assertEquals("MUSTARD-SAMPLE-CONTENT", s.marker)
        assertTrue(s.messages.isNotEmpty() && s.hits.isNotEmpty())
        assertEquals(1, s.models.count { it.chosen })
        assertTrue(s.goals.isNotEmpty() && s.goals.all { it.state in listOf("watching", "needs", "done") })
        assertTrue(s.goals.any { it.state == "done" } && s.goals.any { it.state != "done" })
        for (p in s.problems) if (p.to.isNotEmpty()) assertNotNull(Route.entries.find { it.name == p.to })
        for (h in s.hits) assertTrue(InlineText.mark(h.text, s.query).any { it.bold }, h.text)
    }
}

class ScreenTests {
    @Test fun everyScreenHasEveryState() {
        assertEquals(18, Route.entries.size)
        for (r in Route.entries) {
            val c = r.copy
            for (s in listOf(c.loading, c.empty, c.failure)) { assertTrue(s.title.isNotEmpty() && s.body.isNotEmpty(), "$r"); assertFalse(s.title.endsWith(".") || "!" in s.title + s.body, "$r") }
            assertTrue(c.success.isNotEmpty() && c.purpose.isNotEmpty())
            assertTrue(c.failure.action.isNotEmpty() && c.failure.code.isNotEmpty(), "$r must offer a way out")
            if (c.failure.second.isNotEmpty()) assertTrue(c.failure.to != null && c.failure.to != r, "$r")
            if (r.phase > 2) assertTrue(c.later.isNotEmpty() || r == Route.privacy || r == Route.problems, "$r must say it is not built")
        }
    }

    @Test fun everyScreenCanBeReached() { for (r in Route.entries - Route.home) { val n = Navigator().open(r); assertEquals(r, n.current); assertEquals(Route.home, n.back()?.current) } }

    @Test fun iconsAreTwelveByTwelve() { for (i in Icon.entries) assertTrue(i.rows.size == 12 && i.rows.all { it < 4096 } && i.rows.any { it > 0 }, "$i") }
}

class OrbMotionTests {
    private val look = Season.winter

    @Test fun settlesOnThePoseOfTheState() {
        for (s in OrbState.entries) {
            val m = OrbMotion()
            repeat(300) { m.step(1.0 / 60, s, 0.5, 0.1, false) }
            assertTrue(abs(m.pose.light - s.pose.light) < 0.001 && abs(m.pose.crack - s.pose.crack) < 0.001 && abs(m.pose.flow - s.pose.flow) < 0.001, "$s")
        }
    }

    @Test fun doesNotJump() { val m = OrbMotion(); m.step(1.0 / 60, OrbState.error, fall = 0.1, still = false); assertTrue(m.pose.crack > 0 && m.pose.crack < 0.1) }

    @Test fun holdsStillWhenAsked() {
        val m = OrbMotion()
        repeat(60) { m.step(1.0 / 60, OrbState.thinking, 1.0, 0.1, true) }
        assertTrue(m.time == OrbMotion.RESTING_TIME && m.turn == OrbMotion.RESTING_TURN && m.level == 0.0)
        assertEquals(OrbState.thinking.pose, m.pose, "the state must still be visible without motion")
    }

    @Test fun survivesALongPause() { val m = OrbMotion(); m.step(3600.0, OrbState.idle, fall = 0.1, still = false); assertTrue(m.time < OrbMotion.RESTING_TIME + 0.3) }

    @Test fun problemsAreNotSeasonal() {
        assertEquals(look.orb, OrbMotion(OrbState.idle).uniforms(4.0, light = false, look = look, danger = 0xFF0000).hue)
        assertEquals(0xFF0000, OrbMotion(OrbState.error).uniforms(4.0, light = false, look = look, danger = 0xFF0000).hue)
    }

    @Test fun offlineLooksOff() = assertTrue(OrbState.offline.pose.colour == 0.0 && OrbState.offline.pose.light < 0.2 && OrbState.offline.fps == 0)
}

class SettingsTests {
    @Test fun roundTrip() { val s = AppSettings(theme = Theme.dark, season = Season.spring, christmas = false, welcomed = true); assertEquals(s, AppSettings.read(s.data)) }
    @Test fun damagedDataGivesDefaults() { for (t in listOf("not json", "[]", "", null)) assertEquals(AppSettings(), AppSettings.read(t)) }
    @Test fun oneBadValueKeepsTheRest() {
        val s = AppSettings.read("""{"theme":"purple","season":"monsoon","welcomed":true,"christmas":{}}""")
        assertTrue(s.theme == Theme.system && s.season == null && s.welcomed && s.christmas)
    }
    @Test fun soundsAreOffUntilAsked() = assertFalse(AppSettings().sounds)
}

class TextTests {
    @Test fun inline() {
        assertEquals(listOf(InlineRun("a "), InlineRun("b", bold = true), InlineRun(" "), InlineRun("c", code = true)), InlineText.parse("a **b** `c`"))
        assertEquals(listOf(InlineRun("2 ** 3")), InlineText.parse("2 ** 3"))
        assertEquals(emptyList(), InlineText.parse(""))
    }
    @Test fun marksMatchesIgnoringAccents() {
        assertEquals(listOf(InlineRun("Perché", bold = true), InlineRun(" no")), InlineText.mark("Perché no", "PERCHE"))
        assertEquals(listOf(InlineRun("il "), InlineRun("perché", bold = true)), InlineText.mark("il perché", "perche"))
        assertEquals(listOf(InlineRun("x")), InlineText.mark("x", ""))
    }
    @Test fun pixelFontLandsOnTheGrid() {
        for (scale in listOf(1.0, 2.0, 2.625, 3.0)) for (wanted in 12..80 step 3) { val k = Pixels.fontSize(wanted.toDouble(), scale) * scale * 0.038; assertTrue(abs(k - round(k)) < 1e-9 && k >= 1) }
    }
    @Test fun snapsToWholePixels() { assertEquals(1.5, Pixels.snap(1.5, 2.0)); assertEquals(5.0, Pixels.snap(2.0, 2.625) * 2.625, 1e-9) }
}
