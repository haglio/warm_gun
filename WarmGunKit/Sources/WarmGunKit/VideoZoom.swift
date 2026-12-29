import Foundation

public struct VideoFit: Equatable, Sendable {
    public let screen: ScreenSize
    public let video: ScreenSize

    public init(screen: ScreenSize, video: ScreenSize) {
        self.screen = screen
        self.video = video
    }

    public var fitted: ScreenSize {
        guard video.width > 0, video.height > 0 else { return screen }
        let scale = min(screen.width / video.width, screen.height / video.height)
        return ScreenSize(width: video.width * scale, height: video.height * scale)
    }
}

public struct VideoZoom: Equatable, Sendable {
    public static let closest = 8.0

    public let factor: Double
    private let shift: ScreenPoint

    public init() {
        self.init(factor: 1, shift: .zero)
    }

    private init(factor: Double, shift: ScreenPoint) {
        self.factor = factor
        self.shift = shift
    }

    public var isIn: Bool { factor > 1 }

    public func pinched(by scale: Double, at spot: ScreenPoint, over fit: VideoFit) -> VideoZoom {
        let factor = max(1, min(self.factor * scale, Self.closest))
        guard factor > 1 else { return VideoZoom() }
        let grown = factor / self.factor
        return VideoZoom(factor: factor, shift: ScreenPoint(x: spot.x - (spot.x - shift.x) * grown,
                                                        y: spot.y - (spot.y - shift.y) * grown))
            .keptOnScreen(over: fit)
    }

    public func dragged(by moved: ScreenSize, over fit: VideoFit) -> VideoZoom {
        guard isIn else { return self }
        return VideoZoom(factor: factor, shift: ScreenPoint(x: shift.x + moved.width, y: shift.y + moved.height))
            .keptOnScreen(over: fit)
    }

    public func screenSpread(over fit: VideoFit) -> ScreenArea {
        ScreenArea(x: shift.x, y: shift.y, width: fit.screen.width * factor, height: fit.screen.height * factor)
    }

    public func keptOnScreen(over fit: VideoFit) -> VideoZoom {
        VideoZoom(factor: factor, shift: ScreenPoint(x: kept(shift.x, fit.screen.width, fit.fitted.width),
                                                 y: kept(shift.y, fit.screen.height, fit.fitted.height)))
    }

    private func kept(_ shift: Double, _ room: Double, _ side: Double) -> Double {
        let size = side * factor
        let margin = (room - side) / 2 * factor
        let start = size <= room ? (room - size) / 2 : max(room - size, min(0, margin + shift))
        return start - margin
    }
}
