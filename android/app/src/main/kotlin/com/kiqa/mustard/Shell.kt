package com.kiqa.mustard

import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.runtime.LaunchedEffect
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.dismiss
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.core.ScreenPhase
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.Tokens
import com.kiqa.mustard.core.generated.copy
import com.kiqa.mustard.screens.ActivityScreen
import com.kiqa.mustard.screens.BackupScreen
import com.kiqa.mustard.screens.ChatScreen
import com.kiqa.mustard.screens.ContextList
import com.kiqa.mustard.screens.GoalsScreen
import com.kiqa.mustard.screens.HistoryScreen
import com.kiqa.mustard.screens.HomeScreen
import com.kiqa.mustard.screens.MemoryScreen
import com.kiqa.mustard.screens.ModelPicker
import com.kiqa.mustard.screens.ModelsScreen
import com.kiqa.mustard.screens.NotificationsScreen
import com.kiqa.mustard.screens.PrivacyScreen
import com.kiqa.mustard.screens.ProblemsScreen
import com.kiqa.mustard.screens.ProjectsScreen
import com.kiqa.mustard.screens.SearchScreen
import com.kiqa.mustard.screens.SettingsScreen
import com.kiqa.mustard.screens.ToolsScreen
import com.kiqa.mustard.screens.TransferScreen
import com.kiqa.mustard.screens.VoiceScreen
import com.kiqa.mustard.screens.WelcomeScreen

/** How much the end of a screen must stay above the gesture bar. Zero when the bottom bar already does it. */
val LocalFloor = compositionLocalOf { 0.dp }

val Ease = CubicBezierEasing(Tokens.Motion.curve[0], Tokens.Motion.curve[1], Tokens.Motion.curve[2], Tokens.Motion.curve[3])

@OptIn(ExperimentalLayoutApi::class)
@Composable fun Shell(app: AppModel) {
    val look = LocalLook.current
    val holder = rememberSaveableStateHolder()
    BackHandler(app.nav.canGoBack && app.sheet == Sheet.none) { app.back() }

    BoxWithConstraints(Modifier.fillMaxSize().background(look.canvas)) {
        val wide = maxWidth >= Tokens.Layout.wideAbove.dp
        val bare = app.nav.current == Route.welcome
        val rail = wide && !bare
        val bar = !wide && !bare && !WindowInsets.isImeVisible
        // Without the bottom bar, the end of a screen has to stay clear of the gesture bar by itself.
        val floor = if (bar || WindowInsets.isImeVisible) 0.dp else WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
        Row(Modifier.fillMaxSize()) {
            if (rail) Rail(app)
            Column(Modifier.weight(1f).fillMaxHeight().windowInsetsPadding(WindowInsets.safeDrawing.only(if (rail) WindowInsetsSides.End else WindowInsetsSides.Horizontal)).imePadding()) {
                DebugTools.PreviewBar(app)
                AnimatedContent(
                    app.nav.current, Modifier.weight(1f).fillMaxWidth(), label = "screen",
                    transitionSpec = { if (look.still) EnterTransition.None togetherWith ExitTransition.None else fadeIn(tween(Tokens.Motion.quick, easing = Ease)) togetherWith fadeOut(tween(Tokens.Motion.quick / 2, easing = Ease)) },
                ) { route -> holder.SaveableStateProvider(route.name) { CompositionLocalProvider(LocalFloor provides floor) { Screen(app, route) } } }
                if (bar) BottomBar(app)
            }
        }
        BottomSheet(app.sheet == Sheet.more, "More", { app.sheet = Sheet.none }) { MoreList(app) }
        BottomSheet(app.sheet == Sheet.context, "What it may use", { app.sheet = Sheet.none }) { ContextList(app) }
        BottomSheet(app.sheet == Sheet.model, "Who answers", { app.sheet = Sheet.none }) { ModelPicker(app) }
    }
}

