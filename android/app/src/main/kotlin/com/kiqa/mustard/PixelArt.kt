package com.kiqa.mustard

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.imageResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Season
import com.kiqa.mustard.core.generated.Tokens
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlinx.coroutines.delay

/** Screen pixels that one art pixel covers, always a whole number. */
fun cellPx(cell: Dp, density: Float) = max(1, (cell.value * density).roundToInt())

/** Draws a 12 x 12 icon as whole squares, so it stays sharp at every size. */
@Composable fun PixelIcon(icon: Icon, color: Color, modifier: Modifier = Modifier, size: Dp = 20.dp) {
    val density = LocalDensity.current
    val cell = cellPx(size.grown() / 12, density.density).toFloat()
    Canvas(modifier.size(with(density) { (cell * 12).toDp() }).decoration()) {
        icon.rows.forEachIndexed { y, row ->
            var x = 0
            while (x < 12) {
                if (row shr (11 - x) and 1 == 0) { x++; continue }
                val from = x
                while (x < 12 && row shr (11 - x) and 1 == 1) x++
                drawRect(color, Offset(from * cell, y * cell), Size((x - from) * cell, cell))
            }
        }
    }
}

private fun scene(season: Season, light: Boolean) = when (season) {
    Season.winter -> if (light) R.drawable.scene_winter_day else R.drawable.scene_winter_night
    Season.spring -> if (light) R.drawable.scene_spring_day else R.drawable.scene_spring_night
    Season.summer -> if (light) R.drawable.scene_summer_day else R.drawable.scene_summer_night
    Season.autumn -> if (light) R.drawable.scene_autumn_day else R.drawable.scene_autumn_night
    Season.christmas -> if (light) R.drawable.scene_christmas_day else R.drawable.scene_christmas_night
}

/** The landscape of the season: day in light mode, night in dark mode. Always cut from the middle, resting on the ground. [shift] looks that many art pixels to the right, [lift] that many up. */
@Composable fun Scene(modifier: Modifier = Modifier, cell: Dp = 2.dp, shift: Int = 0, lift: Int = 0, season: Season = LocalLook.current.season) {
    val image = ImageBitmap.imageResource(scene(season, LocalLook.current.light))
    Canvas(modifier.clipToBounds().decoration()) {
        val c = cellPx(cell, density)
        val left = (size.width / 2 / c).roundToInt() * c - (image.width / 2 + shift) * c
        val top = size.height.roundToInt() - (image.height - lift) * c
        fun put(x: Int) = art(image, x, top, c)
        put(left)
        // Very wide windows: repeat the edges, mirrored, so the land never stops.
        val w = image.width * c
        if (left > 0) scale(-1f, 1f, Offset(left.toFloat(), 0f)) { put(left) }
        if (left + w < size.width) scale(-1f, 1f, Offset((left + w).toFloat(), 0f)) { put(left) }
    }
}

private fun DrawScope.art(image: ImageBitmap, x: Int, y: Int, cell: Int, tint: ColorFilter? = null) =
    drawImage(image, dstOffset = IntOffset(x, y), dstSize = IntSize(image.width * cell, image.height * cell), colorFilter = tint, filterQuality = FilterQuality.None)

/** Snow, petals, leaves or sparks drifting over the landscape. Stops when hidden or when motion is reduced. */
@Composable fun Drift(modifier: Modifier = Modifier, count: Int = 34) {
    val look = LocalLook.current
    var t by remember { mutableDoubleStateOf(40.0) }
    LaunchedEffect(look.still) { if (look.still) t = 40.0 else while (true) { withFrameNanos { t = it / 1e9 % 100_000 }; delay(90) } }
    val s = look.season.speck
    Canvas(modifier.graphicsLayer { clip = true }.decoration()) {
        val px = cellPx(2.dp, density).toFloat()
        for (i in 0 until count) {
            val a = rnd(i, 1)
            val b = rnd(i, 2)
            val d = rnd(i, 3)
            val speed = (8 + 14 * d) * density * if (s.fall < 0) -0.5 else 1.0
            val y = (b * size.height + t * speed).mod(size.height.toDouble())
            val x = a * size.width + sin(t * (0.3 + d * 0.5) + i) * s.sway * 120 * density
            val edge = min(1.0, min(y, size.height - y) / (40 * density))
            val side = if (d > 0.72) px * 2 else px
            drawRect(if (i % 3 != 0 && s.colour > 0.5) look.accent else look.soft, Offset((x / px).roundToInt() * px, (y / px).roundToInt() * px), Size(side, side), alpha = (edge * 0.9).toFloat())
        }
    }
}
private fun rnd(i: Int, k: Int): Double { val v = sin(i * 12.9898 + k * 78.233) * 43758.5453; return v - floor(v) }

