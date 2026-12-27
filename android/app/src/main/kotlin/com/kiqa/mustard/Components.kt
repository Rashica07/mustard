package com.kiqa.mustard

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.core.InlineText
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.StateCopy

// Buttons

@Suppress("EnumEntryName") enum class Kind { primary, secondary, quiet, danger }

@Composable fun ActionButton(title: String, icon: Icon? = null, kind: Kind = Kind.secondary, modifier: Modifier = Modifier, enabled: Boolean = true, label: String = "", onClick: () -> Unit) {
    val look = LocalLook.current
    val ink = when (kind) { Kind.primary -> look.onFill; Kind.danger -> look.danger; else -> look.text }
    val back = when (kind) { Kind.primary -> look.fill; Kind.quiet -> Color.Transparent; else -> look.surface }
    val shape = PixelShape()
    Row(
        modifier.alpha(if (enabled) 1f else 0.5f).clip(shape).background(back)
            .let { if (kind == Kind.secondary || kind == Kind.danger) it.border(1.dp, if (kind == Kind.danger) look.danger else look.edge, shape) else it }
            .clickable(enabled, onClickLabel = null, role = Role.Button, onClick = onClick)
            .let { if (label.isNotEmpty()) it.semantics { contentDescription = label } else it }
            .heightIn(min = 48.dp).padding(horizontal = 16.dp, vertical = 8.dp),
        Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
    ) { if (icon != null) PixelIcon(icon, ink); T(title, Type.body, ink, medium = true, align = TextAlign.Center) }
}

/** 48 dp to touch, however small the picture is. */
@Composable fun IconButton(icon: Icon, label: String, modifier: Modifier = Modifier, filled: Boolean = false, quiet: Boolean = false, over: Boolean = false, onClick: () -> Unit) {
    val look = LocalLook.current
    val shape = PixelShape()
    Box(
        modifier.size(48.dp).clip(shape).background(if (filled) look.fill else if (over) look.canvas.copy(alpha = 0.82f) else Color.Transparent)
            .clickable(role = Role.Button, onClick = onClick).semantics { contentDescription = label },
        Alignment.Center,
    ) { PixelIcon(icon, if (filled) look.onFill else if (quiet) look.faint else look.text, size = if (quiet) 14.dp else 20.dp) }
}

/** Buttons beside each other when they fit, below each other when they do not. */
@OptIn(ExperimentalLayoutApi::class)
@Composable fun Buttons(modifier: Modifier = Modifier, centred: Boolean = false, content: @Composable () -> Unit) =
    FlowRow(modifier, Arrangement.spacedBy(8.dp, if (centred) Alignment.CenterHorizontally else Alignment.Start), Arrangement.spacedBy(8.dp)) { content() }

// Small pieces

@Composable fun Tag(text: String) = T(text, Type.caption, LocalLook.current.soft, Modifier.clip(PixelShape(2)).background(LocalLook.current.raised).padding(horizontal = 8.dp, vertical = 4.dp))

/** A heading with an optional note at the right end, so the row is balanced. */
@Composable fun SectionTitle(title: String, note: String = "") = if (largeText()) Column(Modifier.fillMaxWidth().padding(bottom = 10.dp)) { T(title, Type.title, heading = true); if (note.isNotEmpty()) T(note, Type.caption, LocalLook.current.faint) } else Row(Modifier.fillMaxWidth().padding(bottom = 10.dp), Arrangement.spacedBy(12.dp)) {
    T(title, Type.title, modifier = Modifier.alignByBaseline().weight(1f), heading = true)
    if (note.isNotEmpty()) T(note, Type.caption, LocalLook.current.faint, Modifier.alignByBaseline().widthIn(max = 170.dp), align = TextAlign.End)
}

@Composable fun Section(title: String, note: String = "", content: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxWidth()) { SectionTitle(title, note); Column(verticalArrangement = Arrangement.spacedBy(10.dp), content = content) }

