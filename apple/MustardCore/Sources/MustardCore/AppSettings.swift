import Foundation

public enum Theme: String, CaseIterable, Sendable, Codable { case system, light, dark }

/// Choices about how the app looks. Nothing personal, so they are not in the encrypted database.
public struct AppSettings: Sendable, Equatable, Codable {
  public var theme: Theme = .system
  public var textScale: Double = 1.0
  public var season: Season? = nil
  public var hemisphere: Hemisphere = .auto
  public var calendar: SeasonCalendar = .standard
  public var christmas = true
  public var sounds = false
  public var stillness = false
  public var welcomed = false
  public var sidebarCompact = false

  public init() {}

  enum Key: String, CodingKey { case theme, textScale, season, hemisphere, calendar, christmas, sounds, stillness, welcomed, sidebarCompact }

  /// A missing or unknown value falls back to the default instead of losing every setting.
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: Key.self)
    func read<T: Decodable>(_ k: Key, _ fallback: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? fallback }
    theme = read(.theme, theme); textScale = Self.nearestScale(read(.textScale, textScale)); season = read(.season, season)
    hemisphere = read(.hemisphere, hemisphere); calendar = read(.calendar, calendar); christmas = read(.christmas, christmas)
    sounds = read(.sounds, sounds); stillness = read(.stillness, stillness); welcomed = read(.welcomed, welcomed); sidebarCompact = read(.sidebarCompact, sidebarCompact)
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: Key.self)
    try c.encode(theme, forKey: .theme); try c.encode(textScale, forKey: .textScale); try c.encodeIfPresent(season, forKey: .season)
    try c.encode(hemisphere, forKey: .hemisphere); try c.encode(calendar, forKey: .calendar); try c.encode(christmas, forKey: .christmas)
    try c.encode(sounds, forKey: .sounds); try c.encode(stillness, forKey: .stillness); try c.encode(welcomed, forKey: .welcomed); try c.encode(sidebarCompact, forKey: .sidebarCompact)
  }

  public static func read(_ data: Data?) -> AppSettings { data.flatMap { try? JSONDecoder().decode(AppSettings.self, from: $0) } ?? AppSettings() }
  public var data: Data { (try? JSONEncoder().encode(self)) ?? Data() }

  public var engine: SeasonEngine { SeasonEngine(calendar: calendar, hemisphere: hemisphere, christmas: christmas, choice: season) }

  static func nearestScale(_ v: Double) -> Double { Tokens.textScales.min { abs($0 - v) < abs($1 - v) } ?? 1 }

  /// One step larger or smaller, stopping at the ends.
  public mutating func changeText(by steps: Int) {
    let all = Tokens.textScales, now = all.firstIndex(of: Self.nearestScale(textScale)) ?? 1
    textScale = all[min(max(now + steps, 0), all.count - 1)]
  }
}
