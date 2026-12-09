import Foundation
import Testing
@testable import WarmGunKit

@Suite struct FlickPaceTests {
    @Test func speedFiftyIsFunTimesBeatOfAboutTwentyNineAMinute() {
        #expect(abs(FlickPace.beatsPerMinute - 28.697) < 0.001)
    }

    @Test func oneFlickLastsOneBeatOfTheWave() {
        #expect(abs(FlickPace.secondsPerLoop - 60 / FlickPace.beatsPerMinute) < 1e-9)
    }

    @Test func aFlickShorterThanTheBeatPlaysSlowerAndALongerOneFaster() {
        let beat = FlickPace.secondsPerLoop

        #expect(abs(FlickPace.rate(forFlickLasting: beat / 2) - 0.5) < 1e-9)
        #expect(abs(FlickPace.rate(forFlickLasting: beat * 2) - 2) < 1e-9)
    }

    @Test func aFlickWhoseLengthCannotBeReadPlaysAtItsOwnSpeed() {
        #expect(FlickPace.rate(forFlickLasting: .nan) == 1)
        #expect(FlickPace.rate(forFlickLasting: 0) == 1)
    }
}
