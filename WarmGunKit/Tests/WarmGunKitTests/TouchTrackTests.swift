import Foundation
import Testing
@testable import WarmGunKit

@Suite struct TouchTrackTests {
    let spot = ScreenPoint(x: 30, y: 400)
    let start = Date(timeIntervalSinceReferenceDate: 0)

    private func touchDown() -> TouchTrack {
        var touch = TouchTrack()
        _ = touch.arrives(at: spot, on: .next, when: start)
        return touch
    }

    @Test func aDragPastTheSlopWhileZoomedMovesTheVideoAndIsNoTapAndNoHold() {
        var touch = touchDown()
        #expect(touch.drag(by: .zero, zoomedIn: true, playingFast: false) == nil)
        #expect(touch.drag(by: ScreenSize(width: 6, height: 0), zoomedIn: true, playingFast: false) == nil)
        #expect(touch.countsAsATap)
        #expect(touch.drag(by: ScreenSize(width: 12, height: 0), zoomedIn: true, playingFast: false)
                == ScreenSize(width: 12, height: 0))
        #expect(touch.drag(by: ScreenSize(width: 15, height: -4), zoomedIn: true, playingFast: false)
                == ScreenSize(width: 3, height: -4))
        #expect(!touch.countsAsATap)
        #expect(touch.lift(after: ScreenSize(width: 1, height: 1), at: start.addingTimeInterval(0.1)) == .dropped)
    }
}

extension TouchTrackTests {
    @Test func theNextTouchCountsAfreshEvenOnTheSameSpot() {
        var touch = touchDown()
        _ = touch.drag(by: ScreenSize(width: 50, height: 0), zoomedIn: true, playingFast: false)
        _ = touch.lift(after: ScreenSize(width: 50, height: 0), at: start.addingTimeInterval(0.1))
        #expect(!touch.countsAsATap)
        #expect(touch.arrives(at: spot, on: .next, when: start) == true)
        #expect(touch.countsAsATap)
        #expect(touch.lift(after: .zero, at: start.addingTimeInterval(0.1)) == .released(after: 0.1))
    }
}

extension TouchTrackTests {
    @Test func aDragAtFullSizeMovesNothingAndIsDroppedAsBefore() {
        var touch = touchDown()
        #expect(touch.drag(by: ScreenSize(width: 50, height: 0), zoomedIn: false, playingFast: false) == nil)
        #expect(touch.countsAsATap)
        #expect(touch.lift(after: ScreenSize(width: 50, height: 0), at: start.addingTimeInterval(0.1)) == .dropped)
    }
}

extension TouchTrackTests {
    @Test func aFingerThatStraysWhileHoldingPlaysOnFastAndMovesNothing() {
        var touch = touchDown()
        _ = touch.drag(by: .zero, zoomedIn: true, playingFast: false)
        _ = touch.drag(by: ScreenSize(width: 2, height: 0), zoomedIn: true, playingFast: true)
        #expect(touch.drag(by: ScreenSize(width: 40, height: 0), zoomedIn: true, playingFast: true) == nil)
    }
}

extension TouchTrackTests {
    @Test func aPinchGivesEachStepOfItsScaleAndIsNoTapAndNoDrag() {
        var touch = touchDown()
        _ = touch.drag(by: .zero, zoomedIn: true, playingFast: false)
        #expect(touch.pinch(at: spot, to: 2) == 2)
        #expect(touch.pinch(at: spot, to: 3) == 1.5)
        #expect(!touch.countsAsATap)
        #expect(touch.drag(by: ScreenSize(width: 60, height: 0), zoomedIn: true, playingFast: false) == nil)
        #expect(touch.lift(after: .zero, at: start.addingTimeInterval(0.1)) == .dropped)
        touch.endPinch()
        #expect(touch.pinch(at: spot, to: 1.25) == 1.25)
    }
}

extension TouchTrackTests {
    @Test func aPinchOnAnotherSpotStartsItsScaleAfresh() {
        var touch = TouchTrack()
        _ = touch.pinch(at: spot, to: 4)
        #expect(touch.pinch(at: ScreenPoint(x: 1, y: 1), to: 2) == 2)
    }
}

extension TouchTrackTests {
    @Test func aTouchArrivesOnceHoweverOftenItIsHeardFrom() {
        var touch = TouchTrack()
        #expect(touch.arrives(at: spot, on: .next, when: start) == true)
        #expect(touch.arrives(at: spot, on: .next, when: start.addingTimeInterval(0.05)) == false)
        #expect(touch.lift(after: .zero, at: start.addingTimeInterval(0.1)) == .released(after: 0.1))
    }
}

extension TouchTrackTests {
    @Test func aTouchTheSystemTakesAwayIsDroppedAndTheNextOneOnItsSpotArrives() {
        var touch = touchDown()
        #expect(touch.takenAway(since: start) == true)
        #expect(touch.arrives(at: spot, on: .next, when: start.addingTimeInterval(1)) == true)
    }
}

extension TouchTrackTests {
    @Test func aTouchThatLiftedIsNotTakenAwayNorIsTheOneThatCameAfterIt() {
        var touch = touchDown()
        _ = touch.lift(after: .zero, at: start.addingTimeInterval(0.1))
        #expect(touch.takenAway(since: start) == false)
        _ = touch.arrives(at: spot, on: .next, when: start.addingTimeInterval(0.2))
        #expect(touch.takenAway(since: start) == false)
        #expect(touch.lift(after: .zero, at: start.addingTimeInterval(0.3)) != .dropped)
    }
}

extension TouchTrackTests {
    @Test func aTouchKeepsTheActionItBeganOnUntilTheNextTouch() {
        var touch = TouchTrack()
        _ = touch.arrives(at: spot, on: .next, when: start)
        _ = touch.arrives(at: spot, on: nil, when: start.addingTimeInterval(0.1))
        _ = touch.lift(after: .zero, at: start.addingTimeInterval(0.2))
        #expect(touch.action == .next)
        _ = touch.arrives(at: spot, on: nil, when: start.addingTimeInterval(0.3))
        #expect(touch.action == nil)
    }
}
