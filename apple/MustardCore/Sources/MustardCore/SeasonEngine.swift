import Foundation

public struct MonthDay: Sendable, Comparable, Hashable {
  public let month, day: Int
  public init(_ month: Int, _ day: Int) { self.month = month; self.day = day }
  public static func < (a: MonthDay, b: MonthDay) -> Bool { (a.month, a.day) < (b.month, b.day) }
}

public enum Hemisphere: String, CaseIterable, Sendable, Codable { case auto, north, south }

/// Works out which season to show. Order: picked by hand, then Christmas, then the calendar.
public struct SeasonEngine: Sendable {
  public var calendar: SeasonCalendar
  public var hemisphere: Hemisphere
  public var christmas: Bool
  public var choice: Season?

  public init(calendar: SeasonCalendar = .standard, hemisphere: Hemisphere = .auto, christmas: Bool = true, choice: Season? = nil) {
    self.calendar = calendar; self.hemisphere = hemisphere; self.christmas = christmas; self.choice = choice
  }

  public func isSouthern(region: String) -> Bool {
    switch hemisphere {
    case .north: false
    case .south: true
    case .auto: SeasonFacts.southernRegions.contains(region.uppercased())
    }
  }

  public func season(on day: MonthDay, region: String) -> Season {
    if let choice { return choice }
    if christmas, Self.contains(day, from: SeasonFacts.christmasFrom, to: SeasonFacts.christmasTo) { return .christmas }
    // The season that started last. Before the first start of the year it is still the one from last year.
    let starts = calendar.starts.sorted { $0.1 < $1.1 }
    let north = (starts.last { $0.1 <= day } ?? starts.last)?.0 ?? .winter
    return isSouthern(region: region) ? Self.opposite(north) : north
  }

  public func season(on date: Date, region: String, in calendar: Calendar = .current) -> Season {
    let c = calendar.dateComponents([.month, .day], from: date)
    return season(on: MonthDay(c.month ?? 1, c.day ?? 1), region: region)
  }

  /// Also right for ranges that cross New Year.
  static func contains(_ day: MonthDay, from: MonthDay, to: MonthDay) -> Bool {
    from <= to ? (from <= day && day <= to) : (day >= from || day <= to)
  }

  static func opposite(_ s: Season) -> Season {
    switch s {
    case .winter: .summer
    case .summer: .winter
    case .spring: .autumn
    case .autumn: .spring
    case .christmas: .christmas
    }
  }
}