@Composable fun Hairline(modifier: Modifier = Modifier) = Box(modifier.fillMaxWidth().height(1.dp).background(LocalLook.current.line))

/** Rows in one block with hairlines between them. With [onClick] every row can be pressed. */
@Composable fun <T> RowList(items: List<T>, onClick: ((T) -> Unit)? = null, row: @Composable RowScope.(T) -> Unit) = Column(Modifier.fillMaxWidth().panel()) {
    items.forEachIndexed { i, item ->
        if (i > 0) Hairline(Modifier.padding(horizontal = 16.dp))
        Row(
            Modifier.fillMaxWidth().let { if (onClick != null) it.clickable(role = Role.Button) { onClick(item) } else it }.heightIn(min = 56.dp).padding(horizontal = 16.dp, vertical = 12.dp),
            Arrangement.spacedBy(14.dp), Alignment.CenterVertically,
        ) { row(item) }
    }
}

/** Title and a line below. */
@Composable fun Words(title: String, text: String = "", modifier: Modifier = Modifier, colour: Color = LocalLook.current.text, medium: Boolean = true, below: Color = LocalLook.current.soft) =
    Column(modifier, Arrangement.spacedBy(2.dp)) { T(title, Type.body, colour, medium = medium); if (text.isNotEmpty()) T(text, Type.small, below) }

@Composable fun RowScope.Info(icon: Icon?, title: String, text: String = "", note: String = "", next: Boolean = false) {
    val look = LocalLook.current
    if (icon != null) PixelIcon(icon, look.soft)
    Body(note) { Words(title, text) }
    if (next) PixelIcon(Icon.next, look.faint, size = 14.dp)
}

/** The words of a row and the note at its end. With large text the note goes below, so the words keep their width. */
@Composable fun RowScope.Body(note: String, words: @Composable ColumnScope.() -> Unit) {
    val large = largeText()
    Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { words(); if (large && note.isNotEmpty()) T(note, Type.caption, LocalLook.current.faint) }
    if (!large && note.isNotEmpty()) RowNote(note)
}

@Composable fun RowNote(text: String) = T(text, Type.caption, LocalLook.current.faint, Modifier.widthIn(max = 130.dp), align = TextAlign.End)

/** Buttons in a row where exactly one is on. They share the width evenly, or stand below each other when a word would not fit. */
@Composable fun <V> Choice(label: String, options: List<Pair<V, String>>, value: V, modifier: Modifier = Modifier, onChange: (V) -> Unit) {
    val look = LocalLook.current
    val measure = rememberTextMeasurer()
    val words = style(Type.small, true)
    val density = LocalDensity.current
    BoxWithConstraints(modifier.fillMaxWidth().clip(PixelShape()).background(look.raised).padding(3.dp).semantics { contentDescription = label }.selectableGroup()) {
        val widest = with(density) { options.maxOf { measure.measure(it.second, words, maxLines = 1).size.width }.toDp() } + 26.dp
        val columns = listOf(options.size, if (options.size % 2 == 0) options.size / 2 else 1, 1).first { n -> n == 1 || widest * n + 2.dp * (n - 1) <= maxWidth }
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            options.chunked(columns).forEach { row ->
                Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(2.dp)) {
                    row.forEach { (v, name) ->
                        val on = v == value
                        Row(
                            Modifier.weight(1f).heightIn(min = 48.dp).clip(PixelShape(3)).background(if (on) look.canvas else Color.Transparent).selectable(on, role = Role.RadioButton) { onChange(v) }.padding(horizontal = 6.dp, vertical = 6.dp),
                            Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
                        ) { if (on) LitPixel(); T(name, Type.small, if (on) look.text else look.soft, medium = on, align = TextAlign.Center) }
                    }
                }
            }
        }
    }
}

