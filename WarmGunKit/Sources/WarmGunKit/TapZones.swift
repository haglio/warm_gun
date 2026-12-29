import Foundation

public enum TapAction: Equatable, Sendable, CaseIterable {
    case previous, next, trash, lock, center
}

public struct TapZones: Sendable {
    private let screen: ScreenSize

    public init(screen: ScreenSize) {
        self.screen = screen
    }

    public func action(at spot: ScreenPoint) -> TapAction {
        guard screen.width > 0, screen.height > 0 else { return .center }
        if spot.x < screen.width / 3 { return .previous }
        if spot.x >= screen.width * 2 / 3 { return .next }
        if spot.y < screen.height / 3 { return .trash }
        if spot.y >= screen.height * 2 / 3 { return .lock }
        return .center
    }
}
