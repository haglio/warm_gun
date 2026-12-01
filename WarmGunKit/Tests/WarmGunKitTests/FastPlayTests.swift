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
