import Foundation

public struct FlickClock: Sendable {
    private static let longestTick: TimeInterval = 1

    private var flick: String?
    private var secondsShown: TimeInterval = 0
    private var lastTick: Date?
    private var gone = false

    public init() {}

    public var shareShown: Double { min(1, secondsShown / FlickPace.secondsOnScreen) }

    public mutating func tick(now: Date, showing flick: String, holding: Bool) -> Bool {
        let tick = lastTick.map { now.timeIntervalSince($0) } ?? 0
        lastTick = now
        guard flick == self.flick else {
            self.flick = flick
            secondsShown = 0
            gone = false
            return false
        }
        guard !gone, tick > 0, tick <= Self.longestTick else { return false }
        secondsShown += tick
        guard secondsShown >= FlickPace.secondsOnScreen else { return false }
        if holding {
            secondsShown = secondsShown.truncatingRemainder(dividingBy: FlickPace.secondsOnScreen)
            return false
        }
        gone = true
        return true
    }
}
