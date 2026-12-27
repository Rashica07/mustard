// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.

public enum SeasonCalendar: String, CaseIterable, Sendable, Codable {
  case meteorological, astronomical
  public static let standard: SeasonCalendar = .meteorological
  public var starts: [(Season, MonthDay)] {
    switch self {
    case .meteorological: [(.spring, MonthDay(3, 1)), (.summer, MonthDay(6, 1)), (.autumn, MonthDay(9, 1)), (.winter, MonthDay(12, 1))]
    case .astronomical: [(.spring, MonthDay(3, 20)), (.summer, MonthDay(6, 21)), (.autumn, MonthDay(9, 22)), (.winter, MonthDay(12, 21))]
    }
  }
}

public enum SeasonFacts {
  public static let christmasFrom = MonthDay(12, 8)
  public static let christmasTo = MonthDay(1, 6)
  public static let southernRegions: Set<String> = ["AR", "AU", "BO", "BR", "BW", "CL", "FJ", "LS", "MG", "MU", "MZ", "NA", "NC", "NZ", "PE", "PF", "PG", "PY", "RE", "SZ", "UY", "WS", "ZA", "ZM", "ZW"]
}
