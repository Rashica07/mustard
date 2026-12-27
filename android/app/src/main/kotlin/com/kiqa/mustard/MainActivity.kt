package com.kiqa.mustard

import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.kiqa.mustard.core.Theme
import java.time.LocalDate
import java.util.Locale

class MainActivity : ComponentActivity() {
    val app: AppModel by viewModels()
    private var reduced by mutableStateOf(false)
    private var saver by mutableStateOf(false)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        if (savedInstanceState == null) DebugTools.read(this, intent, app)
        setContent {
            val light = when (app.settings.theme) { Theme.light -> true; Theme.dark -> false; Theme.system -> !isSystemInDarkTheme() }
            LaunchedEffect(light) {
                val bar = if (light) SystemBarStyle.light(Color.TRANSPARENT, Color.TRANSPARENT) else SystemBarStyle.dark(Color.TRANSPARENT)
                enableEdgeToEdge(bar, bar)
            }
            Styled(Look(light, app.season, reduced || app.settings.stillness, saver)) { Shell(app) }
        }
    }

    override fun onNewIntent(intent: Intent) { super.onNewIntent(intent); DebugTools.read(this, intent, app) }

    /** There may be no later chance to write what was typed. */
    override fun onStop() { app.session.flush(); super.onStop() }

    /** The season, reduced motion and battery saver can change while the app is away. */
    override fun onStart() {
        super.onStart()
        if (app.saving) { app.today = LocalDate.now(); app.region = Locale.getDefault().country }
        reduced = Settings.Global.getFloat(contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
        saver = getSystemService(PowerManager::class.java).isPowerSaveMode
    }
}

@Composable fun Styled(look: Look, content: @Composable () -> Unit) = CompositionLocalProvider(LocalLook provides look, LocalIndication provides PressIndication(look.text), content = content)