/** A row that is a switch. The whole row can be pressed. */
@Composable fun SwitchRow(title: String, text: String, on: Boolean, onChange: (Boolean) -> Unit) {
    val look = LocalLook.current
    Row(Modifier.fillMaxWidth().toggleable(on, role = Role.Switch, onValueChange = onChange).heightIn(min = 56.dp).padding(horizontal = 16.dp, vertical = 12.dp), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
        Words(title, text, Modifier.weight(1f))
        Box(Modifier.size(52.dp, 28.dp).clip(PixelShape(3)).background(if (on) look.fill else look.raised).border(1.dp, if (on) look.fill else look.edge, PixelShape(3)).padding(4.dp), if (on) Alignment.CenterEnd else Alignment.CenterStart) {
            Box(Modifier.size(20.dp).clip(PixelShape(2)).background(if (on) look.onFill else look.faint))
        }
    }
}

/** A grid that only uses column counts which leave no item alone on the last row. Cells in a row are equally high. */
@Composable fun <T> EvenGrid(items: List<T>, columns: List<Int>, cell: Dp, gap: Dp = 8.dp, rowGap: Dp = 8.dp, view: @Composable (T, Modifier) -> Unit) = BoxWithConstraints(Modifier.fillMaxWidth()) {
    val wide = cell * LocalDensity.current.fontScale
    val n = columns.firstOrNull { wide * it + gap * (it - 1) <= maxWidth } ?: columns.last()
    Column(verticalArrangement = Arrangement.spacedBy(rowGap)) {
        items.chunked(n).forEach { row -> Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), Arrangement.spacedBy(gap)) { row.forEach { view(it, Modifier.weight(1f).fillMaxHeight()) } } }
    }
}

