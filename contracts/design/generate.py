#!/usr/bin/env python3
"""Turns contracts/design into Swift and Kotlin, and copies pictures, sounds, font and samples into both apps.

  python3 contracts/design/generate.py           write everything
  python3 contracts/design/generate.py --check   change nothing, fail if anything is out of date

It refuses to write if a text or accent colour is too weak to read on any background.
"""
import json, re, shutil, sys, tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
SWIFT = ROOT / "apple/MustardCore/Sources/MustardCore/Generated"
SWIFT_RES = ROOT / "apple/Mustard/Resources"
KOTLIN = ROOT / "android/core/src/main/kotlin/com/kiqa/mustard/core/generated"
ANDROID = ROOT / "android/app/src"
SPECS = ROOT / "docs/screens"
load = lambda n: json.loads((HERE / n).read_text())
tokens, seasons, orb, routes, screens = (load(n + ".json") for n in ("tokens", "seasons", "orb", "routes", "screens"))
ERRORS = load("errors.json")["errors"]
DB = ROOT / "contracts/db"
WARN = "Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead."


def luminance(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    r, g, b = (v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    x, y = sorted((luminance(a), luminance(b)), reverse=True)
    return (x + 0.05) / (y + 0.05)


def check_contrast():
    bad = []
    for mode, c in tokens["colour"].items():
        pairs = [(a, c[a], b, need) for a, b, need in tokens["contrast"]]
        for s, v in tokens["season"].items():
            pairs += [(f"{s} accent", v[mode], b, 4.5) for b in ("canvas", "surface", "raised")]
        bad += [f"{mode}: {n} on {b} is {contrast(h, c[b]):.2f}, needs {need}" for n, h, b, need in pairs if contrast(h, c[b]) < need]
    if bad: sys.exit("Colours too weak to read:\n  " + "\n  ".join(bad))


def icons():
    out = {}
    for block in re.split(r"^= ", (HERE / "icons.txt").read_text(), flags=re.M)[1:]:
        name, *rows = block.strip().split("\n")
        assert len(rows) == 12 and all(len(r) == 12 for r in rows), name
        out[name] = [int(r.replace("#", "1").replace(".", "0"), 2) for r in rows]
    return out


q = lambda s: json.dumps(s, ensure_ascii=False).replace("$", "\\$")
def qs(s): return json.dumps(s, ensure_ascii=False)          # Swift
rid = lambda s: s or None
ICONS, R, S, F = icons(), routes["routes"], screens["screens"], screens["facts"]
num = lambda v: repr(float(v))


def swift():
    L = [f"// {WARN}", "", "public enum Icon: String, CaseIterable, Sendable, Codable {"]
    L += [f"  case {n}" for n in ICONS] + ["", "  /// 12 rows of 12 bits, leftmost pixel is the highest bit.", "  public var rows: [UInt16] {", "    switch self {"]
    L += [f"    case .{n}: [{', '.join(map(str, r))}]" for n, r in ICONS.items()] + ["    }", "  }", "}", ""]
    files = {"Icons.swift": "\n".join(L)}

    L = [f"// {WARN}", "", "public enum Route: String, CaseIterable, Sendable, Codable, Hashable {"] + [f"  case {r['id']}" for r in R] + ["}", "",
        "public enum RouteGroup: String, Sendable { case main, library, agent, system, none }", "public enum OrbPlace: String, Sendable { case hero, header, bar }", "",
        "public struct RouteInfo: Sendable {", "  public let title, spec: String", "  public let icon: Icon", "  public let group: RouteGroup", "  public let orb: OrbPlace", "  public let key: String", "  public let phase: Int", "}", "",
        "extension Route {", f"  public static let tabs: [Route] = [{', '.join('.' + t for t in routes['tabs'])}]", "  public var info: RouteInfo {", "    switch self {"]
    L += [f"    case .{r['id']}: RouteInfo(title: {qs(r['title'])}, spec: {qs(r['spec'])}, icon: .{r['icon']}, group: .{r['group']}, orb: .{r['orb']}, key: {qs(r['key'])}, phase: {r['phase']})" for r in R] + ["    }", "  }", "}", ""]
    files["Routes.swift"] = "\n".join(L)

    st = lambda d: f"StateCopy(title: {qs(d['title'])}, body: {qs(d['body'])}, action: {qs(d.get('action', ''))}, second: {qs(d.get('second', ''))}, to: {'.' + d['to'] if d.get('to') else 'nil'}, code: {qs(d.get('code', ''))})"
    L = [f"// {WARN}", "", "public struct StateCopy: Sendable {", "  public let title, body, action, second: String", "  public let to: Route?", "  public let code: String", "}", "",
        "public struct ScreenCopy: Sendable {", "  public let purpose, success, later: String", "  public let loading, empty, failure: StateCopy", "}", "", "extension Route {", "  public var copy: ScreenCopy {", "    switch self {"]
    for r in R:
        c = S[r["id"]]
        L += [f"    case .{r['id']}: ScreenCopy(purpose: {qs(c['purpose'])}, success: {qs(c['success'])}, later: {qs(c['later'])},", f"      loading: {st(c['loading'])},", f"      empty: {st(c['empty'])},", f"      failure: {st(c['failure'])})"]
    L += ["    }", "  }", "}", "", "public struct Fact: Sendable {", "  public let icon: Icon?", "  public let title, body, extra: String", "}", "", "/// True statements about the app, shown while a feature is still to come.", "public enum Facts {"]
    for k, rows in F.items(): L += [f"  public static let {k}: [Fact] = ["] + [f"    {fact(row, 'swift')}," for row in rows] + ["  ]"]
    files["Screens.swift"] = "\n".join(L + ["}", ""])

    L = [f"// {WARN}", "", "public struct Palette: Sendable, Equatable {", f"  public let {', '.join(tokens['colour']['dark'])}: UInt32", "}", "", "public struct Speck: Sendable, Equatable {", "  public let fall, sway, size, colour: Double", "}", "",
        "public struct SeasonLook: Sendable {", "  public let name: String", "  public let dark, light, orb, orb2: UInt32", "  /// Which part of the landscape the small picture shows: art pixels right of the middle, and up from the ground.", "  public let tileShift, tileLift: Double", "  public let speck: Speck", "}", "", "public enum Season: String, CaseIterable, Sendable, Codable { case " + ", ".join(tokens["season"]) + " }", "", "public enum Tokens {"]
    for m, c in tokens["colour"].items(): L.append(f"  public static let {m} = Palette({', '.join(f'{k}: 0x{v}' for k, v in c.items())})")
    L += ["  public static func look(_ season: Season) -> SeasonLook {", "    switch season {"]
    for s, v in tokens["season"].items(): L.append(f"    case .{s}: SeasonLook(name: {qs(v['name'])}, dark: 0x{v['dark']}, light: 0x{v['light']}, orb: 0x{v['orb']}, orb2: 0x{v['orb2']}, tileShift: {v['tile'][0]}, tileLift: {v['tile'][1]}, speck: Speck({', '.join(f'{k}: {num(x)}' for k, x in v['speck'].items())}))")
    L += ["    }", "  }"]
    for group, d in (("Space", tokens["space"]), ("Pixel", tokens["pixel"]), ("TypeSize", tokens["type"]["mac"]), ("Layout", tokens["layout"]["mac"])):
        L += [f"  public enum {group} {{"] + [f"    public static let {k}: Double = {v}" for k, v in d.items()] + ["  }"]
    m = tokens["motion"]
    L += ["  public enum Motion {"] + [f"    public static let {k}: Double = {m[k] / 1000}" for k in ("quick", "normal", "slow", "blockStep")] + [f"    public static let curve: [Double] = {m['curve']}", "  }", f"  public static let textScales: [Double] = {tokens['textScales']}", "}", ""]
    files["Tokens.swift"] = "\n".join(L)

    keys = [k for k in orb["states"]["idle"] if k not in ("label", "meaning", "fps")]
    L = [f"// {WARN}", "", "public enum OrbState: String, CaseIterable, Sendable, Codable { case " + ", ".join(orb["states"]) + " }", "", "public struct OrbPose: Sendable, Equatable {", f"  public var {', '.join(keys)}: Double", "}", "", "extension OrbState {",
        f"  public static let priority: [OrbState] = [{', '.join('.' + p for p in orb['priority'])}]", f"  public static let settleSeconds: Double = {orb['settleSeconds']}"]
    for field, typ in (("label", "String"), ("meaning", "String"), ("fps", "Int")):
        L += [f"  public var {field}: {typ} {{", "    switch self {"] + [f"    case .{s}: {qs(v[field]) if typ == 'String' else v[field]}" for s, v in orb["states"].items()] + ["    }", "  }"]
    L += ["  public var pose: OrbPose {", "    switch self {"] + [f"    case .{s}: OrbPose({', '.join(f'{k}: {num(v[k])}' for k in keys)})" for s, v in orb["states"].items()] + ["    }", "  }", "}", ""]
    L += ["public enum OrbShader {", '  public static let source = #"""', (HERE / "orb.shader").read_text().rstrip(), '"""#', "}", ""]
    files["Orb.swift"] = "\n".join(L)

    md = lambda s: f"MonthDay({int(s[:2])}, {int(s[3:])})"
    L = [f"// {WARN}", "", "public enum SeasonCalendar: String, CaseIterable, Sendable, Codable {", "  case " + ", ".join(seasons["calendars"]), f"  public static let standard: SeasonCalendar = .{seasons['defaultCalendar']}", "  public var starts: [(Season, MonthDay)] {", "    switch self {"]
    L += [f"    case .{n}: [{', '.join(f'(.{s}, {md(d)})' for s, d in c.items())}]" for n, c in seasons["calendars"].items()] + ["    }", "  }", "}", "", "public enum SeasonFacts {", f"  public static let christmasFrom = {md(seasons['christmas']['from'])}", f"  public static let christmasTo = {md(seasons['christmas']['to'])}", f"  public static let southernRegions: Set<String> = [{', '.join(qs(r) for r in seasons['southernRegions'])}]", "}", ""]
    files["Seasons.swift"] = "\n".join(L)
    return {SWIFT / k: v for k, v in files.items()}


def fact(row, lang):
    if isinstance(row, dict): row = [row["icon"], row["title"], row["body"]]
    icon = row[0] if row[0] in ICONS and row[0] == row[0].lower() or row[0] in ("voiceOff",) else None
    rest = row[1:] if icon and len(row) > 2 else row
    if not (icon and len(row) > 2): icon = None
    t, b, e = (list(rest) + ["", "", ""])[:3]
    if lang == "swift": return f"Fact(icon: {'.' + icon if icon else 'nil'}, title: {qs(t)}, body: {qs(b)}, extra: {qs(e)})"
    return f"Fact({'Icon.' + icon if icon else 'null'}, {q(t)}, {q(b)}, {q(e)})"


def kotlin():
    head = [f"// {WARN}", "@file:Suppress(\"EnumEntryName\", \"MagicNumber\", \"MaxLineLength\")", "", "package com.kiqa.mustard.core.generated", ""]
    files = {}
    files["Icons.kt"] = "\n".join(head + ["/** 12 rows of 12 bits, leftmost pixel is the highest bit. */", "enum class Icon(vararg val rows: Int) {"] + [f"    {'`context`' if n == 'context' else n}({', '.join(map(str, r))})," for n, r in ICONS.items()] + ["}", ""])  # 'context(' starts a context parameter in Kotlin
    files["Routes.kt"] = "\n".join(head + ["enum class RouteGroup { main, library, agent, system, none }", "enum class OrbPlace { hero, header, bar }", "", "enum class Route(val title: String, val spec: String, val icon: Icon, val group: RouteGroup, val orb: OrbPlace, val phase: Int) {"]
        + [f"    {r['id']}({q(r['title'])}, {q(r['spec'])}, Icon.{r['icon']}, RouteGroup.{r['group']}, OrbPlace.{r['orb']}, {r['phase']})," for r in R] + ["    ;", "", "    companion object {", f"        val tabs = listOf({', '.join(routes['tabs'])})", "    }", "}", ""])
    st = lambda d: f"StateCopy({q(d['title'])}, {q(d['body'])}, {q(d.get('action', ''))}, {q(d.get('second', ''))}, {'Route.' + d['to'] if d.get('to') else 'null'}, {q(d.get('code', ''))})"
    L = head + ["data class StateCopy(val title: String, val body: String, val action: String, val second: String, val to: Route?, val code: String)", "", "data class ScreenCopy(val purpose: String, val success: String, val later: String, val loading: StateCopy, val empty: StateCopy, val failure: StateCopy)", "", "val Route.copy: ScreenCopy get() = copies.getValue(this)", "", "private val copies: Map<Route, ScreenCopy> = mapOf("]
    for r in R:
        c = S[r["id"]]; L += [f"    Route.{r['id']} to ScreenCopy(", f"        {q(c['purpose'])},", f"        {q(c['success'])},", f"        {q(c['later'])},", f"        {st(c['loading'])},", f"        {st(c['empty'])},", f"        {st(c['failure'])},", "    ),"]
    L += [")", "", "data class Fact(val icon: Icon?, val title: String, val body: String, val extra: String)", "", "/** True statements about the app, shown while a feature is still to come. */", "object Facts {"]
    for k, rows in F.items(): L += [f"    val {k} = listOf("] + [f"        {fact(row, 'kotlin')}," for row in rows] + ["    )"]
    files["Screens.kt"] = "\n".join(L + ["}", ""])
    L = head + [f"data class Palette({', '.join(f'val {k}: Int' for k in tokens['colour']['dark'])})", "", "data class Speck(val fall: Double, val sway: Double, val size: Double, val colour: Double)", "", "/** Colours are 0xRRGGBB. */", "enum class Season(val title: String, val dark: Int, val light: Int, val orb: Int, val orb2: Int, val tileShift: Int, val tileLift: Int, val speck: Speck) {"]
    L += [f"    {s}({q(v['name'])}, 0x{v['dark']}, 0x{v['light']}, 0x{v['orb']}, 0x{v['orb2']}, {v['tile'][0]}, {v['tile'][1]}, Speck({', '.join(num(x) for x in v['speck'].values())}))," for s, v in tokens["season"].items()] + ["}", "", "object Tokens {"]
    for m, c in tokens["colour"].items(): L.append(f"    val {m} = Palette({', '.join(f'0x{v}' for v in c.values())})")
    for group, d in (("Space", tokens["space"]), ("Pixel", tokens["pixel"]), ("TypeSize", tokens["type"]["android"]), ("Layout", tokens["layout"]["android"])):
        L += [f"    object {group} {{"] + [f"        const val {k} = {v}" for k, v in d.items()] + ["    }"]
    m = tokens["motion"]
    L += ["    object Motion {"] + [f"        const val {k} = {m[k]}" for k in ("quick", "normal", "slow", "blockStep")] + [f"        val curve = listOf({', '.join(f'{v}f' for v in m['curve'])})", "    }", f"    val textScales = listOf({', '.join(map(str, tokens['textScales']))})", "}", ""]
    files["Tokens.kt"] = "\n".join(L)
    keys = [k for k in orb["states"]["idle"] if k not in ("label", "meaning", "fps")]
    L = head + [f"data class OrbPose({', '.join(f'val {k}: Double' for k in keys)})", "", "enum class OrbState(val label: String, val meaning: String, val fps: Int, val pose: OrbPose) {"]
    L += [f"    {s}({q(v['label'])}, {q(v['meaning'])}, {v['fps']}, OrbPose({', '.join(num(v[k]) for k in keys)}))," for s, v in orb["states"].items()]
    L += ["    ;", "", "    companion object {", f"        val priority = listOf({', '.join(orb['priority'])})", f"        const val settleSeconds = {orb['settleSeconds']}", "    }", "}", "", "object OrbShader {", '    const val source = """', (HERE / "orb.shader").read_text().rstrip(), '"""', "}", ""]
    files["Orb.kt"] = "\n".join(L)
    md = lambda s: f"MonthDay({int(s[:2])}, {int(s[3:])})"
    files["Seasons.kt"] = "\n".join(head[:-1] + ["", "import com.kiqa.mustard.core.MonthDay", "", "enum class SeasonCalendar(val starts: List<Pair<Season, MonthDay>>) {"] + [f"    {n}(listOf({', '.join(f'Season.{s} to {md(d)}' for s, d in c.items())}))," for n, c in seasons["calendars"].items()]
        + ["    ;", "", "    companion object {", f"        val standard = {seasons['defaultCalendar']}", "    }", "}", "", "object SeasonFacts {", f"    val christmasFrom = {md(seasons['christmas']['from'])}", f"    val christmasTo = {md(seasons['christmas']['to'])}", f"    val southernRegions = setOf({', '.join(q(r) for r in seasons['southernRegions'])})", "}", ""])
    return {KOTLIN / k: v for k, v in files.items()}


def specs():
    """One readable page per screen for the parts that are data. The layout notes live in contracts/design/layouts.md."""
    notes = {}
    if (HERE / "layouts.md").exists():
        for block in re.split(r"^## ", (HERE / "layouts.md").read_text(), flags=re.M)[1:]:
            name, body = block.split("\n", 1); notes[name.strip()] = body.strip()
    out = {}
    order = ["home", "chat", "history", "voice", "memory", "projects", "search", "tools", "activity", "notifications", "models", "settings", "privacy", "transfer", "backup", "welcome", "problems", "goals"]
    assert sorted(order) == sorted(r["id"] for r in R), "specs() must list every route"
    index = [f"# The {len(order)} screens", "", f"*{WARN}*", "", "| # | Screen | In the spec | Works fully in |", "|---|---|---|---|"]
    by = {r["id"]: r for r in R}
    for i, k in enumerate(order, 1):
        r, c = by[k], S[k]; name = f"{i:02d}-{k}.md"
        index.append(f"| {i} | [{r['title']}]({name}) | {r['spec']} | Phase {r['phase']} |")
        rows = [f"# {i}. {r['title']}", "", f"*{WARN}*", "", c["purpose"], "", "## Layout", "", notes.get(k, "Missing layout note."), "", "## States", "", "| State | What it says | Buttons |", "|---|---|---|"]
        for s in ("loading", "empty", "failure"):
            d = c[s]; rows.append(f"| {s.capitalize()} | **{d['title']}**<br>{d['body']}{' (`' + d['code'] + '`)' if d.get('code') else ''} | {' · '.join(x for x in (d.get('action'), d.get('second')) if x) or 'none'} |")
        rows += [f"| Success | {c['success']} | see layout |", "", "## In this version", "", c["later"] or "Works as designed, with real information only.", ""]
        out[SPECS / name] = "\n".join(rows)
    out[SPECS / "README.md"] = "\n".join(index + ["", "The words live in [screens.json](../../contracts/design/screens.json), the layout notes in [layouts.md](../../contracts/design/layouts.md).", ""])
    return out


def errors(lang):
    if lang == "swift":
        L = [f"// {WARN}", "", "public struct ErrorCopy: Sendable {", "  public let code, title, body, fix: String", "  public let to: Route", "}", "", "public let errorCopies: [String: ErrorCopy] = ["]
        L += [f"  {qs(k)}: ErrorCopy(code: {qs(k)}, title: {qs(v['title'])}, body: {qs(v['body'])}, fix: {qs(v['fix'])}, to: .{v['to']})," for k, v in ERRORS.items()]
        return {SWIFT / "Errors.swift": "\n".join(L + ["]", ""])}
    L = [f"// {WARN}", "@file:Suppress(\"MaxLineLength\")", "", "package com.kiqa.mustard.core.generated", "", "data class ErrorCopy(val code: String, val title: String, val body: String, val fix: String, val to: Route)", "", "val errorCopies: Map<String, ErrorCopy> = mapOf("]
    L += [f"    {q(k)} to ErrorCopy({q(k)}, {q(v['title'])}, {q(v['body'])}, {q(v['fix'])}, Route.{v['to']})," for k, v in ERRORS.items()]
    return {KOTLIN / "Errors.kt": "\n".join(L + [")", ""])}


def instructions(lang):
    text = load("instructions.json")["text"]
    if lang == "swift": return {SWIFT / "Instructions.swift": "\n".join([f"// {WARN}", "", "/// Sent with every message, to every model.", f"public let modelInstructions = {qs(text)}", ""])}
    return {KOTLIN / "Instructions.kt": "\n".join([f"// {WARN}", "@file:Suppress(\"MaxLineLength\")", "", "package com.kiqa.mustard.core.generated", "", "/** Sent with every message, to every model. */", f"const val MODEL_INSTRUCTIONS = {q(text)}", ""])}


def services(lang):
    d = load("services.json")
    if lang == "swift":
        L = [f"// {WARN}", "", "/// An AI service that speaks the OpenAI chat format.", "public struct Service: Sendable, Identifiable {", "  public let id, name, url, keyHint, prefer, skip: String", "  public let publicList: Bool", "}", "", f"public let notChatModels = {qs(d['notChat'])}", "", "public let services: [Service] = ["]
        L += [f"  Service(id: {qs(s['id'])}, name: {qs(s['name'])}, url: {qs(s['url'])}, keyHint: {qs(s['key'])}, prefer: {qs(s['prefer'])}, skip: {qs(s['skip'])}, publicList: {str(s['publicList']).lower()})," for s in d["services"]]
        return {SWIFT / "Services.swift": "\n".join(L + ["]", ""])}
    L = [f"// {WARN}", "@file:Suppress(\"MaxLineLength\")", "", "package com.kiqa.mustard.core.generated", "", "/** An AI service that speaks the OpenAI chat format. */", "data class Service(val id: String, val name: String, val url: String, val keyHint: String, val prefer: String, val skip: String, val publicList: Boolean)", "", f"const val NOT_CHAT_MODELS = {q(d['notChat'])}", "", "val services: List<Service> = listOf("]
    L += [f"    Service({q(s['id'])}, {q(s['name'])}, {q(s['url'])}, {q(s['key'])}, {q(s['prefer'])}, {q(s['skip'])}, {str(s['publicList']).lower()})," for s in d["services"]]
    return {KOTLIN / "Services.kt": "\n".join(L + [")", ""])}


def copies():
    out = {}
    for f in sorted(DB.glob("*.sql")):
        out[ROOT / "apple/MustardCore/Sources/MustardData/SQL" / f.name] = out[ROOT / "android/core/src/main/resources/db" / f.name] = f
    for f in sorted((HERE / "scenes").glob("*.png")) + sorted((HERE / "art").glob("*.png")):
        out[SWIFT_RES / "Pictures" / f.name] = out[ANDROID / "main/res/drawable-nodpi" / f.name] = f
    for f in sorted((HERE / "sounds").glob("*.wav")): out[SWIFT_RES / "Sounds" / f.name] = out[ANDROID / "main/res/raw" / f.name] = f
    font = HERE / "fonts/GeistPixel-Square.ttf"
    out[SWIFT_RES / "Fonts" / font.name] = font; out[ANDROID / "main/res/font/geist_pixel_square.ttf"] = font
    out[SWIFT_RES / "Fonts/GeistPixel-OFL.txt"] = HERE / "fonts/OFL.txt"; out[ANDROID / "main/assets/GeistPixel-OFL.txt"] = HERE / "fonts/OFL.txt"
    out[ROOT / "apple/Mustard/Samples/samples.json"] = out[ANDROID / "debug/assets/samples.json"] = HERE / "samples.json"
    return out


if __name__ == "__main__":
    check = "--check" in sys.argv
    check_contrast()
    text, files, stale = {**swift(), **kotlin(), **errors("swift"), **errors("kotlin"), **services("swift"), **services("kotlin"), **instructions("swift"), **instructions("kotlin"), **specs()}, copies(), []
    for path, body in text.items():
        if path.exists() and path.read_text() == body: continue
        stale.append(path)
        if not check: path.parent.mkdir(parents=True, exist_ok=True); path.write_text(body)
    for path, src in files.items():
        if path.exists() and path.read_bytes() == src.read_bytes(): continue
        stale.append(path)
        if not check: path.parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(src, path)
    # Generated folders must not hold leftovers.
    for folder in (SWIFT, KOTLIN, SPECS):
        for f in folder.glob("*") if folder.exists() else []:
            if f not in text: stale.append(f); check or f.unlink()
    if check and stale: sys.exit("Out of date, run contracts/design/generate.py:\n  " + "\n  ".join(str(p.relative_to(ROOT)) for p in stale))
    print("Up to date" if not stale else f"Wrote {len(stale)} files", f"({len(text)} generated, {len(files)} copied)")
