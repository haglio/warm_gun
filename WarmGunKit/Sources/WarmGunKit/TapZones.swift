import Foundation

public enum TapAction: Equatable, Sendable, CaseIterable {
    case previous, next, trash, lock, center
}

public struct SafeEdges: Equatable, Sendable {
    public static let none = SafeEdges(top: 0, left: 0, right: 0)

    public let top: Double
    public let left: Double
    public let right: Double

    public init(top: Double, left: Double, right: Double) {
        self.top = top
        self.left = left
        self.right = right
    }
}

public struct TapZones: Sendable {
    private static let trashWidth = 90.0
    private static let trashReachBelowTheSafeTop = 73.0
    private static let sideReachPastTheSafeEdge = 91.0
    private static let sideHeight = 96.0

    private let screen: ScreenSize
    private let trash: ScreenArea
    private let previous: ScreenArea
    private let next: ScreenArea
    private let sidesAreNarrow: Bool

    public init(screen: ScreenSize, safe: SafeEdges, controlsShown: Bool, pointerShowsControls: Bool) {
        self.screen = screen
        sidesAreNarrow = controlsShown && !pointerShowsControls
        trash = ScreenArea(x: (screen.width - Self.trashWidth) / 2, y: 0,
                           width: Self.trashWidth, height: safe.top + Self.trashReachBelowTheSafeTop)
        let sideY = (screen.height - Self.sideHeight) / 2
        let previousWidth = safe.left + Self.sideReachPastTheSafeEdge
        let nextWidth = safe.right + Self.sideReachPastTheSafeEdge
        previous = ScreenArea(x: 0, y: sideY, width: previousWidth, height: Self.sideHeight)
        next = ScreenArea(x: screen.width - nextWidth, y: sideY, width: nextWidth, height: Self.sideHeight)
    }

    public func action(at spot: ScreenPoint) -> TapAction? {
        guard screen.width > 0, screen.height > 0 else { return .center }
        let inTheMiddle = spot.x >= screen.width / 3 && spot.x < screen.width * 2 / 3
        if inTheMiddle, spot.y >= screen.height * 2 / 3 { return .lock }
        if trash.contains(spot) { return .trash }
        return sidesAreNarrow ? besideTheControls(spot) : overTheVideo(spot, inTheMiddle: inTheMiddle)
    }

    private func besideTheControls(_ spot: ScreenPoint) -> TapAction {
        if previous.contains(spot) { return .previous }
        if next.contains(spot) { return .next }
        return .center
    }

    private func overTheVideo(_ spot: ScreenPoint, inTheMiddle: Bool) -> TapAction? {
        guard inTheMiddle else { return spot.x < screen.width / 2 ? .previous : .next }
        return spot.y < trash.height ? nil : .center
    }
}
