import Foundation

/// What is true right now. The orb is never told what to show, only what is happening.
public struct OrbSignals: Sendable, Equatable {
  public var listening = false, error = false, interrupted = false, speaking = false, working = false, thinking = false, offline = false
  public init() {}

  public init(on names: [String]) {
    let s = Set(names)
    listening = s.contains("listening"); error = s.contains("error"); interrupted = s.contains("interrupted"); speaking = s.contains("speaking")
    working = s.contains("working"); thinking = s.contains("thinking"); offline = s.contains("offline")
  }

  func has(_ state: OrbState) -> Bool {
    switch state {
    case .listening: listening
    case .error: error
    case .interrupted: interrupted
    case .speaking: speaking
    case .working: working
    case .thinking: thinking
    case .offline: offline
    case .idle: true
    }
  }

  public var state: OrbState { OrbState.priority.first(where: has) ?? .idle }
}

public enum OrbQuality {
  /// Frames per second. 0 means: draw once and hold.
  public static func fps(_ state: OrbState, visible: Bool, still: Bool, saver: Bool) -> Int {
    guard visible, !still, state.fps > 0 else { return 0 }
    return saver ? state.fps / 2 : state.fps
  }

  /// Size of one orb pixel in points: chunky when large, fine when small.
  public static func cell(diameter: Double) -> Double { diameter >= 120 ? 2 : 1 }
}

/// The numbers the shader needs for one frame, in the order orb.shader documents.
public struct OrbUniforms: Sendable, Equatable {
  public var a, b, c, d, e: SIMD4<Float>
  public var hue, hue2: UInt32
}

/// Moves the orb from one pose to the next. No drawing in here, so it can be tested.
public struct OrbMotion: Sendable {
  /// The moment shown when nothing may move, chosen because the crystal reads well.
  public static let restingTime = 4.2, restingTurn = 0.5, restingFall = 1.05

  public private(set) var time = restingTime
  public private(set) var turn = restingTurn
  public private(set) var fallen = restingFall
  public private(set) var level = 0.0
  public private(set) var pose: OrbPose
  public private(set) var state: OrbState

  public init(_ state: OrbState = .idle) { self.state = state; pose = state.pose }

  public mutating func step(_ dt: Double, state: OrbState, level target: Double = 0, fall: Double, still: Bool) {
    self.state = state
    let goal = state.pose
    if still { pose = goal; level = 0; return }
    let dt = min(max(dt, 0), 0.25)
    let k = 1 - exp(-dt / OrbState.settleSeconds)
    pose.spin += (goal.spin - pose.spin) * k; pose.ripple += (goal.ripple - pose.ripple) * k; pose.core += (goal.core - pose.core) * k
    pose.crack += (goal.crack - pose.crack) * k; pose.flow += (goal.flow - pose.flow) * k; pose.ring += (goal.ring - pose.ring) * k
    pose.light += (goal.light - pose.light) * k; pose.colour += (goal.colour - pose.colour) * k; pose.slip += (goal.slip - pose.slip) * k
    pose.fall += (goal.fall - pose.fall) * k; pose.settled += (goal.settled - pose.settled) * k
    level += (min(max(target, 0), 1) - level) * (1 - exp(-dt / 0.08))
    time += dt; turn += pose.spin * dt; fallen += pose.fall * fall * dt
  }

  public func uniforms(cell: Double, steps: Double = 4, light: Bool, look: SeasonLook, danger: UInt32) -> OrbUniforms {
    let f = { (v: Double) in Float(v) }
    let broken = state == .error
    return OrbUniforms(
      a: [f(time), f(cell), f(steps), light ? 1 : 0], b: [f(turn), f(pose.ripple), f(pose.core), f(pose.crack)],
      c: [f(pose.flow), f(pose.ring), f(pose.light), f(pose.colour)], d: [f(level), f(pose.slip), f(fallen), f(pose.settled)],
      e: [f(look.speck.sway), f(look.speck.size), f(look.speck.colour), 0], hue: broken ? danger : look.orb, hue2: broken ? danger : look.orb2)
  }
}