@Composable private fun Screen(app: AppModel, route: Route) = Box(Modifier.fillMaxSize().semantics { paneTitle = route.title }) {
    when (route) {
        Route.home -> HomeScreen(app)
        Route.chat -> ChatScreen(app)
        Route.voice -> VoiceScreen(app)
        Route.search -> SearchScreen(app)
        Route.projects -> ProjectsScreen(app)
        Route.goals -> GoalsScreen(app)
        Route.memory -> MemoryScreen(app)
        Route.history -> HistoryScreen(app)
        Route.activity -> ActivityScreen(app)
        Route.tools -> ToolsScreen(app)
        Route.notifications -> NotificationsScreen(app)
        Route.settings -> SettingsScreen(app)
        Route.models -> ModelsScreen(app)
        Route.privacy -> PrivacyScreen(app)
        Route.transfer -> TransferScreen(app)
        Route.backup -> BackupScreen(app)
        Route.problems -> ProblemsScreen(app)
        Route.welcome -> WelcomeScreen(app)
    }
}

/** Space for the status bar, unless the preview bar already keeps it free. */
@Composable fun Modifier.underStatusBar(app: AppModel) = if (app.preview == null) statusBarsPadding() else this

private fun unread(app: AppModel) = if (app.phase == ScreenPhase.success) app.samples?.notices?.count { it.unread } ?: 0 else 0

/** Four places and More. Everything that is not a tab lives behind More, so More is lit there. */
@Composable private fun BottomBar(app: AppModel) = Column(Modifier.fillMaxWidth().background(LocalLook.current.surface)) {
    Hairline()
    Row(Modifier.fillMaxWidth().navigationBarsPadding().padding(horizontal = 6.dp, vertical = 6.dp).selectableGroup(), Arrangement.spacedBy(2.dp)) { TabItems(app) { Modifier.weight(1f) } }
}

@Composable private fun Rail(app: AppModel) = Row(Modifier.fillMaxHeight().background(LocalLook.current.surface)) {
    Column(Modifier.windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Start + WindowInsetsSides.Vertical)).width(92.dp).fillMaxHeight().padding(6.dp).selectableGroup(), Arrangement.spacedBy(6.dp, Alignment.CenterVertically)) { TabItems(app) { Modifier.fillMaxWidth() } }
    Box(Modifier.width(1.dp).fillMaxHeight().background(LocalLook.current.line))
}

@Composable private fun TabItems(app: AppModel, modifier: @Composable () -> Modifier) {
    val now = app.nav.current
    Route.tabs.forEach { r -> TabItem(r.icon, r.title, now == r, false, modifier()) { app.open(r) } }
    TabItem(Icon.more, "More", now !in Route.tabs, unread(app) > 0, modifier()) { app.sheet = Sheet.more }
}

@Composable private fun TabItem(icon: Icon, title: String, on: Boolean, news: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val look = LocalLook.current
    val density = LocalDensity.current
    // Five words share one row, so they stop growing at 130%. The names are read aloud in full anyway.
    CompositionLocalProvider(LocalDensity provides Density(density.density, density.fontScale.coerceAtMost(1.3f))) {
        Column(
            modifier.clip(PixelShape()).background(if (on) look.raised else Color.Transparent).selectable(on, role = Role.Tab, onClick = onClick)
                .semantics { contentDescription = if (news) "$title, something new" else title }.heightIn(min = 56.dp).padding(vertical = 7.dp),
            Arrangement.spacedBy(4.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
        ) {
            Box { PixelIcon(icon, if (on) look.text else look.soft); if (news) LitPixel(Modifier.align(Alignment.TopEnd).offset(4.dp, (-1).dp)) }
            Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) { if (on) LitPixel(); T(title, Type.caption, if (on) look.text else look.soft, medium = on, lines = 1) }
        }
    }
}

