// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.
@file:Suppress("EnumEntryName", "MagicNumber", "MaxLineLength")

package com.kiqa.mustard.core.generated

data class Palette(val canvas: Int, val surface: Int, val raised: Int, val line: Int, val edge: Int, val text: Int, val soft: Int, val faint: Int, val fill: Int, val onFill: Int, val danger: Int, val good: Int, val scrim: Int)

data class Speck(val fall: Double, val sway: Double, val size: Double, val colour: Double)

/** Colours are 0xRRGGBB. */
enum class Season(val title: String, val dark: Int, val light: Int, val orb: Int, val orb2: Int, val tileShift: Int, val tileLift: Int, val speck: Speck) {
    winter("Winter", 0x8FC7E8, 0x1C5F85, 0x8FC7E8, 0xFFFFFF, 120, 0, Speck(0.1, 0.05, 0.03, 0.25)),
    spring("Spring", 0xF2A7C0, 0x9A2F57, 0xF2A7C0, 0xCFE8B9, 120, 0, Speck(0.06, 0.11, 0.034, 1.0)),
    summer("Summer", 0xF2C230, 0x755600, 0xF2C230, 0xFFF0B8, 78, 26, Speck(-0.07, 0.06, 0.024, 0.8)),
    autumn("Autumn", 0xF0955A, 0x8F3F10, 0xEE8A48, 0xE9C46A, 120, 0, Speck(0.13, 0.14, 0.038, 1.0)),
    christmas("Christmas", 0xFF8078, 0xA61E2A, 0xE5484D, 0x4FA36C, 120, 0, Speck(0.1, 0.05, 0.032, 0.55)),
}

object Tokens {
    val dark = Palette(0x0E0E0E, 0x171717, 0x232323, 0x2E2E2E, 0x707070, 0xF2F2F2, 0xB4B4B4, 0x949494, 0xF2F2F2, 0x0E0E0E, 0xFF8A80, 0x7FC79A, 0x000000)
    val light = Palette(0xF4F4F4, 0xFFFFFF, 0xE9E9E9, 0xD8D8D8, 0x7E7E7E, 0x111111, 0x474747, 0x5F5F5F, 0x111111, 0xFFFFFF, 0xA8231A, 0x1F6B3B, 0x000000)
    object Space {
        const val xxs = 2
        const val xs = 4
        const val s = 8
        const val m = 12
        const val l = 16
        const val xl = 24
        const val xxl = 32
        const val huge = 48
    }
    object Pixel {
        const val cell = 2
        const val small = 3
        const val medium = 4
        const val large = 6
    }
    object TypeSize {
        const val caption = 12
        const val small = 14
        const val body = 16
        const val title = 18
        const val head = 26
        const val display = 34
    }
    object Layout {
        const val gutter = 16
        const val row = 56
        const val control = 48
        const val wideAbove = 600
        const val tallChatAbove = 560
    }
    object Motion {
        const val quick = 140
        const val normal = 220
        const val slow = 420
        const val blockStep = 120
        val curve = listOf(0.22f, 1.0f, 0.36f, 1.0f)
    }
    val textScales = listOf(0.9, 1.0, 1.15, 1.3, 1.5, 1.75, 2.0)
}
