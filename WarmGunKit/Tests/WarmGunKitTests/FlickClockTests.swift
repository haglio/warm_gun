import Foundation
import Testing
@testable import WarmGunKit

@Suite struct FlickClockTests {
    private func run(_ clock: inout FlickClock, showing flick: String, for seconds: Double,
                     from start: Double = 0, holding: Bool = false) -> Int {
        var dues = 0
        var t = start
        while t <= start + seconds + 1e-9 {
            if clock.tick(now: Date(timeIntervalSince1970: t), showing: flick, holding: holding) { dues += 1 }
            t += 0.25
        }
        return dues
    }

    @Test func aFlickIsDueToGoAfterFunTimesTenSecondsOnScreen() {
        var clock = FlickClock()

        let early = run(&clock, showing: "a.mp4", for: 9.75)
        let due = clock.tick(now: Date(timeIntervalSince1970: 10.0), showing: "a.mp4", holding: false)

        #expect(early == 0)
        #expect(due)
    }

    @Test func itIsDueOnceAndTheNextFlickStartsItsOwnTenSeconds() {
        var clock = FlickClock()

        let first = run(&clock, showing: "a.mp4", for: 20)
        let second = run(&clock, showing: "b.mp4", for: 9.75, from: 20.25)

        #expect(first == 1)
        #expect(second == 0)
    }

    @Test func timeWhilePausedDoesNotCount() {
        var clock = FlickClock()
        _ = run(&clock, showing: "a.mp4", for: 5)

        let dueAfterThePause = clock.tick(now: Date(timeIntervalSince1970: 60), showing: "a.mp4", holding: false)

        #expect(!dueAfterThePause)
        let afterThePause = run(&clock, showing: "a.mp4", for: 4.5, from: 60.25)
        #expect(afterThePause == 0)
    }

    @Test func aHeldFlickIsNeverDueAndStartsItsTenSecondsOverEachTime() {
        var clock = FlickClock()

        let dues = run(&clock, showing: "a.mp4", for: 25, holding: true)

        #expect(dues == 0)
        #expect(abs(clock.shareShown - 0.5) < 0.03)
    }

    @Test func theShareShownGrowsWithTheSecondsOnScreen() {
        var clock = FlickClock()
        _ = run(&clock, showing: "a.mp4", for: 5.25)

        #expect(abs(clock.shareShown - 0.5) < 0.03)
    }
}
