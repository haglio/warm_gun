import Testing
@testable import WarmGunKit

@Suite struct SessionTests {
    static let three = ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4",
                        "items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4",
                        "items/originals/videos/2D/landscape/AI/external_site/beta/video-three.mp4"]

    @Test func startsOnTheFirstEntryAndStagesTheOneAfterIt() {
        let session = Session(playlist: Self.three)
        #expect(session.index == 0)
        #expect(session.current == Self.three[0])
        #expect(session.staged == Self.three[1])
        #expect(session.locked == false)
    }
}

extension SessionTests {
    @Test func stepWrapsPastEitherEnd() {
        var session = Session(playlist: Self.three)
        session.step(1)
        #expect(session.index == 1)
        session.step(2)
        #expect(session.index == 0)
        session.step(-1)
        #expect(session.index == 2)
    }
}

extension SessionTests {
    @Test func advanceRollsOntoTheStagedVideoAndWrapsAtTheEnd() {
        var session = Session(playlist: Self.three, index: 2)
        #expect(session.staged == Self.three[0])
        session.advance()
        #expect(session.index == 0)
        session.advance()
        #expect(session.current == Self.three[1])
    }
}

extension SessionTests {
    @Test func lockHoldsTheVideoAndStagesNothingUntilItIsReleased() {
        var session = Session(playlist: Self.three)
        session.setLocked(true)
        #expect(session.locked)
        #expect(session.staged == nil)
        session.advance()
        #expect(session.index == 0)

        session.setLocked(false)
        #expect(session.staged == Self.three[1])
        session.advance()
        #expect(session.index == 1)
    }
}

extension SessionTests {
    @Test func navigatingReleasesTheLock() {
        var session = Session(playlist: Self.three)
        session.setLocked(true)
        session.step(1)
        #expect(session.locked == false)
        #expect(session.staged == Self.three[2])
    }
}

extension SessionTests {
    @Test func discardDropsTheCurrentEntryAndTheNextShiftsIntoItsPlace() {
        var session = Session(playlist: Self.three)
        #expect(session.discard() == Self.three[0])
        #expect(session.playlist == [Self.three[1], Self.three[2]])
        #expect(session.index == 0)
        #expect(session.current == Self.three[1])
    }
}

extension SessionTests {
    @Test func playingAVideoIntoAnEmptySessionStartsTheRunWithIt() {
        var session = Session(playlist: [])
        session.playFile(Self.three[0])
        #expect(session.playlist == [Self.three[0]])
        #expect(session.index == 0)
        #expect(session.current == Self.three[0])
    }
}

extension SessionTests {
    @Test func playingANewcomerSplicesItInAfterTheCurrentVideoAndPlaysIt() {
        var session = Session(playlist: Self.three)
        let newcomer = "items/originals/videos/2D/portrait/AI/external_site/gamma/video-four.mp4"
        session.playFile(newcomer)
        #expect(session.index == 1)
        #expect(session.current == newcomer)
        #expect(session.playlist == [Self.three[0], newcomer, Self.three[1], Self.three[2]])
    }
}

extension SessionTests {
    @Test func playingAVideoAlreadyInTheListJumpsToItWithoutGrowingIt() {
        var session = Session(playlist: Self.three)
        session.playFile(Self.three[2])
        #expect(session.index == 2)
        #expect(session.current == Self.three[2])
        #expect(session.playlist == Self.three)
    }
}

extension SessionTests {
    @Test func replacingThePlaylistRestartsAtTheTopWhenTheVideoIsGone() {
        var session = Session(playlist: Self.three, index: 1)
        let rebuilt = ["items/originals/videos/2D/portrait/AI/external_site/gamma/video-four.mp4",
                       "items/originals/videos/2D/landscape/AI/external_site/gamma/video-five.mp4"]
        session.replacePlaylist(rebuilt)
        #expect(session.index == 0)
        #expect(session.current == rebuilt[0])
        #expect(session.playlist == rebuilt)
    }
}

