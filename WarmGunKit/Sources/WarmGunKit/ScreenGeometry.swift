import Foundation

public struct ScreenPoint: Equatable, Sendable {
    public static let zero = ScreenPoint(x: 0, y: 0)

    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct ScreenSize: Equatable, Sendable {
    public static let zero = ScreenSize(width: 0, height: 0)

    public let width: Double
    public let height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

public struct ScreenArea: Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public func contains(_ spot: ScreenPoint) -> Bool {
        spot.x >= x && spot.x < x + width && spot.y >= y && spot.y < y + height
    }
}
