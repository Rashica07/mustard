package com.kiqa.mustard

import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.view.WindowInsets
import android.net.Uri
import com.kiqa.mustard.core.RecoveryCode
import com.kiqa.mustard.core.data.ModelChoice
import com.kiqa.mustard.core.data.ReplyState
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import org.junit.Before
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotFocused
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.lifecycle.Lifecycle
import androidx.test.core.app.ActivityScenario
import androidx.test.espresso.Espresso
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.kiqa.mustard.core.ScreenPhase
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.copy
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ScreensTest {
    @get:Rule val ui = createEmptyComposeRule()
    private val context: Context = InstrumentationRegistry.getInstrumentation().targetContext
    private var scene: ActivityScenario<MainActivity>? = null

    /** Each test has its own chats and key, and talks to the stand-in server that tools/android_tests.sh forwards. */
    private fun fresh() {
        (context.applicationContext as MustardApp).session = Session(context, Setup(folder = "test-${System.nanoTime()}", secrets = "test-secrets", gemini = "http://127.0.0.1:8765", services = "http://127.0.0.1:8765"))
    }
    @Before fun ownData() { context.getSharedPreferences("test-secrets", Context.MODE_PRIVATE).edit().remove("gemini-key").remove("nvidia-key").remove("recovery-code").commit(); context.getSharedPreferences("test-secrets-notes", Context.MODE_PRIVATE).edit().clear().commit(); fresh() }
    /** A picture of the screen as it is, kept in the test app's own folder for tools/android_tests.sh to fetch. */
    private fun shot(name: String) {
        ui.waitForIdle()
        val picture = InstrumentationRegistry.getInstrumentation().uiAutomation.takeScreenshot() ?: return
        File(context.filesDir, "shots").apply { mkdirs() }.resolve("$name.png").outputStream().use { picture.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
    }
    private fun until(what: String, done: (AppModel) -> Boolean) { ui.waitUntil(what, 15_000) { model(done) } }

    private fun open(route: Route, phase: ScreenPhase? = null, sheet: Sheet = Sheet.none) {
        val i = Intent(context, MainActivity::class.java).putExtra("route", route.name).putExtra("phase", phase?.name).putExtra("sheet", sheet.name).putExtra("still", true)
        scene?.close()
        scene = ActivityScenario.launch(i)
        ui.waitForIdle()
    }
    private fun model0(): AppModel { var out: AppModel? = null; scene!!.onActivity { out = it.app }; return out!! }
    private fun <T> model(f: (AppModel) -> T): T { var out: T? = null; scene!!.onActivity { out = f(it.app) }; ui.waitForIdle(); @Suppress("UNCHECKED_CAST") return out as T }

    private fun all(n: SemanticsNode): List<SemanticsNode> = listOf(n) + n.children.flatMap(::all)
    private fun name(n: SemanticsNode): String = listOfNotNull(
        n.config.getOrNull(SemanticsProperties.ContentDescription)?.joinToString(" "), n.config.getOrNull(SemanticsProperties.Text)?.joinToString(" ") { it.text },
    ).joinToString(" ").trim()

    /** Every control has words for TalkBack, is big enough to touch, and the orb is there exactly once. */
    private fun check(where: String): List<String> {
        val nodes = all(ui.onRoot().fetchSemanticsNode())
        val density = context.resources.displayMetrics.density
        val controls = nodes.filter { SemanticsActions.OnClick in it.config }
        assertTrue("$where has no controls", controls.isNotEmpty())
        val bad = mutableListOf<String>()
        for (c in controls) {
            val said = name(c)
            if (said.isEmpty()) bad += "$where: a control without a name at ${c.boundsInRoot}"
            // Text fields and selectable text are measured by their box, not by the line of text.
            if (SemanticsActions.SetText in c.config || c.config.getOrNull(SemanticsProperties.Role) == null) continue
            if (c.size.height / density < 47.5 || c.size.width / density < 47.5) bad += "$where: '$said' is only ${(c.size.width / density).toInt()} x ${(c.size.height / density).toInt()} dp"
        }
        val orbs = nodes.count { it.config.getOrNull(SemanticsProperties.ContentDescription)?.contains("Mustard") == true }
        if (orbs != 1) bad += "$where shows the orb $orbs times"
        if (nodes.none { SemanticsProperties.Heading in it.config }) bad += "$where has no heading"
        return bad
    }

    @Test fun everyScreenAndStateHasNamesAndTouchSizes() {
        val bad = mutableListOf<String>()
        open(Route.home)
        for (r in Route.entries) for (p in listOf(null) + ScreenPhase.entries) {
            model { it.show(p, com.kiqa.mustard.core.Samples.read(context.assets.open("samples.json").bufferedReader().readText())); it.start(if (r == Route.home) listOf(r) else listOf(Route.home, r)) }
            bad += check("${r.name}/${p?.name ?: "real"}")
        }
        assertEquals("", bad.joinToString("\n"))
    }

    @Test fun theRealAppShowsNoSampleContentAndSaysWhatIsMissing() {
        open(Route.home)
        for (r in Route.entries.filter { it.phase > 2 && it.copy.later.isNotEmpty() }) {
            model { it.start(listOf(Route.home, r)) }
            for (word in listOf("Greenhouse", "tomatoes")) assertEquals("${r.name} shows sample content", 0, ui.onAllNodesWithText(word, substring = true).fetchSemanticsNodes().size)
            assertTrue("${r.name} does not say it is missing", ui.onAllNodesWithText(r.copy.later, substring = true).fetchSemanticsNodes().isNotEmpty())
        }
    }

    @Test fun moreOpensEveryOtherScreenAndBackReturnsHome() {
        open(Route.home)
        for (t in listOf("Search", "Voice", "Goals", "History", "Activity", "Tools", "Notifications", "Settings")) {
            ui.onNodeWithContentDescription("More").performClick()
            ui.onNodeWithText(t).performScrollTo().performClick()
            assertEquals(t, model { it.nav.current.title })
            // With the keyboard up, the first back closes only the keyboard. That is how Android works.
            if (t == "Search") Espresso.closeSoftKeyboard()
            Espresso.pressBack()
            // On a slow start the keyboard can come up late and take that back press itself.
            if (t == "Search" && model { it.nav.current } != Route.home) Espresso.pressBack()
            assertEquals(Route.home, model { it.nav.current })
        }
        ui.onNodeWithContentDescription("More").performClick()
        Espresso.pressBack()
        assertEquals("back closes the panel first", Sheet.none, model { it.sheet })
        assertEquals(Route.home, model { it.nav.current })
    }

    @Test fun backOnHomeLeavesTheApp() {
        open(Route.home)
        Espresso.pressBackUnconditionally()
        assertTrue(scene!!.state != Lifecycle.State.RESUMED)
    }

    @Test fun withNoAiTheWordsStayAndModelsSaysWhy() {
        open(Route.home)
        ui.onNode(hasSetTextAction()).performTextInput("Water the tomatoes")
        ui.onNodeWithContentDescription("Send").performClick()
        assertEquals(Route.models, model { it.nav.current })
        model { it.open(Route.chat) }
        assertEquals("Water the tomatoes", model { it.draft })
        scene!!.recreate()
        assertEquals("Water the tomatoes", model { it.draft })
        model { it.show(ScreenPhase.failure, com.kiqa.mustard.core.Samples.read(context.assets.open("samples.json").bufferedReader().readText())) }
        assertEquals("And if I only heat the back half?", model { it.draft })
        model { it.show(null, null) }
        assertEquals("the preview must give the real draft back", "Water the tomatoes", model { it.draft })
    }

    /** The whole path a person takes, against the stand-in: key, send, stream, stop, failure, search, delete, backup and restore. */
    @Test fun aChatWorksFromTheKeyToTheRestore() {
        open(Route.chat)
        model { it.session.connect("gemini", "test-key") }
        until("the key connects") { it.session.connected }
        model { it.session.use(ModelChoice("gemini", "gemini-echo")) }
        ui.onNode(hasSetTextAction()).performTextInput("Water the tomatoes")
        ui.onNodeWithContentDescription("Send").performClick()
        until("the reply arrives") { it.session.messages.lastOrNull()?.state == ReplyState.done }
        assertEquals("You said: Water the tomatoes 🌿 done.", model { it.session.messages.last().body })
        assertEquals("", model { it.draft })
        assertEquals("Water the tomatoes", model { it.session.title })
        ui.onNodeWithText("You said: Water the tomatoes 🌿 done.").assertExists()
        assertEquals("the chat screen", "", check("chat/sent").joinToString("\n"))
        shot("chat")

        ui.onNodeWithContentDescription("Ask again").performClick()
        until("a second answer") { !it.session.busy && it.session.messages.last().versions.size == 2 }
        ui.onNodeWithContentDescription("Earlier version").performClick()
        ui.onNodeWithText("1 of 2").assertExists()

        model { it.session.useHere(ModelChoice("gemini", "gemini-slow")) }
        model { it.draft = "count slowly" }
        ui.onNodeWithContentDescription("Send").performClick()
        until("words arrive one by one") { it.session.messages.lastOrNull()?.body?.contains("word3") == true }
        ui.onNodeWithContentDescription("Stop").performClick()
        until("it stops") { !it.session.busy }
        assertEquals(ReplyState.stopped, model { it.session.messages.last().state })
        assertTrue(model { !it.session.messages.last().body.contains("word199") })

        model { it.session.useHere(ModelChoice("gemini", "gemini-limit")) }
        model { it.draft = "too much" }
        ui.onNodeWithContentDescription("Send").performClick()
        until("the limit is reached") { it.session.messages.lastOrNull()?.state == ReplyState.failed }
        ui.onNodeWithText("Too many requests").assertExists()
        ui.onNodeWithText("Google said: Too many requests").assertExists()
        ui.onNodeWithText("AI-04 · HTTP 429").assertExists()
        shot("chat-failed")
        assertEquals("the failed answer", "", check("chat/failed").joinToString("\n"))
        assertTrue(model { it.session.problems.any { p -> p.code == "AI-04" && !p.solved } })
        for (r in listOf(Route.home, Route.history, Route.models, Route.privacy, Route.transfer, Route.backup, Route.problems, Route.settings)) {
            model { it.start(if (r == Route.home) listOf(r) else listOf(Route.home, r)) }
            assertEquals("${r.name} with real data", "", check("${r.name}/live").joinToString("\n"))
            shot(r.name)
        }

        model { it.start(listOf(Route.home, Route.search)) }
        ui.onNode(hasSetTextAction()).performTextInput("tomato")
        assertTrue(model { it.session.search("tomato").isNotEmpty() })
        assertEquals("search results", "", check("search/live").joinToString("\n"))
        shot("search")

        // A backup is made, the chat deleted, a wrong code refused, and the chat brought back.
        val file = Uri.fromFile(File(context.cacheDir, "test.mustardbackup").apply { delete() })
        val code = model { it.session.recoveryCode().first }
        model { it.session.backUp(file, "test.mustardbackup") }
        until("the backup is written") { it.session.backups.size == 1 }
        model { it.session.useHere(ModelChoice("gemini", "gemini-slow")) }
        model { it.openChat(it.session.chats.first().chat.id); it.draft = "still arriving"; it.session.send() }
        model { it.session.delete(it.session.open!!) }
        until("deleted, answer and all") { it.session.chats.isEmpty() && !it.session.anyBusy }
        assertTrue(model { it.session.search("tomato").isEmpty() && it.session.counts().messages == 0 })
        var wrong = ""; var right = ""
        runBlocking { wrong = withContext(Dispatchers.Main) { model0().session.restore(file, RecoveryCode.make()) } }
        assertEquals("That code does not open this file.", wrong)
        runBlocking { right = withContext(Dispatchers.Main) { model0().session.restore(file, code) } }
        assertTrue(right, right.startsWith("Restored"))
        assertEquals(1, model { it.session.chats.size })
        assertTrue(model { it.session.search("tomato").isNotEmpty() })

        // The database and the backup give nothing away without their keys.
        val db = File(context.filesDir, model { it.session.setup.folder } + "/mustard.db")
        for (f in listOf(db, File(context.cacheDir, "test.mustardbackup"))) {
            val raw = f.readBytes().toString(Charsets.ISO_8859_1)
            for (secret in listOf("Water the tomatoes", "test-key", "SQLite format", code.replace("-", ""))) assertTrue("$secret can be read in ${f.name}", secret !in raw)
        }
        model { it.session.deleteEverything() }
        until("everything is gone") { it.session.chats.isEmpty() && it.session.ready.isEmpty() }
    }

    /** Connecting another service from the Models screen, then chatting with it. */
    @Test fun anotherServiceIsAddedByPastingItsKey() {
        open(Route.models)
        ui.onNodeWithText("NVIDIA").performScrollTo().performClick()
        assertEquals("the card for a new service", "", check("models/adding").joinToString("\n"))
        ui.onNodeWithContentDescription("Paste your NVIDIA key").performScrollTo().performTextInput("test-key")
        ui.onNodeWithContentDescription("Save the NVIDIA key").performScrollTo().performClick()
        until("connected and chosen") { it.session.connected && it.session.choice?.provider == "nvidia" }
        assertTrue(model { it.session.models.none { m -> "embed" in m.choice.model } })
        model { it.session.use(ModelChoice("nvidia", "maker/echo")) }
        model { it.open(Route.chat) }
        ui.onNode(hasSetTextAction()).performTextInput("Water the tomatoes")
        ui.onNodeWithContentDescription("Send").performClick()
        until("the reply arrives") { it.session.messages.lastOrNull()?.state == ReplyState.done }
        assertEquals("You said: Water the tomatoes 🌿 done.", model { it.session.messages.last().body })
        model { it.draft = "buy it"; it.session.use(ModelChoice("nvidia", "maker/pay")); it.session.send() }
        until("payment is asked for") { it.session.messages.lastOrNull()?.state == ReplyState.failed }
        ui.onNodeWithText("Payment is needed").assertExists()
    }

    /** What was typed and what had arrived are both there after the app is started again. */
    @Test fun aHalfAnswerAndADraftSurviveARestart() {
        open(Route.chat)
        model { it.session.connect("gemini", "test-key") }
        until("connected") { it.session.connected }
        model { it.session.use(ModelChoice("gemini", "gemini-slow")); it.draft = "count"; it.session.send() }
        until("words arrive") { it.session.messages.lastOrNull()?.body?.contains("word3") == true }
        model { it.draft = "not sent yet"; it.session.stop() }
        // The old session stays alive in the test process, so its answer is ended first. A quit in the middle of an
        // answer is covered by StoreTest.draftsAndHalfAnswersSurviveAQuit.
        until("stopped") { !it.session.anyBusy }
        model { it.session.flush() }
        val setup = model { it.session.setup }
        scene!!.close(); scene = null
        // A second open of the same files is what a new process sees.
        (context.applicationContext as MustardApp).session = Session(context, setup)
        open(Route.chat)
        assertEquals("not sent yet", model { it.draft })
        assertEquals(ReplyState.stopped, model { it.session.messages.last().state })
        assertTrue(model { it.session.messages.last().body.startsWith("word0") })
    }

    @Test fun settingsSurviveARestart() {
        val store = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
        val before = store.getString("settings", null)
        try {
            store.edit().remove("settings").commit()
            scene = ActivityScenario.launch(Intent(context, MainActivity::class.java)); ui.waitForIdle()
            assertEquals("a new install starts with Welcome", Route.welcome, model { it.nav.current })
            repeat(3) { ui.onNodeWithText("Continue").performScrollTo().performClick() }
            ui.onNodeWithText("Open Mustard").performScrollTo().performClick()
            model { it.open(Route.settings) }
            ui.onNodeWithText("Dark").performClick()
            ui.onNodeWithContentDescription("Autumn").performScrollTo().performClick()
            scene!!.close()
            scene = ActivityScenario.launch(Intent(context, MainActivity::class.java)); ui.waitForIdle()
            assertEquals(Route.home, model { it.nav.current })
            assertEquals("autumn", model { it.season.name })
            assertEquals("dark", model { it.settings.theme.name })
        } finally { store.edit().putString("settings", before).commit() }
    }

    @Test fun anEmptyChatOpensAtTheTopAfterALongOne() {
        fun top() = ui.onNodeWithText(Route.chat.copy.empty.title).fetchSemanticsNode().boundsInRoot
        open(Route.chat)
        val before = top()
        model { it.show(ScreenPhase.success, com.kiqa.mustard.core.Samples.read(context.assets.open("samples.json").bufferedReader().readText())) }
        model { it.show(null, null) }
        ui.waitForIdle()
        assertTrue("the heading must be visible", before.height > 0)
        assertEquals(before, top())
    }

    /** A phone on its side is low, and beside the rail nothing else keeps a screen clear of the gesture bar. */
    @Test fun onItsSideTheMainButtonsStayAboveTheGestureBar() {
        fun lowest(what: String) = all(ui.onRoot().fetchSemanticsNode()).filter { SemanticsActions.OnClick in it.config && name(it) == what }.maxOf { it.positionInWindow.y + it.size.height }
        open(Route.voice)
        try {
            scene!!.onActivity { it.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE }
            ui.waitUntil(5_000) { model { it.nav; true } && context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE }
            for ((route, button) in listOf(Route.voice to "Hold to talk", Route.voice to "Type instead", Route.chat to "Send", Route.home to "Send", Route.welcome to "Continue")) {
                model { it.start(listOf(Route.home, route)) }
                var end = 0
                scene!!.onActivity { a -> end = a.window.decorView.height - a.window.decorView.rootWindowInsets.getInsets(WindowInsets.Type.navigationBars()).bottom }
                assertTrue("the window should be wide and low", end in 1..1100)
                assertTrue("'$button' ends at ${lowest(button)}, the gesture bar starts at $end", lowest(button) <= end)
            }
        } finally { scene!!.onActivity { it.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED } }
    }

    @Test fun theChatHeaderMakesRoomWhenTheWindowIsLow() {
        fun plates() = ui.onAllNodesWithText("Mustard").fetchSemanticsNodes().size
        open(Route.chat)
        assertEquals("the name stands under the orb", 1, plates())
        try {
            scene!!.onActivity { it.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE }
            ui.waitUntil(5_000) { model { it.nav; true } && context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE }
            ui.waitUntil(5_000) { plates() == 0 }
        } finally { scene!!.onActivity { it.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED } }
    }

    @Test fun aGoalCanBeTickedInThePreviewAndTheRealPageHasNone() {
        open(Route.goals)
        assertEquals(0, ui.onAllNodesWithContentDescription("Finished: ", substring = true).fetchSemanticsNodes().size)
        model { it.show(ScreenPhase.success, com.kiqa.mustard.core.Samples.read(context.assets.open("samples.json").bufferedReader().readText())) }
        val box = ui.onNodeWithContentDescription("Finished: Grow tomatoes through the winter")
        box.assertIsOff().performClick()
        box.assertIsOn()
    }

    @Test fun openingASheetPutsTheKeyboardAway() {
        open(Route.chat)
        val box = ui.onNode(hasSetTextAction())
        box.performClick()
        box.assertIsFocused()
        ui.onNodeWithContentDescription("Choose what it may use").performClick()
        box.assertIsNotFocused()
    }

    @Test fun theAppAsksOnlyForTheInternet() {
        val asked = context.packageManager.getPackageInfo(context.packageName, PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong())).requestedPermissions?.toList().orEmpty()
        assertEquals(listOf("android.permission.INTERNET"), asked.filter { !it.startsWith(context.packageName) && it != "android.permission.REORDER_TASKS" })
    }
}
