package com.kiqa.mustard.core

import com.kiqa.mustard.core.generated.OrbPose
import com.kiqa.mustard.core.generated.OrbState
import com.kiqa.mustard.core.generated.Season
import kotlin.math.exp

/** What is true right now. The orb is never told what to show, only what is happening. */
data class OrbSignals(val on: Set<OrbState> = emptySet()) {
    val state get() = OrbState.priority.firstOrNull { it in on } ?: OrbState.idle
}

object OrbQuality {
    /** Frames per second. 0 means: draw once and hold. */
    fun fps(state: OrbState, visible: Boolean, still: Boolean, saver: Boolean) = when {
        !visible || still || state.fps <= 0 -> 0
        saver -> state.fps / 2
        else -> state.fps
    }

    /** Size of one orb pixel in dp: chunky when large, fine when small. */
    fun cell(diameter: Double) = if (diameter >= 120) 2.0 else 1.0
}

/** The numbers the shader needs for one frame, in the order orb.shader documents. */
class OrbUniforms(val a: FloatArray, val b: FloatArray, val c: FloatArray, val d: FloatArray, val e: FloatArray, val hue: Int, val hue2: Int)

/** Moves the orb from one pose to the next. No drawing in here, so it can be tested. */
class OrbMotion(state: OrbState = OrbState.idle) {
    var time = RESTING_TIME; private set
    var turn = RESTING_TURN; private set
    var fallen = RESTING_FALL; private set
    var level = 0.0; private set
    var pose: OrbPose = state.pose; private set
    var state = state; private set

    fun step(seconds: Double, state: OrbState, level: Double = 0.0, fall: Double, still: Boolean) {
        this.state = state
        val goal = state.pose
        if (still) { pose = goal; this.level = 0.0; return }
        val dt = seconds.coerceIn(0.0, 0.25)
        val k = 1 - exp(-dt / OrbState.settleSeconds)
        fun near(now: Double, to: Double) = now + (to - now) * k
        pose = OrbPose(
            near(pose.spin, goal.spin), near(pose.ripple, goal.ripple), near(pose.core, goal.core), near(pose.crack, goal.crack), near(pose.flow, goal.flow), near(pose.ring, goal.ring),
            near(pose.light, goal.light), near(pose.colour, goal.colour), near(pose.slip, goal.slip), near(pose.fall, goal.fall), near(pose.settled, goal.settled),
        )
        this.level += (level.coerceIn(0.0, 1.0) - this.level) * (1 - exp(-dt / 0.08))
        time += dt; turn += pose.spin * dt; fallen += pose.fall * fall * dt
    }

    fun uniforms(cell: Double, steps: Double = 4.0, light: Boolean, look: Season, danger: Int): OrbUniforms {
        fun f(vararg v: Double) = FloatArray(4) { v[it].toFloat() }
        val broken = state == OrbState.error
        return OrbUniforms(
            f(time, cell, steps, if (light) 1.0 else 0.0), f(turn, pose.ripple, pose.core, pose.crack), f(pose.flow, pose.ring, pose.light, pose.colour),
            f(level, pose.slip, fallen, pose.settled), f(look.speck.sway, look.speck.size, look.speck.colour, 0.0), if (broken) danger else look.orb, if (broken) danger else look.orb2,
        )
    }

    companion object {
        /** The moment shown when nothing may move, chosen because the crystal reads well. */
        const val RESTING_TIME = 4.2
        const val RESTING_TURN = 0.5
        const val RESTING_FALL = 1.05
    }
}
