import Testing
@testable import WarmGunKit

@Suite struct FastPlayTests {
    @Test func theReadoutGivesWhereThePictureIsAndHowLongTheVideoRuns() {
        #expect(FastPlay.readout(at: 260, of: 735) == "4:20 / 12:15")
    }
}

extension FastPlayTests {
    @Test func anHourOrMoreShowsItsHours() {
        #expect(FastPlay.readout(at: 3723, of: 4200) == "1:02:03 / 1:10:00")
    }
}

extension FastPlayTests {
    @Test func aTimeThePlayerCannotTellYetReadsAsZero() {
        #expect(FastPlay.readout(at: .nan, of: .infinity) == "0:00 / 0:00")
        #expect(FastPlay.readout(at: -3, of: 9.6) == "0:00 / 0:09")
    }
}

extension FastPlayTests {
    @Test func steppingInPlaceOfFastPlayMovesEightSecondsForEachSecondHeld() {
        #expect(FastPlay.stepped(from: 100, rate: 8, after: 0.25, within: 735) == 102)
        #expect(FastPlay.stepped(from: 100, rate: -8, after: 0.25, within: 735) == 98)
    }
}

extension FastPlayTests {
    @Test func steppingStopsAtEitherEndOfTheVideo() {
        #expect(FastPlay.stepped(from: 1, rate: -8, after: 0.25, within: 735) == 0)
        #expect(FastPlay.stepped(from: 734, rate: 8, after: 0.25, within: 735) == 735)
    }
}

extension FastPlayTests {
    @Test func aPlayerThatGaveUpOnPlayingFastIsToldToAgain() {
        #expect(FastPlay.move(ready: true, canPlayFast: true, playingAt: 0, wanted: -8, from: 100) == .play)
        #expect(FastPlay.move(ready: true, canPlayFast: true, playingAt: -8, wanted: -8, from: 100) == .keepGoing)
    }
}

extension FastPlayTests {
    @Test func aVideoThatCannotPlayFastStepsAndOneNotReadyWaits() {
        #expect(FastPlay.move(ready: true, canPlayFast: false, playingAt: 0, wanted: -8, from: 100) == .step)
        #expect(FastPlay.move(ready: false, canPlayFast: true, playingAt: 0, wanted: -8, from: 100) == .keepGoing)
    }
}

extension FastPlayTests {
    @Test func playingBackFastThatReachedTheStartWaitsThere() {
        #expect(FastPlay.move(ready: true, canPlayFast: true, playingAt: -8, wanted: -8, from: -0.4) == .waitAtStart)
        #expect(FastPlay.move(ready: true, canPlayFast: true, playingAt: 0, wanted: -8, from: 0) == .keepGoing)
        #expect(FastPlay.move(ready: true, canPlayFast: true, playingAt: 0, wanted: 8, from: 0) == .play)
    }
}

extension FastPlayTests {
    @Test func holdingLongerDoublesTheSpeedEveryTwoSecondsUpToSixtyFourTimes() {
        #expect(FastPlay.rate(heldFor: 0) == 8)
        #expect(FastPlay.rate(heldFor: 1.9) == 8)
        #expect(FastPlay.rate(heldFor: 2) == 16)
        #expect(FastPlay.rate(heldFor: 4) == 32)
        #expect(FastPlay.rate(heldFor: 6) == 64)
        #expect(FastPlay.rate(heldFor: 60) == 64)
    }
}