extension SessionTests {
    @Test func replacingThePlaylistKeepsTheVideoOnScreenWhenItSurvives() {
        var session = Session(playlist: Self.three, index: 1)
        session.setLocked(true)
        session.replacePlaylist(["items/originals/videos/2D/portrait/AI/external_site/gamma/video-four.mp4",
                                 Self.three[1],
                                 "items/originals/videos/2D/landscape/AI/external_site/gamma/video-five.mp4"])
        #expect(session.current == Self.three[1])
        #expect(session.index == 1)
        #expect(session.locked)
    }
}

extension SessionTests {
    @Test func theOnlyRemainingEntryCannotBeDiscarded() {
        var session = Session(playlist: [Self.three[0]])
        #expect(session.discard() == nil)
        #expect(session.playlist == [Self.three[0]])

        var empty = Session(playlist: [])
        #expect(empty.discard() == nil)
    }
}

extension SessionTests {
    @Test func discardingTheLastEntryWrapsToTheTop() {
        var session = Session(playlist: Self.three, index: 2)
        #expect(session.discard() == Self.three[2])
        #expect(session.index == 0)
        #expect(session.current == Self.three[0])
    }
}

extension SessionTests {
    @Test func aRestoredIndexBeyondTheListIsWrappedRatherThanTrusted() {
        let session = Session(playlist: Self.three, index: 7)
        #expect(session.index == 1)
        #expect(session.current == Self.three[1])

        let empty = Session(playlist: [], index: 3)
        #expect(empty.index == 0)
        #expect(empty.current == nil)
    }
}

extension SessionTests {
    @Test func discardReleasesTheLockSoTheRunCarriesOn() {
        var session = Session(playlist: Self.three)
        session.setLocked(true)
        #expect(session.discard() == Self.three[0])
        #expect(session.locked == false)
        #expect(session.staged == Self.three[2])

        var lone = Session(playlist: [Self.three[0]])
        lone.setLocked(true)
        #expect(lone.discard() == nil)
        #expect(lone.locked == false)
    }
}

extension SessionTests {
    @Test func anEmptyReplacementLeavesTheRunInPlace() {
        var session = Session(playlist: Self.three, index: 1)
        session.replacePlaylist([])
        #expect(session.playlist == Self.three)
        #expect(session.current == Self.three[1])
    }
}

extension SessionTests {
    @Test func aRebuildThatLosesTheHeldVideoReleasesTheHold() {
        var session = Session(playlist: Self.three, index: 1)
        session.setLocked(true)
        session.replacePlaylist(["items/originals/videos/2D/portrait/AI/external_site/gamma/video-four.mp4",
                                 "items/originals/videos/2D/landscape/AI/external_site/gamma/video-five.mp4"])
        #expect(session.index == 0)
        #expect(session.locked == false)
    }
}

extension SessionTests {
    @Test func aResumedRunStartsOverWhenEmptyRebuildsWhenItsVideoNoLongerFitsAndElseStands() {
        #expect(Session(playlist: []).resumption(currentFits: true, looping: .all) == .startFromTop)
        #expect(Session(playlist: []).resumption(currentFits: false, looping: .action) == .startFromTop)
        #expect(Session(playlist: Self.three).resumption(currentFits: false, looping: .single) == .rebuildAroundCurrent)
        #expect(Session(playlist: Self.three).resumption(currentFits: true, looping: .all) == .keep)
    }

    @Test(arguments: [LoopMode.action, .seed])
    func anActionOrSeedLoopIsLeftAsItIsEvenWhereItsVideosDoNotFit(mode: LoopMode) {
        #expect(Session(playlist: Self.three).resumption(currentFits: false, looping: mode) == .keepLooping)
        #expect(Session(playlist: Self.three).resumption(currentFits: true, looping: mode) == .keepLooping)
    }
}

extension SessionTests {
    @Test func theVideoOnScreenStaysWhenOthersLeaveTheLibrary() {
        var session = Session(playlist: Self.three, index: 2)
        session.setLocked(true)
        session.keep(only: [Self.three[1], Self.three[2]])
        #expect(session.playlist == [Self.three[1], Self.three[2]])
        #expect(session.current == Self.three[2])
        #expect(session.locked)
    }