/** Icon and words with a hairline above, for short lists of facts. */
@Composable fun FactCell(icon: Icon?, title: String, text: String, modifier: Modifier = Modifier) = Column(modifier) {
    Hairline()
    Row(Modifier.padding(vertical = 12.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { if (icon != null) PixelIcon(icon, LocalLook.current.soft); Words(title, text) }
}

// States

/** What a screen says while something is not built. Always the same shape, so it is recognised at once. */
@Composable fun LaterNote(text: String, modifier: Modifier = Modifier, centred: Boolean = false) {
    if (text.isEmpty()) return
    val look = LocalLook.current
    val tag = @Composable { T("Not built yet", Type.caption, look.onFill, Modifier.clip(PixelShape(2)).background(look.fill).padding(horizontal = 8.dp, vertical = 4.dp), medium = true) }
    if (centred) Column(modifier.semantics(mergeDescendants = true) { }, Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) { tag(); T(text, Type.small, look.soft, align = TextAlign.Center) }
    else Row(modifier.semantics(mergeDescendants = true) { }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { tag(); T(text, Type.small, look.soft, Modifier.weight(1f)) }
}

/** Picture above the words on a phone, beside them when there is room. */
@Composable fun EmptyBlock(art: String, copy: StateCopy, later: String = "", extra: @Composable () -> Unit = {}) = BoxWithConstraints(Modifier.fillMaxWidth()) {
    val look = LocalLook.current
    if (maxWidth >= 560.dp * LocalDensity.current.fontScale) {
        Row(Modifier.fillMaxWidth().padding(vertical = 16.dp), Arrangement.spacedBy(32.dp), Alignment.CenterVertically) {
            Art(art, cell = 4.dp)
            Column(Modifier.weight(1f), Arrangement.spacedBy(12.dp)) { T(copy.title, Type.head, heading = true); T(copy.body, color = look.soft); extra(); LaterNote(later) }
        }
    } else {
        Column(Modifier.fillMaxWidth().padding(top = 16.dp, bottom = 8.dp), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally) {
            Art(art)
            Spacer(Modifier.height(4.dp))
            T(copy.title, Type.head, align = TextAlign.Center, heading = true)
            T(copy.body, color = look.soft, align = TextAlign.Center, modifier = Modifier.widthIn(max = 460.dp))
            extra()
            LaterNote(later, Modifier.padding(top = 4.dp), centred = true)
        }
    }
}

/** The start of every loading state: what is happening, and the pixel bar. */
@Composable fun LoadingBlock(copy: StateCopy) = Column(Modifier.fillMaxWidth().semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite }, Arrangement.spacedBy(12.dp)) {
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) { T(copy.title, medium = true, heading = true); T(copy.body, Type.small, LocalLook.current.soft) }
    PixelBar()
}

/** What went wrong, what is safe, and what to do. The code is what you quote when asking for help. */
@Composable fun TroubleBlock(app: AppModel, copy: StateCopy) {
    val look = LocalLook.current
    var tried by rememberSaveable { mutableStateOf(false) }
    Column(Modifier.fillMaxWidth().semantics { liveRegion = LiveRegionMode.Polite }.panel(border = look.danger).padding(16.dp), Arrangement.spacedBy(12.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) { PixelIcon(Icon.problems, look.danger, size = 24.dp); T(copy.title, Type.title, modifier = Modifier.weight(1f), heading = true) }
        T(copy.body, color = look.soft)
        T(copy.code, Type.caption, look.faint, Modifier.semantics { contentDescription = "Code ${copy.code}" })
        val to = copy.to?.takeIf { copy.second.isNotEmpty() }
        // Side by side only when both words fit on one line.
        EvenGrid(listOfNotNull(copy.action, copy.second.takeIf { to != null }), listOf(2, 1).drop(if (to == null) 1 else 0), if (copy.action.length + copy.second.length > 26) 190.dp else 145.dp) { t, m ->
            if (t == copy.action) ActionButton(t, Icon.retry, Kind.primary, m) { tried = true } else ActionButton(t, modifier = m) { to?.let(app::open) }
        }
        if (tried) T("This is a preview, so there is nothing to try again", Type.small, look.faint)
    }
}

@Composable fun GhostRows(n: Int) = Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(20.dp)) {
    repeat(n) { i -> Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) { GhostBar(Modifier.size(20.dp)); Column(Modifier.weight(1f), Arrangement.spacedBy(8.dp)) { GhostBar(Modifier.size((110 + i * 47 % 80).dp, 10.dp)); GhostBar(Modifier.size((160 + i * 83 % 70).dp, 8.dp)) }; GhostBar(Modifier.size(36.dp, 8.dp)) } }
}
@Composable fun GhostCards(n: Int) = Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp)) { repeat(n) { Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(12.dp)) { GhostBar(Modifier.size(160.dp, 14.dp)); GhostBar(Modifier.size(240.dp, 8.dp)); GhostBar(Modifier.fillMaxWidth().height(8.dp)) } } }
@Composable fun GhostChat() = Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(22.dp)) {
    GhostBar(Modifier.align(Alignment.End).size(240.dp, 44.dp)); GhostBar(Modifier.size(300.dp, 10.dp)); GhostBar(Modifier.size(320.dp, 10.dp)); GhostBar(Modifier.size(250.dp, 10.dp)); GhostBar(Modifier.fillMaxWidth().height(90.dp)); GhostBar(Modifier.align(Alignment.End).size(180.dp, 36.dp)); GhostBar(Modifier.size(280.dp, 10.dp))
}

/** Text with bold and code marks. */
fun rich(s: String): AnnotatedString = buildAnnotatedString {
    InlineText.parse(s).forEach { withStyle(SpanStyle(fontWeight = if (it.bold) FontWeight.SemiBold else null, fontFamily = if (it.code) FontFamily.Monospace else null)) { append(it.text) } }
}
/** Text with the searched words lit. */
fun marked(s: String, query: String, accent: Color): AnnotatedString = buildAnnotatedString {
    InlineText.mark(s, query).forEach { if (it.bold) withStyle(SpanStyle(accent, fontWeight = FontWeight.SemiBold, textDecoration = TextDecoration.Underline)) { append(it.text) } else append(it.text) }
}
