import Foundation
import Testing
@testable import WarmGunKit

@Suite struct TouchTrackTests {
    let spot = ScreenPoint(x: 30, y: 400)

    @Test func aDragPastTheSlopWhileZoomedMovesTheVideoAndIsNoTapAndNoHold() {
        var touch = TouchTrack()
        #expect(touch.drag(from: spot, by: .zero, zoomedIn: true, playingFast: false) == nil)
        #expect(touch.drag(from: spot, by: ScreenSize(width: 6, height: 0), zoomedIn: true, playingFast: false) == nil)
        #expect(touch.countsAsATap)
        #expect(touch.drag(from: spot, by: ScreenSize(width: 12, height: 0), zoomedIn: true, playingFast: false)
                == ScreenSize(width: 12, height: 0))
        #expect(touch.drag(from: spot, by: ScreenSize(width: 15, height: -4), zoomedIn: true, playingFast: false)
                == ScreenSize(width: 3, height: -4))
        #expect(!touch.countsAsATap)
        #expect(touch.lift(after: ScreenSize(width: 1, height: 1)) == .dropped)
    }
}

extension TouchTrackTests {
    @Test func theNextTouchCountsAfreshEvenOnTheSameSpot() {
        var touch = TouchTrack()
        _ = touch.drag(from: spot, by: ScreenSize(width: 50, height: 0), zoomedIn: true, playingFast: false)
        _ = touch.lift(after: ScreenSize(width: 50, height: 0))
        #expect(!touch.countsAsATap)
        #expect(touch.drag(from: spot, by: .zero, zoomedIn: true, playingFast: false) == nil)
        #expect(touch.countsAsATap)
        #expect(touch.lift(after: .zero) == .released)
    }
}

extension TouchTrackTests {
    @Test func aDragAtFullSizeMovesNothingAndIsDroppedAsBefore() {
        var touch = TouchTrack()
        #expect(touch.drag(from: spot, by: ScreenSize(width: 50, height: 0), zoomedIn: false, playingFast: false) == nil)
        #expect(touch.countsAsATap)
        #expect(touch.lift(after: ScreenSize(width: 50, height: 0)) == .dropped)
    }
}

extension TouchTrackTests {
    @Test func aFingerThatStraysWhileHoldingPlaysOnFastAndMovesNothing() {
        var touch = TouchTrack()
        _ = touch.drag(from: spot, by: .zero, zoomedIn: true, playingFast: false)
        _ = touch.drag(from: spot, by: ScreenSize(width: 2, height: 0), zoomedIn: true, playingFast: true)
        #expect(touch.drag(from: spot, by: ScreenSize(width: 40, height: 0), zoomedIn: true, playingFast: true) == nil)
    }
}

extension TouchTrackTests {
    @Test func aPinchGivesEachStepOfItsScaleAndIsNoTapAndNoDrag() {
        var touch = TouchTrack()
        _ = touch.drag(from: spot, by: .zero, zoomedIn: true, playingFast: false)
        #expect(touch.pinch(at: spot, to: 2) == 2)
        #expect(touch.pinch(at: spot, to: 3) == 1.5)
        #expect(!touch.countsAsATap)
        #expect(touch.drag(from: spot, by: ScreenSize(width: 60, height: 0), zoomedIn: true, playingFast: false) == nil)
        #expect(touch.lift(after: .zero) == .dropped)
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
