// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.

public struct Palette: Sendable, Equatable {
  public let canvas, surface, raised, line, edge, text, soft, faint, fill, onFill, danger, good, scrim: UInt32
}

public struct Speck: Sendable, Equatable {
  public let fall, sway, size, colour: Double
}

public struct SeasonLook: Sendable {
  public let name: String
  public let dark, light, orb, orb2: UInt32
  /// Which part of the landscape the small picture shows: art pixels right of the middle, and up from the ground.
  public let tileShift, tileLift: Double
  public let speck: Speck
}

public enum Season: String, CaseIterable, Sendable, Codable { case winter, spring, summer, autumn, christmas }

public enum Tokens {
  public static let dark = Palette(canvas: 0x0E0E0E, surface: 0x171717, raised: 0x232323, line: 0x2E2E2E, edge: 0x707070, text: 0xF2F2F2, soft: 0xB4B4B4, faint: 0x949494, fill: 0xF2F2F2, onFill: 0x0E0E0E, danger: 0xFF8A80, good: 0x7FC79A, scrim: 0x000000)
  public static let light = Palette(canvas: 0xF4F4F4, surface: 0xFFFFFF, raised: 0xE9E9E9, line: 0xD8D8D8, edge: 0x7E7E7E, text: 0x111111, soft: 0x474747, faint: 0x5F5F5F, fill: 0x111111, onFill: 0xFFFFFF, danger: 0xA8231A, good: 0x1F6B3B, scrim: 0x000000)
  public static func look(_ season: Season) -> SeasonLook {
    switch season {
    case .winter: SeasonLook(name: "Winter", dark: 0x8FC7E8, light: 0x1C5F85, orb: 0x8FC7E8, orb2: 0xFFFFFF, tileShift: 120, tileLift: 0, speck: Speck(fall: 0.1, sway: 0.05, size: 0.03, colour: 0.25))
    case .spring: SeasonLook(name: "Spring", dark: 0xF2A7C0, light: 0x9A2F57, orb: 0xF2A7C0, orb2: 0xCFE8B9, tileShift: 120, tileLift: 0, speck: Speck(fall: 0.06, sway: 0.11, size: 0.034, colour: 1.0))
    case .summer: SeasonLook(name: "Summer", dark: 0xF2C230, light: 0x755600, orb: 0xF2C230, orb2: 0xFFF0B8, tileShift: 78, tileLift: 26, speck: Speck(fall: -0.07, sway: 0.06, size: 0.024, colour: 0.8))
    case .autumn: SeasonLook(name: "Autumn", dark: 0xF0955A, light: 0x8F3F10, orb: 0xEE8A48, orb2: 0xE9C46A, tileShift: 120, tileLift: 0, speck: Speck(fall: 0.13, sway: 0.14, size: 0.038, colour: 1.0))
    case .christmas: SeasonLook(name: "Christmas", dark: 0xFF8078, light: 0xA61E2A, orb: 0xE5484D, orb2: 0x4FA36C, tileShift: 120, tileLift: 0, speck: Speck(fall: 0.1, sway: 0.05, size: 0.032, colour: 0.55))
    }
  }
  public enum Space {
    public static let xxs: Double = 2
    public static let xs: Double = 4
    public static let s: Double = 8
    public static let m: Double = 12
    public static let l: Double = 16
    public static let xl: Double = 24
    public static let xxl: Double = 32
    public static let huge: Double = 48
  }
  public enum Pixel {
    public static let cell: Double = 2
    public static let small: Double = 3
    public static let medium: Double = 4
    public static let large: Double = 6
  }
  public enum TypeSize {
    public static let caption: Double = 12
    public static let small: Double = 13
    public static let body: Double = 14
    public static let title: Double = 16
    public static let head: Double = 26
    public static let display: Double = 39
  }
  public enum Layout {
    public static let sidebar: Double = 248
    public static let sidebarCompact: Double = 64
    public static let panel: Double = 280
    public static let reading: Double = 720
    public static let page: Double = 880
    public static let minWidth: Double = 720
    public static let minHeight: Double = 520
    public static let row: Double = 36
    public static let control: Double = 36
    public static let compactBelow: Double = 900
    public static let panelAbove: Double = 1180
    public static let tallChatAbove: Double = 600
  }
  public enum Motion {
    public static let quick: Double = 0.14
    public static let normal: Double = 0.22
    public static let slow: Double = 0.42
    public static let blockStep: Double = 0.12
    public static let curve: [Double] = [0.22, 1.0, 0.36, 1.0]
  }
  public static let textScales: [Double] = [0.9, 1.0, 1.15, 1.3, 1.5, 1.75, 2.0]
}
