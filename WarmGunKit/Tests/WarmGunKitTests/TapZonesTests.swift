import Testing
@testable import WarmGunKit

@Suite struct TapZonesTests {
    private let upright = TapZones(screen: ScreenSize(width: 390, height: 844))

    @Test func theOuterThirdsAreTheNavigationHalvesOfTheScreen() {
        #expect(upright.action(at: ScreenPoint(x: 40, y: 400)) == .previous)
        #expect(upright.action(at: ScreenPoint(x: 350, y: 400)) == .next)
    }

    @Test func aTapOnADividingLineBelongsToTheZoneRightOfOrBelowIt() {
        #expect(upright.action(at: ScreenPoint(x: 130, y: 400)) == .center)
        #expect(upright.action(at: ScreenPoint(x: 260, y: 400)) == .next)
        #expect(upright.action(at: ScreenPoint(x: 195, y: 844 / 3)) == .center)
        #expect(upright.action(at: ScreenPoint(x: 195, y: 844 * 2 / 3)) == .lock)
    }

    @Test func onlyTheMiddleColumnSplitsIntoTrashAboveAndLockBelow() {
        #expect(upright.action(at: ScreenPoint(x: 195, y: 100)) == .trash)
        #expect(upright.action(at: ScreenPoint(x: 195, y: 800)) == .lock)
        #expect(upright.action(at: ScreenPoint(x: 195, y: 422)) == .center)
    }

    @Test func aScreenWithNoAreaReadsAsTheCenter() {
        for empty in [ScreenSize.zero, ScreenSize(width: -390, height: 844), ScreenSize(width: 390, height: -844)] {
            #expect(TapZones(screen: empty).action(at: ScreenPoint(x: 5, y: 5)) == .center)
        }
    }
}