@Composable private fun MoreList(app: AppModel) {
    val all = listOf(Route.search, Route.voice, Route.goals, Route.history, Route.activity, Route.tools, Route.notifications, Route.settings)
    Column(Modifier.fillMaxWidth()) {
        all.forEach { r ->
            val n = if (r == Route.notifications) unread(app) else 0
            Row(
                Modifier.fillMaxWidth().clip(PixelShape()).background(if (app.nav.current == r) LocalLook.current.raised else Color.Transparent).selectable(app.nav.current == r, role = Role.Button) { app.open(r) }.heightIn(min = 52.dp).padding(horizontal = 12.dp, vertical = 8.dp),
                Arrangement.spacedBy(14.dp), Alignment.CenterVertically,
            ) {
                PixelIcon(r.icon, LocalLook.current.soft)
                T(r.title, medium = app.nav.current == r, modifier = Modifier.weight(1f))
                if (n > 0) T("$n new", Type.caption, LocalLook.current.accent)
            }
        }
        DebugTools.MoreRow(app)
    }
}

/** A panel from below. Back, a tap outside and the cross close it. */
@Composable private fun BottomSheet(open: Boolean, title: String, close: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val look = LocalLook.current
    BackHandler(open, close)
    // A sheet covers the text field, so the keyboard and the text handles go with it.
    val typing = LocalFocusManager.current
    LaunchedEffect(open) { if (open) typing.clearFocus() }
    val time = if (look.still) 0 else Tokens.Motion.normal
    AnimatedVisibility(open, enter = fadeIn(tween(time)), exit = fadeOut(tween(time))) {
        Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.55f)).clickable(remember { MutableInteractionSource() }, null, onClickLabel = "Close", onClick = close).semantics { contentDescription = "Close $title" })
    }
    AnimatedVisibility(open, Modifier.fillMaxSize(), enter = slideInVertically(tween(time, easing = Ease)) { it / 3 } + fadeIn(tween(time)), exit = slideOutVertically(tween(time, easing = Ease)) { it / 3 } + fadeOut(tween(time))) {
        Box(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing).padding(8.dp), Alignment.BottomCenter) {
            Column(Modifier.widthIn(max = 520.dp).fillMaxWidth().panel(8).semantics { paneTitle = title; dismiss { close(); true } }.verticalScroll(rememberScrollState()).padding(start = 12.dp, end = 12.dp, top = 8.dp, bottom = 16.dp)) {
                Row(Modifier.fillMaxWidth().padding(start = 12.dp, bottom = 4.dp), verticalAlignment = Alignment.CenterVertically) { T(title, Type.head, modifier = Modifier.weight(1f), heading = true); IconButton(Icon.close, "Close", onClick = close) }
                content()
            }
        }
    }
}

/** The bar of most screens: back when there is somewhere to go back to, the orb, the title, one action, and voice. */
@Composable fun TopBar(app: AppModel, route: Route, action: (@Composable RowScope.() -> Unit)? = null) = Row(
    Modifier.fillMaxWidth().underStatusBar(app).padding(start = if (route in Route.tabs) 12.dp else 4.dp, end = 8.dp, top = 6.dp, bottom = 6.dp).heightIn(min = 52.dp),
    Arrangement.spacedBy(2.dp), Alignment.CenterVertically,
) {
    if (route !in Route.tabs) IconButton(Icon.back, "Back") { app.back() }
    Orb(app.orb, 48.dp, app.orbNote)
    Headline(route.title, Modifier.weight(1f).padding(start = 8.dp))
    action?.invoke(this)
    IconButton(Icon.voice, "Talk") { app.open(Route.voice) }
}

/** Bar and scrolling content, never wider than is comfortable to read. */
@Composable fun Page(app: AppModel, route: Route, action: (@Composable RowScope.() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxSize()) {
    TopBar(app, route, action)
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), horizontalAlignment = Alignment.CenterHorizontally) {
        Column(Modifier.widthIn(max = PageWidth).fillMaxWidth().padding(horizontal = Tokens.Layout.gutter.dp).padding(top = 8.dp, bottom = 28.dp + LocalFloor.current), Arrangement.spacedBy(24.dp), content = content)
    }
}
val PageWidth: Dp = 720.dp
/** Lower than this is a phone on its side. */
val LowHeight: Dp = 440.dp

/** The note under an empty state. In the preview the state shows how it will look later, so it has no note. */
fun AppModel.later(route: Route) = if (preview == null) route.copy.later else ""