    @Test func theNextVideoStillThereTakesThePlaceOfOneThatLeftTheLibrary() {
        var session = Session(playlist: Self.three, index: 1)
        session.setLocked(true)
        session.keep(only: [Self.three[0], Self.three[2]])
        #expect(session.current == Self.three[2])
        #expect(!session.locked)

        var last = Session(playlist: Self.three, index: 2)
        last.keep(only: [Self.three[0], Self.three[1]])
        #expect(last.current == Self.three[0])
    }

    @Test func aRunWhoseVideosAllLeftTheLibraryIsEmpty() {
        var session = Session(playlist: Self.three, index: 1)
        session.keep(only: [])
        #expect(session.playlist.isEmpty)
        #expect(session.current == nil)
    }
}

extension SessionTests {
    @Test func aRelaunchResumesTheSavedRunOnItsVideoLessWhatTheLibraryLost() {
        let known = Set([Self.three[0], Self.three[2]])
        let resumed = Session(restoring: Self.three, at: 2, locked: true, keeping: known)
        #expect(resumed.playlist == [Self.three[0], Self.three[2]])
        #expect(resumed.current == Self.three[2])
        #expect(resumed.locked)

        let lost = Session(restoring: Self.three, at: 1, locked: true, keeping: known)
        #expect(lost.current == Self.three[0])
        #expect(!lost.locked)

        let pastTheEnd = Session(restoring: Self.three, at: 7, locked: false, keeping: Set(Self.three))
        #expect(pastTheEnd.current == Self.three[0])
    }
}

extension SessionTests {
    static let newcomers = ["items/originals/videos/2D/portrait/AI/external_site/gamma/video-four.mp4",
                            "items/originals/videos/2D/portrait/AI/external_site/gamma/video-five.mp4"]

    @Test func newcomersPutNextPlayInTheirOrderStraightAfterTheVideoOnScreen() {
        var session = Session(playlist: Self.three, index: 1)
        session.setLocked(true)
        session.putNext(Self.newcomers)
        #expect(session.playlist == [Self.three[0], Self.three[1]] + Self.newcomers + [Self.three[2]])
        #expect(session.current == Self.three[1])
        #expect(session.locked)
    }

    @Test func aVideoAlreadyInTheRunMovesUpAndTheOneOnScreenStaysWhereItIs() {
        var session = Session(playlist: Self.three, index: 1)
        session.putNext([Self.three[0], Self.three[1]])
        #expect(session.playlist == [Self.three[1], Self.three[0], Self.three[2]])
        #expect(session.current == Self.three[1])
    }

    @Test func nothingIsPutNextInARunThatIsEmpty() {
        var session = Session(playlist: [])
        session.putNext(Self.newcomers)
        #expect(session.playlist.isEmpty)
    }
}

extension SessionTests {
    @Test func discardingThePreviousVideoLeavesTheRunOnTheOneItWaitsFor() {
        var session = Session(playlist: Self.three, index: 1)
        #expect(session.discard(Self.three[0]) == Self.three[0])
        #expect(session.current == Self.three[1])
        #expect(session.discard(Self.three[2]) == Self.three[2])
        #expect(session.current == Self.three[1])
        #expect(session.discard("no such video") == nil)
    }
}

extension SessionTests {
    @Test func aVideoPutBackPlaysWithTheOneItInterruptsComingNext() {
        var session = Session(playlist: Self.three, index: 1)
        _ = session.discard()
        session.putBack(Self.three[1])
        #expect(session.playlist == Self.three)
        #expect(session.current == Self.three[1])
        #expect(session.staged == Self.three[2])
    }
}

extension SessionTests {
    @Test func aVideoPutBackIntoARunThatAlreadyHasItIsPlayedAndNotDoubled() {
        var session = Session(playlist: Self.three)
        session.putBack(Self.three[2])
        #expect(session.playlist == Self.three)
        #expect(session.current == Self.three[2])
    }

    @Test func aVideoPutBackIntoAnEmptyRunIsTheWholeRun() {
        var session = Session(playlist: [])
        session.putBack(Self.three[0])
        #expect(session.playlist == [Self.three[0]])
        #expect(session.current == Self.three[0])
    }

    @Test func puttingAVideoBackReleasesTheLockOnTheOneItInterrupts() {
        var session = Session(playlist: Self.three)
        _ = session.discard()
        session.setLocked(true)
        session.putBack(Self.three[0])
        #expect(!session.locked)
    }
}
