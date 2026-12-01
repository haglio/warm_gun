import Foundation

public enum FastPlay {
    public static let rate = 8.0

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
