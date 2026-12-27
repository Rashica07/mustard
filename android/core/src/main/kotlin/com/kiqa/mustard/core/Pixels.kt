package com.kiqa.mustard.core

import java.text.Normalizer
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.round
import kotlin.math.sqrt

object Pixels {
    /** How far each row of a stepped corner is pushed in, from the edge inwards. */
    fun insets(radius: Int) = List(max(radius, 0)) { i ->
        val r = radius.toDouble()
        val y = r - i - 0.5
        radius - round(sqrt(r * r - y * y)).toInt()
    }

    /** Dp that make one art pixel cover a whole number of screen pixels. */
    fun snap(size: Double, scale: Double) = max(1.0, floor(size * scale + 0.5)) / scale

    /** The pixel font is drawn on a grid of 38 thousandths of its size. This picks the nearest size where one font pixel is a whole number of screen pixels. */
    fun fontSize(wanted: Double, scale: Double) = max(1.0, floor(wanted * scale * 0.038 + 0.5)) / 0.038 / scale
}

data class InlineRun(val text: String, val bold: Boolean = false, val code: Boolean = false)

/** Bold and inline code, the two marks the chat needs in this phase. An unclosed mark stays as typed. */
object InlineText {
    fun parse(s: String): List<InlineRun> {
        val out = mutableListOf<InlineRun>()
        val plain = StringBuilder()
        var i = 0
        fun flush() { if (plain.isNotEmpty()) { out += InlineRun(plain.toString()); plain.clear() } }
        while (i < s.length) {
            val mark = listOf("**", "`").firstOrNull { s.startsWith(it, i) }
            if (mark == null) { plain.append(s[i++]); continue }
            val from = i + mark.length
            val end = s.indexOf(mark, from)
            if (end > from) { flush(); out += InlineRun(s.substring(from, end), bold = mark == "**", code = mark == "`"); i = end + mark.length } else { plain.append(mark); i = from }
        }
        flush()
        return out
    }

    /** Splits a text around every match, ignoring case and accents, so search can mark the words. */
    fun mark(s: String, query: String): List<InlineRun> {
        val wanted = fold(query).first
        if (wanted.isEmpty()) return listOf(InlineRun(s))
        val (plain, origin) = fold(s)
        val out = mutableListOf<InlineRun>()
        var done = 0
        var at = plain.indexOf(wanted)
        while (at >= 0) {
            val from = origin[at]
            val to = origin.getOrElse(at + wanted.length) { s.length }
            if (from > done) out += InlineRun(s.substring(done, from))
            out += InlineRun(s.substring(from, to), bold = true)
            done = to
            at = plain.indexOf(wanted, at + wanted.length)
        }
        if (done < s.length) out += InlineRun(s.substring(done))
        return out
    }

    /** Lower case without accents, and where each letter came from. */
    private fun fold(s: String): Pair<String, List<Int>> {
        val out = StringBuilder()
        val origin = mutableListOf<Int>()
        s.forEachIndexed { i, ch -> Normalizer.normalize(ch.toString(), Normalizer.Form.NFD).filter { Character.getType(it) != Character.NON_SPACING_MARK.toInt() }.lowercase().forEach { out.append(it); origin += i } }
        return out.toString() to origin
    }
}