private val arts = mapOf(
    "activity" to (R.drawable.art_activity_ink to R.drawable.art_activity_accent), "backup" to (R.drawable.art_backup_ink to R.drawable.art_backup_accent),
    "goals" to (R.drawable.art_goals_ink to R.drawable.art_goals_accent),
    "history" to (R.drawable.art_history_ink to R.drawable.art_history_accent), "memory" to (R.drawable.art_memory_ink to R.drawable.art_memory_accent),
    "models" to (R.drawable.art_models_ink to R.drawable.art_models_accent), "notifications" to (R.drawable.art_notifications_ink to R.drawable.art_notifications_accent),
    "privacy" to (R.drawable.art_privacy_ink to R.drawable.art_privacy_accent), "problems" to (R.drawable.art_problems_ink to R.drawable.art_problems_accent),
    "projects" to (R.drawable.art_projects_ink to R.drawable.art_projects_accent), "search" to (R.drawable.art_search_ink to R.drawable.art_search_accent),
    "tools" to (R.drawable.art_tools_ink to R.drawable.art_tools_accent), "transfer" to (R.drawable.art_transfer_ink to R.drawable.art_transfer_accent),
)

/** The small illustration of a screen, in ink and one season colour. */
@Composable fun Art(name: String, modifier: Modifier = Modifier, cell: Dp = 3.dp) {
    val look = LocalLook.current
    val (ink, accent) = arts.getValue(name)
    val first = ImageBitmap.imageResource(ink)
    val second = ImageBitmap.imageResource(accent)
    val density = LocalDensity.current
    val c = cellPx(cell, density.density)
    Canvas(modifier.size(with(density) { (64 * c).toDp() }, with(density) { (40 * c).toDp() }).decoration()) { art(first, 0, 0, c, ColorFilter.tint(look.soft)); art(second, 0, 0, c, ColorFilter.tint(look.accent)) }
}

/** Loading, as a row of pixels that fills up. With reduced motion it is half full and the words do the work. */
@Composable fun PixelBar(modifier: Modifier = Modifier, blocks: Int = 12) {
    val look = LocalLook.current
    var step by remember { mutableIntStateOf(blocks / 2) }
    LaunchedEffect(look.still) { if (look.still) step = blocks / 2 else while (true) { delay(Tokens.Motion.blockStep.toLong()); step = (step + 1) % (blocks + 4) } }
    Row(modifier.semantics(mergeDescendants = true) { contentDescription = "Loading" }, Arrangement.spacedBy(2.dp)) { repeat(blocks) { Box(Modifier.size(8.dp).background(if (it < step) look.accent else look.line)) } }
}

/** The lit pixel: marks what is selected, unread or live. The one small mark of the season in the controls. */
@Composable fun LitPixel(modifier: Modifier = Modifier, on: Boolean = true) = Box(modifier.size(6.dp).background(if (on) LocalLook.current.accent else Color.Transparent))

/** Grey dithered shape in the layout that is about to appear. */
@Composable fun GhostBar(modifier: Modifier) {
    val line = LocalLook.current.line
    Canvas(modifier.decoration()) {
        val c = cellPx(2.dp, density).toFloat()
        var y = 0
        while (y * c < size.height) { var x = (y % 2) * 1; while (x * c < size.width) { drawRect(line, Offset(x * c, y * c), Size(min(c, size.width - x * c), min(c, size.height - y * c))); x += 2 }; y++ }
    }
}
