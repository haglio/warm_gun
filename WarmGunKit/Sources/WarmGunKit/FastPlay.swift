import Foundation

public enum FastPlay {
    private static let startRate = 8.0
    private static let doublesEvery: TimeInterval = 2
    private static let doublings = 3.0

    public static func rate(heldFor seconds: TimeInterval) -> Double {
        startRate * pow(2, min((seconds / doublesEvery).rounded(.down), doublings))
    }

    public enum Move: Equatable, Sendable {
        case keepGoing, play, step, waitAtStart
    }

    public static func move(ready: Bool, canPlayFast: Bool, playingAt current: Double,
                            wanted: Double, from seconds: Double) -> Move {
        guard ready else { return .keepGoing }
        if wanted < 0, seconds <= 0 { return current == 0 ? .keepGoing : .waitAtStart }
        guard canPlayFast else { return .step }
        return current == wanted ? .keepGoing : .play
    }

    public static func readout(at seconds: Double, of duration: Double) -> String {
        "\(clock(seconds)) / \(clock(duration))"
    }

    public static func stepped(from seconds: Double, rate: Double, after elapsed: Double,
                               within duration: Double) -> Double {
        min(max(seconds + rate * elapsed, 0), duration)
    }

    private static func clock(_ seconds: Double) -> String {
        let whole = seconds.isFinite ? max(Int(seconds), 0) : 0
        let (hours, minutes, secs) = (whole / 3600, whole / 60 % 60, whole % 60)
        let tail = String(format: "%02d", secs)
        return hours > 0 ? "\(hours):\(String(format: "%02d", minutes)):\(tail)" : "\(minutes):\(tail)"
    }
}
