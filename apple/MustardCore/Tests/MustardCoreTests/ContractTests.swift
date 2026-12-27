import Foundation
import Testing
@testable import MustardCore

/// The same files the Android tests read.
let contracts = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../contracts").standardizedFileURL
func fixture<T: Decodable>(_ name: String, as type: T.Type) throws -> T { try JSONDecoder().decode(T.self, from: Data(contentsOf: contracts.appending(path: name))) }

struct SeasonCase: Decodable { let name, date, region, expect: String; let hemisphere, calendar, choice: String?; let christmas: Bool? }
struct SeasonFile: Decodable { let cases: [SeasonCase] }
struct OrbCase: Decodable { let on: [String]; let expect: String }
struct FpsCase: Decodable { let state: String; let visible, still, saver: Bool; let expect: Int }
struct OrbFile: Decodable { let cases: [OrbCase]; let fps: [FpsCase] }
struct NavCase: Decodable { let name, start: String; let steps, stack: [String]; let exit: Bool }
struct NavFile: Decodable { let cases: [NavCase] }
struct CornerCase: Decodable { let radius: Int; let insets: [Int] }
struct CornerFile: Decodable { let cases: [CornerCase] }

@Suite struct ContractTests {
  @Test func seasons() throws {
    let cases = try fixture("fixtures/seasons.json", as: SeasonFile.self).cases
    #expect(cases.count >= 25)
    for c in cases {
      let p = c.date.split(separator: "-").compactMap { Int($0) }
      let e = SeasonEngine(calendar: c.calendar.flatMap(SeasonCalendar.init) ?? .standard, hemisphere: c.hemisphere.flatMap(Hemisphere.init) ?? .auto,
        christmas: c.christmas ?? true, choice: c.choice.flatMap(Season.init))
      #expect(e.season(on: MonthDay(p[1], p[2]), region: c.region).rawValue == c.expect, "\(c.name)")
      var cal = Calendar(identifier: .gregorian); cal.timeZone = try #require(TimeZone(identifier: "Europe/Rome"))
      let date = try #require(cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 23, minute: 59)))
      #expect(e.season(on: date, region: c.region, in: cal).rawValue == c.expect, "\(c.name), late in the evening")
    }
  }

