import Foundation
import Testing
@testable import WarmGunKit

@Suite struct HeldPressTests {
    private let start = Date(timeIntervalSince1970: 1_000)

    @Test func aQuickPressOfLeftOrRightIsStillPreviousOrNext() {
        let press = HeldPress(action: .next, at: start)
        #expect(press.ended(.released(after: 0.1)) == .tap(.next))
    }
}

extension HeldPressTests {
    @Test func holdingRightPlaysForwardAtEightTimesAndLettingGoIsNoNext() {
        var press = HeldPress(action: .next, at: start)
        #expect(press.held(at: start.addingTimeInterval(HeldPress.holdAfter)) == 8)
        #expect(press.ended(.released(after: 3)) == PressEnd.none)
    }
}

extension HeldPressTests {
    @Test func holdingLeftPlaysBackwardAtEightTimes() {
        var press = HeldPress(action: .previous, at: start)
        #expect(press.held(at: start.addingTimeInterval(HeldPress.holdAfter)) == -8)
    }
}

extension HeldPressTests {
    @Test func aPressNotYetHeldLongEnoughStaysATap() {
        var press = HeldPress(action: .next, at: start)
        #expect(press.held(at: start.addingTimeInterval(HeldPress.holdAfter / 2)) == nil)
        #expect(press.ended(.released(after: HeldPress.holdAfter / 2)) == .tap(.next))
    }
}

extension HeldPressTests {
    @Test func onlyLeftAndRightPlayFast() {
        for action in [TapAction.trash, .lock, .center] {
            var press = HeldPress(action: action, at: start)
            #expect(press.held(at: start.addingTimeInterval(5)) == nil)
            #expect(press.ended(.released(after: 5)) == .tap(action))
        }
    }
}

extension HeldPressTests {
    @Test func aHoldTheVideoEndedUnderLetsGoWithoutATap() {
        var press = HeldPress(action: .next, at: start)
        _ = press.held(at: start.addingTimeInterval(1))
        press.videoChanged()
        #expect(press.held(at: start.addingTimeInterval(2)) == nil)
        #expect(press.ended(.released(after: 3)) == PressEnd.none)
    }
}

extension HeldPressTests {
    @Test func aPressTheSystemTookAwayOrASwipeIsNoTap() {
        let press = HeldPress(action: .previous, at: start)
        #expect(press.ended(.dropped) == PressEnd.none)
        #expect(press.ended(.released(after: 0.1)) == .tap(.previous))
    }
}

extension HeldPressTests {
    @Test func onlyLeftAndRightCanBeHeld() {
        #expect(HeldPress.holdable == [.previous, .next])
    }
}

extension HeldPressTests {
    @Test func aFingerLiftedInTimeIsATapEvenWhenTheLiftIsHeardAfterTheHoldBegan() {
        var press = HeldPress(action: .next, at: start)
        _ = press.held(at: start.addingTimeInterval(HeldPress.holdAfter))
        #expect(press.ended(.released(after: 0.06)) == .tap(.next))
    }
}
