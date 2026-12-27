// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.

public enum Icon: String, CaseIterable, Sendable, Codable {
  case home
  case chat
  case history
  case voice
  case voiceOff
  case search
  case projects
  case memory
  case tools
  case activity
  case bell
  case models
  case settings
  case privacy
  case transfer
  case backup
  case welcome
  case problems
  case plus
  case send
  case stop
  case retry
  case attach
  case image
  case document
  case context
  case close
  case check
  case next
  case down
  case back
  case more
  case edit
  case trash
  case lock
  case device
  case computer
  case globe
  case sound
  case sidebar
  case branch
  case copy
  case folder
  case keyboard
  case goals
  case heart
  case learn
  case money
  case people

  /// 12 rows of 12 bits, leftmost pixel is the highest bit.
  public var rows: [UInt16] {
    switch self {
    case .home: [96, 240, 408, 780, 1542, 3075, 1026, 1122, 1266, 1170, 1170, 1950]
    case .chat: [2046, 2049, 2049, 2481, 2049, 2553, 2049, 2049, 1918, 320, 384, 256]
    case .history: [504, 516, 1090, 2113, 2113, 2113, 2169, 2049, 2049, 1026, 516, 504]
    case .voice: [240, 144, 144, 144, 1170, 1170, 1266, 1026, 780, 240, 96, 504]
    case .voiceOff: [2288, 1168, 656, 400, 1170, 1234, 1266, 1042, 776, 244, 98, 505]
    case .search: [480, 528, 1032, 2052, 2052, 2052, 2052, 1032, 536, 492, 6, 3]
    case .projects: [0, 1920, 2112, 2110, 2049, 2049, 3069, 2049, 2049, 2049, 2049, 2046]
    case .memory: [1020, 1170, 2193, 4095, 2193, 1170, 1122, 612, 360, 240, 96, 0]
    case .tools: [264, 264, 264, 2046, 1026, 1026, 1026, 516, 504, 96, 96, 96]
    case .activity: [0, 1663, 1536, 0, 1660, 1536, 0, 1663, 1536, 0, 1648, 1536]
    case .bell: [96, 504, 516, 516, 516, 516, 516, 1026, 2049, 4095, 0, 240]
    case .models: [612, 2046, 3075, 1266, 1170, 3219, 3219, 1170, 1266, 3075, 2046, 612]
    case .settings: [0, 120, 4047, 120, 0, 960, 3711, 960, 0, 60, 4071, 60]
    case .privacy: [96, 408, 1542, 1026, 1026, 1122, 1122, 1122, 516, 264, 144, 96]
    case .transfer: [256, 768, 2047, 768, 256, 0, 0, 8, 12, 4094, 12, 8]
    case .backup: [4092, 2582, 2579, 2577, 3057, 2049, 2049, 3069, 2565, 2565, 2565, 4095]
    case .welcome: [96, 96, 240, 504, 3999, 1806, 780, 876, 1782, 1950, 1542, 0]
    case .problems: [96, 96, 144, 144, 360, 360, 612, 612, 1026, 1122, 2145, 4095]
    case .plus: [0, 96, 96, 96, 96, 2046, 2046, 96, 96, 96, 96, 0]
    case .send: [96, 240, 504, 876, 1638, 96, 96, 96, 96, 96, 96, 0]
    case .stop: [0, 0, 1020, 1020, 1020, 1020, 1020, 1020, 1020, 1020, 0, 0]
    case .retry: [505, 517, 1027, 2063, 2048, 0, 0, 2049, 3841, 3074, 2564, 2552]
    case .attach: [60, 66, 154, 298, 586, 1170, 1316, 1352, 1232, 1056, 960, 0]
    case .image: [4095, 2049, 2433, 2433, 2057, 2077, 2366, 3006, 4095, 4095, 4095, 0]
    case .document: [2032, 1048, 1044, 1054, 1026, 1266, 1026, 1266, 1026, 1250, 1026, 2046]
    case .context: [96, 408, 1542, 408, 1122, 1542, 408, 1122, 1542, 408, 96, 0]
    case .close: [0, 1542, 1806, 924, 504, 240, 240, 504, 924, 1806, 1542, 0]
    case .check: [0, 2, 6, 12, 24, 1072, 1632, 960, 384, 0, 0, 0]
    case .next: [0, 128, 192, 96, 48, 24, 24, 48, 96, 192, 128, 0]
    case .down: [0, 0, 0, 1026, 1542, 780, 408, 240, 96, 0, 0, 0]
    case .back: [0, 64, 192, 384, 768, 2046, 2046, 768, 384, 192, 64, 0]
    case .more: [0, 0, 0, 0, 0, 3171, 3171, 0, 0, 0, 0, 0]
    case .edit: [12, 18, 34, 68, 136, 272, 544, 1088, 1152, 1792, 0, 4095]
    case .trash: [240, 144, 4095, 1026, 1386, 1386, 1386, 1386, 1386, 1026, 2046, 0]
    case .lock: [240, 264, 516, 516, 4095, 2049, 2145, 2145, 2145, 2049, 4095, 0]
    case .device: [1020, 516, 516, 516, 516, 516, 516, 516, 516, 612, 1020, 0]
    case .computer: [4095, 2049, 2049, 2049, 2049, 2049, 4095, 96, 96, 504, 0, 0]
    case .globe: [504, 612, 1170, 2193, 4095, 2193, 2193, 4095, 2193, 1170, 612, 504]
    case .sound: [64, 194, 465, 3913, 2121, 2121, 2121, 2121, 3913, 465, 194, 64]
    case .sidebar: [4095, 2177, 2177, 2689, 2177, 2689, 2177, 2689, 2177, 2177, 4095, 0]
    case .branch: [1536, 2304, 2304, 1548, 1042, 1042, 1036, 1040, 2016, 1024, 2560, 3584]
    case .copy: [511, 257, 257, 4081, 2065, 2065, 2065, 2065, 2079, 2064, 2064, 4080]
    case .folder: [0, 1920, 2174, 2049, 4095, 2049, 2049, 2049, 2049, 2049, 4095, 0]
    case .keyboard: [0, 0, 4095, 2049, 2733, 2049, 2733, 2049, 2553, 2049, 4095, 0]
    case .goals: [0, 1536, 2046, 2046, 2040, 2040, 2046, 2046, 1536, 1536, 1536, 3840]
    case .heart: [0, 780, 1950, 4095, 4095, 4095, 2046, 1020, 504, 240, 96, 0]
    case .learn: [0, 96, 504, 2046, 4095, 2046, 612, 780, 1020, 241, 1, 1]
    case .money: [240, 1020, 1902, 1788, 3708, 3870, 1998, 2030, 1902, 1020, 240, 0]
    case .people: [0, 896, 1996, 2014, 926, 12, 1984, 4078, 4079, 4079, 0, 0]
    }
  }
}
