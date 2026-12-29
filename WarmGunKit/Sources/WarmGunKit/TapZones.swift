import Foundation

public enum TapAction: Equatable, Sendable, CaseIterable {
    case previous, next, trash, lock, center
}

public struct TapZones: Sendable {
    private static let trashWidth = 90.0
    private static let trashReachBelowTheSafeTop = 73.0

    private let screen: ScreenSize
    private let trash: ScreenArea

    public init(screen: ScreenSize, safeTop: Double) {
        self.screen = screen
        trash = ScreenArea(x: (screen.width - Self.trashWidth) / 2, y: 0,
                           width: Self.trashWidth, height: safeTop + Self.trashReachBelowTheSafeTop)
    }

    public func action(at spot: ScreenPoint) -> TapAction? {
        guard screen.width > 0, screen.height > 0 else { return .center }
        if spot.x < screen.width / 3 { return .previous }
        if spot.x >= screen.width * 2 / 3 { return .next }
        if spot.y >= screen.height * 2 / 3 { return .lock }
        if trash.contains(spot) { return .trash }
        return spot.y < trash.height ? nil : .center
    }
}
