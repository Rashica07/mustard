package com.kiqa.mustard

import android.graphics.RuntimeShader
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.core.OrbMotion
import com.kiqa.mustard.core.OrbQuality
import com.kiqa.mustard.core.generated.OrbShader
import com.kiqa.mustard.core.generated.OrbState
import kotlinx.coroutines.delay

private val SOURCE = """
uniform float2 size;
uniform float4 a, b, c, d, e;
uniform float3 hue, hue2;
${OrbShader.source}
half4 main(float2 p) { return half4(orb(p, size, a, b, c, d, e, hue, hue2)); }
"""

/** The crystal. [note] says what the state means here, for example "No AI is connected yet". Android stops the frames by itself while the app is hidden. */
@Composable fun Orb(state: OrbState, diameter: Dp, note: String, modifier: Modifier = Modifier) {
    val look = LocalLook.current
    val density = LocalDensity.current
    val cell = cellPx(OrbQuality.cell(diameter.value.toDouble()).dp, density.density)
    val side = (diameter.value * density.density / cell).toInt() * cell
    val fps = OrbQuality.fps(state, visible = true, still = look.still, saver = look.saver)
    val shader = remember { RuntimeShader(SOURCE) }
    val brush = remember { ShaderBrush(shader) }
    val motion = remember { OrbMotion(state) }
    val frame = remember { mutableIntStateOf(0) }

    LaunchedEffect(state, fps, look.season) {
        var last = 0L
        if (fps == 0) { motion.step(0.0, state, fall = look.season.speck.fall, still = true); frame.intValue++; return@LaunchedEffect }
        while (true) {
            withFrameNanos { now -> motion.step(if (last == 0L) 0.0 else (now - last) / 1e9, state, fall = look.season.speck.fall, still = false); last = now; frame.intValue++ }
            if (fps < 60) delay(1000L / fps - 8)
        }
    }

    Box(
        modifier.size(with(density) { side.toDp() })
            .semantics { contentDescription = "Mustard"; stateDescription = "${state.label}. ${note.ifEmpty { state.meaning }}"; role = Role.Image }
            .graphicsLayer { }
            // Only this layer is drawn again for a new frame.
            .drawBehind {
                frame.intValue
                val u = motion.uniforms(cell.toDouble(), light = look.light, look = look.season, danger = if (look.light) 0xE5484D else 0xFF7A70)
                shader.setFloatUniform("size", size.width, size.height)
                shader.setFloatUniform("a", u.a); shader.setFloatUniform("b", u.b); shader.setFloatUniform("c", u.c); shader.setFloatUniform("d", u.d); shader.setFloatUniform("e", u.e)
                shader.setFloatUniform("hue", rgb(u.hue)); shader.setFloatUniform("hue2", rgb(u.hue2))
                drawRect(brush)
            },
    )
}

private fun rgb(hex: Int) = floatArrayOf((hex shr 16 and 255) / 255f, (hex shr 8 and 255) / 255f, (hex and 255) / 255f)
