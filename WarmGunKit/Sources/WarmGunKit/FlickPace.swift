import Foundation

public enum FlickPace {
    public static let speed = 50
    public static let secondsOnScreen = 10.0

    private static let slowestSpeed = 5.0
    private static let fastestSpeed = 100.0
    private static let slowestBeatsPerMinute = 5.0
    private static let fastestBeatsPerMinute = 200.0
    private static let beatsPerLoop = 1.0

    public static var beatsPerMinute: Double {
        let share = (Double(speed) - slowestSpeed) / (fastestSpeed - slowestSpeed)
        return slowestBeatsPerMinute * pow(fastestBeatsPerMinute / slowestBeatsPerMinute, share)
    }

    public static var secondsPerLoop: Double { 60 * beatsPerLoop / beatsPerMinute }

    public static func rate(forFlickLasting seconds: Double) -> Double {
        guard seconds.isFinite, seconds > 0 else { return 1 }
        return seconds / secondsPerLoop
    }
}
