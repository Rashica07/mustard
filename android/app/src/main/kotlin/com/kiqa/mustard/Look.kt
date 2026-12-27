package com.kiqa.mustard

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.IndicationNodeFactory
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.interaction.FocusInteraction
import androidx.compose.foundation.interaction.InteractionSource
import androidx.compose.foundation.interaction.PressInteraction
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.ContentDrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.node.DelegatableNode
import androidx.compose.ui.node.DrawModifierNode
import androidx.compose.ui.node.invalidateDraw
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.kiqa.mustard.core.Pixels
import com.kiqa.mustard.core.generated.Season
import com.kiqa.mustard.core.generated.Tokens
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlinx.coroutines.launch

private fun colour(hex: Int) = Color(0xFF000000.toInt() or hex)

/** Everything a view needs to know about the current look. Made once per change. */
@Immutable data class Look(val light: Boolean = false, val season: Season = Season.winter, val still: Boolean = false, val saver: Boolean = false) {
    private val p get() = if (light) Tokens.light else Tokens.dark
    val canvas = colour(p.canvas)
    val surface = colour(p.surface)
    val raised = colour(p.raised)
    val line = colour(p.line)
    val edge = colour(p.edge)
    val text = colour(p.text)
    val soft = colour(p.soft)
    val faint = colour(p.faint)
    val fill = colour(p.fill)
    val onFill = colour(p.onFill)
    val danger = colour(p.danger)
    val good = colour(p.good)
    val accent = colour(if (light) season.light else season.dark)
}

val LocalLook = staticCompositionLocalOf { Look() }

@Suppress("EnumEntryName") enum class Type { caption, small, body, title, head, display }

private val PixelFont = FontFamily(Font(R.font.geist_pixel_square))

/** [smaller] takes that many screen pixels off each font pixel, so a heading can shrink and stay sharp. */
@Composable fun style(type: Type, medium: Boolean = false, smaller: Int = 0): TextStyle {
    val weight = if (medium) FontWeight.Medium else FontWeight.Normal
    fun plain(size: Int, line: Int, w: FontWeight = weight) = TextStyle(fontSize = size.sp, lineHeight = line.sp, fontWeight = w)
    return when (type) {
        Type.caption -> plain(Tokens.TypeSize.caption, 16).copy(fontFeatureSettings = "tnum")
        Type.small -> plain(Tokens.TypeSize.small, 20)
        Type.body -> plain(Tokens.TypeSize.body, 23)
        Type.title -> plain(Tokens.TypeSize.title, 25, FontWeight.Medium)
        Type.head, Type.display -> {
            val density = LocalDensity.current
            // One font pixel is a whole number of screen pixels. Headings grow a little slower than text, so they still fit at 200%.
            val grown = 1 + (density.fontScale - 1) * 0.7
            fun cells(size: Int) = (Pixels.fontSize(size * grown, density.density.toDouble()) * density.density * PIXEL).roundToInt()
            val large = cells(Tokens.TypeSize.display)
            val k = max(1, (if (type == Type.display) large else min(cells(Tokens.TypeSize.head), large - 1)) - smaller)
            val size = with(density) { (k / PIXEL / density.density).dp.toSp() }
            TextStyle(fontFamily = PixelFont, fontSize = size, lineHeight = size * 1.2f)
        }
    }
}
private const val PIXEL = 0.038

@Composable fun T(
    text: String, type: Type = Type.body, color: Color = LocalLook.current.text, modifier: Modifier = Modifier,
    medium: Boolean = false, align: TextAlign = TextAlign.Unspecified, lines: Int = Int.MAX_VALUE, struck: Boolean = false, heading: Boolean = false,
) = T(AnnotatedString(text), type, color, modifier, medium, align, lines, struck, heading)

@Composable fun T(
    text: AnnotatedString, type: Type = Type.body, color: Color = LocalLook.current.text, modifier: Modifier = Modifier,
    medium: Boolean = false, align: TextAlign = TextAlign.Unspecified, lines: Int = Int.MAX_VALUE, struck: Boolean = false, heading: Boolean = false,
) = BasicText(
    text, if (heading) modifier.semantics { heading() } else modifier,
    style(type, medium).merge(TextStyle(color = color, textAlign = align, textDecoration = if (struck) TextDecoration.LineThrough else null)),
    overflow = TextOverflow.Ellipsis, maxLines = lines,
)