  @Test func orbStates() throws {
    let f = try fixture("fixtures/orb-states.json", as: OrbFile.self)
    for c in f.cases { #expect(OrbSignals(on: c.on).state.rawValue == c.expect, "\(c.on)") }
    for c in f.fps { #expect(OrbQuality.fps(try #require(OrbState(rawValue: c.state)), visible: c.visible, still: c.still, saver: c.saver) == c.expect, "\(c)") }
    #expect(Set(OrbState.priority) == Set(OrbState.allCases))
  }

  @Test func navigation() throws {
    for c in try fixture("fixtures/navigation.json", as: NavFile.self).cases {
      var nav = Navigator(start: try #require(Route(rawValue: c.start))), exit = false
      for s in c.steps { if s == "back" { exit = nav.back() } else { exit = false; nav.open(try #require(Route(rawValue: String(s.dropFirst(5))))) } }
      #expect(nav.stack.map(\.rawValue) == c.stack, "\(c.name)")
      #expect(exit == c.exit, "\(c.name)")
    }
  }

  @Test func corners() throws {
    for c in try fixture("fixtures/pixel-corners.json", as: CornerFile.self).cases { #expect(Pixels.insets(radius: c.radius) == c.insets) }
  }

  @Test func samplesDecode() throws {
    let s = try fixture("design/samples.json", as: Samples.self)
    #expect(s.marker == "MUSTARD-SAMPLE-CONTENT")
    #expect(!s.messages.isEmpty && !s.hits.isEmpty && s.models.filter(\.chosen).count == 1)
    #expect(!s.goals.isEmpty && s.goals.allSatisfy { ["watching", "needs", "done"].contains($0.state) })
    #expect(s.goals.contains { $0.state == "done" } && s.goals.contains { $0.state != "done" })
    for p in s.problems where !p.to.isEmpty { #expect(Route(rawValue: p.to) != nil) }
    for h in s.hits { #expect(InlineText.mark(h.text, s.query).contains { $0.bold }, "\(h.text)") }
  }
}

@Suite struct ScreenTests {
  @Test func everyScreenHasEveryState() {
    #expect(Route.allCases.count == 18)
    for r in Route.allCases {
      let c = r.copy
      for s in [c.loading, c.empty, c.failure] { #expect(!s.title.isEmpty && !s.body.isEmpty, "\(r)"); #expect(!s.title.hasSuffix(".") && !(s.title + s.body).contains("!"), "\(r)") }
      #expect(!c.success.isEmpty && !c.purpose.isEmpty)
      #expect(!c.failure.action.isEmpty && !c.failure.code.isEmpty, "\(r) must offer a way out")
      if !c.failure.second.isEmpty { #expect(c.failure.to != nil && c.failure.to != r, "\(r)") }
      if r.info.phase > 2 { #expect(!c.later.isEmpty || r == .privacy || r == .problems, "\(r) must say it is not built") }
    }
  }

  @Test func everyScreenCanBeReached() {
    for r in Route.allCases where r != .home { var n = Navigator(); n.open(r); #expect(n.current == r); let left = n.back(); #expect(!left && n.current == .home) }
  }

  @Test func quickBarOpensGrowsAndCloses() {
    var q = QuickBar(); #expect(q.size == .hidden)
    q.send("hello"); #expect(q.size == .hidden, "nothing is sent while closed")
    q.toggle(); #expect(q.size == .bar)
    q.send("  \n "); #expect(q.size == .bar, "an empty box stays small")
    q.send("Water the tomatoes"); #expect(q.size == .chat)
    q.toggle(); #expect(q.size == .hidden, "the shortcut also closes the chat")
    q.toggle(); #expect(q.size == .bar, "it opens small again")
    q.grow(); #expect(q.size == .chat)
    q.close(); #expect(q.size == .hidden)
  }

  @Test func shortcutsAreUnique() { let k = Route.allCases.map(\.info.key).filter { !$0.isEmpty }; #expect(Set(k).count == k.count) }

  @Test func iconsAreTwelveByTwelve() { for i in Icon.allCases { #expect(i.rows.count == 12 && i.rows.allSatisfy { $0 < 4096 } && i.rows.contains { $0 > 0 }, "\(i)") } }
}

@Suite struct OrbMotionTests {
  let look = Tokens.look(.winter)

  @Test func settlesOnThePoseOfTheState() {
    for s in OrbState.allCases {
      var m = OrbMotion(.idle)
      for _ in 0..<300 { m.step(1.0 / 60, state: s, level: 0.5, fall: 0.1, still: false) }
      #expect(abs(m.pose.light - s.pose.light) < 0.001 && abs(m.pose.crack - s.pose.crack) < 0.001 && abs(m.pose.flow - s.pose.flow) < 0.001, "\(s)")
    }
  }

  @Test func doesNotJump() {
    var m = OrbMotion(.idle)
    m.step(1.0 / 60, state: .error, fall: 0.1, still: false)
    #expect(m.pose.crack > 0 && m.pose.crack < 0.1)
  }

  @Test func holdsStillWhenAsked() {
    var m = OrbMotion(.idle); let t = m.time, r = m.turn
    for _ in 0..<60 { m.step(1.0 / 60, state: .thinking, level: 1, fall: 0.1, still: true) }
    #expect(m.time == t && m.turn == r && m.level == 0)
    #expect(m.pose == OrbState.thinking.pose, "the state must still be visible without motion")
  }

  @Test func survivesALongPause() { var m = OrbMotion(.idle); m.step(3600, state: .idle, fall: 0.1, still: false); #expect(m.time < OrbMotion.restingTime + 0.3) }

  @Test func problemsAreNotSeasonal() {
    let ok = OrbMotion(.idle).uniforms(cell: 4, light: false, look: look, danger: 0xFF0000), bad = OrbMotion(.error).uniforms(cell: 4, light: false, look: look, danger: 0xFF0000)
    #expect(ok.hue == look.orb && bad.hue == 0xFF0000)
  }

  @Test func offlineLooksOff() { #expect(OrbState.offline.pose.colour == 0 && OrbState.offline.pose.light < 0.2 && OrbState.offline.fps == 0) }
}

@Suite struct SettingsTests {
  @Test func roundTrip() {
    var s = AppSettings(); s.theme = .dark; s.season = .spring; s.textScale = 1.5; s.christmas = false; s.welcomed = true
    #expect(AppSettings.read(s.data) == s)
  }
  @Test func damagedDataGivesDefaults() { #expect(AppSettings.read(Data("not json".utf8)) == AppSettings()); #expect(AppSettings.read(nil) == AppSettings()) }
  @Test func oneBadValueKeepsTheRest() {
    let s = AppSettings.read(Data(#"{"theme":"purple","textScale":1.31,"season":"monsoon","welcomed":true}"#.utf8))
    #expect(s.theme == .system && s.season == nil && s.welcomed && s.textScale == 1.3)
  }
  @Test func soundsAreOffUntilAsked() { #expect(!AppSettings().sounds) }
  @Test func textSizeStopsAtTheEnds() {
    var s = AppSettings(); for _ in 0..<20 { s.changeText(by: 1) }; #expect(s.textScale == 2)
    for _ in 0..<20 { s.changeText(by: -1) }; #expect(s.textScale == 0.9)
  }
}

@Suite struct TextTests {
  @Test func inline() {
    #expect(InlineText.parse("a **b** `c`") == [InlineRun("a "), InlineRun("b", bold: true), InlineRun(" "), InlineRun("c", code: true)])
    #expect(InlineText.parse("2 ** 3") == [InlineRun("2 ** 3")])
    #expect(InlineText.parse("") == [])
  }
  @Test func marksMatchesIgnoringAccents() { #expect(InlineText.mark("Perché no", "PERCHE").first == InlineRun("Perché", bold: true)) }
  @Test func pixelFontLandsOnTheGrid() {
    for scale in [1.0, 2, 2.625, 3] { for wanted in stride(from: 12.0, to: 80, by: 3) { let k = Pixels.fontSize(wanted, scale: scale) * scale * 0.038; #expect(abs(k - k.rounded()) < 1e-9 && k >= 1) } }
  }
  @Test func snapsToWholePixels() { #expect(Pixels.snap(1.5, scale: 2) == 1.5); #expect(Pixels.snap(2, scale: 2.625) * 2.625 == 5) }
}
