/// Where the user is and how they got there. The same rules run on Android.
public struct Navigator: Sendable, Equatable {
  public private(set) var stack: [Route]
  public init(start: Route = .home) { stack = [start] }

  public var current: Route { stack.last ?? .home }
  public var canGoBack: Bool { stack.count > 1 }

  /// The tab that should look selected: the nearest one below the current screen.
  public var tab: Route? { stack.last { Route.tabs.contains($0) } }

  public mutating func open(_ route: Route) {
    if route == current { return }
    if Route.tabs.contains(route) {
      stack = route == .home ? [.home] : [.home, route]
    } else if let seen = stack.firstIndex(of: route) {
      stack.removeSubrange((seen + 1)...)
    } else {
      stack.append(route)
    }
  }

  /// Returns true when there is nowhere left to go and the app may close.
  @discardableResult public mutating func back() -> Bool {
    guard canGoBack else { return true }
    stack.removeLast()
    return false
  }
}