/** A pixel heading that shrinks, one whole pixel at a time, until no word breaks and everything fits in [lines]. */
@Composable fun Headline(text: String, modifier: Modifier = Modifier, type: Type = Type.head, lines: Int = 2, centred: Boolean = false) {
    val measure = rememberTextMeasurer()
    val sizes = List(5) { style(type, smaller = it) }
    val colour = LocalLook.current.text
    BoxWithConstraints(modifier) {
        val room = constraints.maxWidth
        val fits = sizes.firstOrNull { s ->
            text.split(" ").all { measure.measure(it, s, maxLines = 1).size.width <= room } && !measure.measure(text, s, maxLines = lines, constraints = Constraints(maxWidth = room)).hasVisualOverflow
        } ?: sizes.last()
        BasicText(text, (if (centred) Modifier.fillMaxWidth() else Modifier).semantics { heading() }, fits.copy(color = colour, textAlign = if (centred) TextAlign.Center else TextAlign.Start), overflow = TextOverflow.Ellipsis, maxLines = lines)
    }
}

/** Hides decoration from TalkBack. */
fun Modifier.decoration() = clearAndSetSemantics { }

/** A rectangle whose corners are cut in steps, like a rounded corner drawn on a pixel grid. */
@Immutable data class PixelShape(val radius: Int = Tokens.Pixel.medium) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val cell = max(1, (Tokens.Pixel.cell * density.density).roundToInt()).toFloat()
        val most = (min(size.width, size.height) / 2 / cell).toInt()
        val steps = Pixels.insets(min(radius, most)).map { it * cell }
        val w = size.width
        val h = size.height
        val path = Path()
        // One corner, walked from the top edge down to the side. The others are the same corner turned.
        val corner = buildList { steps.forEachIndexed { i, s -> val y = (i + 1) * cell; add(s to y); add((steps.getOrElse(i + 1) { 0f }) to y) } }
        path.moveTo(steps.firstOrNull() ?: 0f, 0f)
        path.lineTo(w - (steps.firstOrNull() ?: 0f), 0f)
        corner.forEach { (x, y) -> path.lineTo(w - x, y) }
        if (corner.isEmpty()) path.lineTo(w, 0f)
        corner.asReversed().forEach { (x, y) -> path.lineTo(w - x, h - y) }
        path.lineTo(w - (steps.firstOrNull() ?: 0f), h)
        path.lineTo(steps.firstOrNull() ?: 0f, h)
        corner.forEach { (x, y) -> path.lineTo(x, h - y) }
        corner.asReversed().forEach { (x, y) -> path.lineTo(x, y) }
        path.close()
        return Outline.Generic(path)
    }
}

@Composable fun Modifier.panel(radius: Int = Tokens.Pixel.large, fill: Color = LocalLook.current.surface, border: Color? = LocalLook.current.line, thick: Dp = 1.dp): Modifier {
    val shape = PixelShape(radius)
    return clip(shape).background(fill).let { if (border != null) it.border(thick, border, shape) else it }
}

/** What a touch and the keyboard focus look like: a light veil and a clear frame. */
data class PressIndication(val ink: Color) : IndicationNodeFactory {
    override fun create(interactionSource: InteractionSource): DelegatableNode = Node(interactionSource, ink)

    private class Node(val source: InteractionSource, val ink: Color) : Modifier.Node(), DrawModifierNode {
        private var pressed = false
        private var focused = false
        override fun onAttach() {
            coroutineScope.launch {
                source.interactions.collect {
                    when (it) {
                        is PressInteraction.Press -> pressed = true
                        is PressInteraction.Release, is PressInteraction.Cancel -> pressed = false
                        is FocusInteraction.Focus -> focused = true
                        is FocusInteraction.Unfocus -> focused = false
                    }
                    invalidateDraw()
                }
            }
        }
        override fun ContentDrawScope.draw() {
            drawContent()
            if (pressed) drawRect(ink.copy(alpha = 0.12f))
            if (focused) drawRect(ink, style = Stroke(2.dp.toPx() * 2))
        }
    }
}

/** Above this, notes at the end of a row move below its words. */
@Composable fun largeText() = fontScale() > 1.35f
@Composable fun fontScale() = LocalDensity.current.fontScale
/** For sizes next to text: they grow, but stop at one and a half. */
@Composable fun Dp.grown() = this * min(1.5f, max(1f, fontScale()))
