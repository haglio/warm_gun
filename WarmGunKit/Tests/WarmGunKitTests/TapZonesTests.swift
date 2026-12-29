import Testing
@testable import WarmGunKit

@Suite struct TapZonesTests {
    private let upright = TapZones(screen: ScreenSize(width: 390, height: 844), safeTop: 59)
    private let sideways = TapZones(screen: ScreenSize(width: 844, height: 390), safeTop: 0)

    @Test func theOuterThirdsAreTheNavigationHalvesOfTheScreen() {
        #expect(upright.action(at: ScreenPoint(x: 40, y: 400)) == .previous)
        #expect(upright.action(at: ScreenPoint(x: 350, y: 400)) == .next)
    }

    @Test func aTapOnADividingLineBelongsToTheZoneRightOfOrBelowIt() {
        #expect(upright.action(at: ScreenPoint(x: 130, y: 400)) == .center)
        #expect(upright.action(at: ScreenPoint(x: 260, y: 400)) == .next)
        #expect(upright.action(at: ScreenPoint(x: 195, y: 132)) == .center)
        #expect(upright.action(at: ScreenPoint(x: 195, y: 844 * 2 / 3)) == .lock)
    }

    @Test func trashIsASmallPlaceAroundItsButtonAtTheTop() {
        for spot in [ScreenPoint(x: 150, y: 0), ScreenPoint(x: 239, y: 131)] {
            #expect(upright.action(at: spot) == .trash)
        }
        for spot in [ScreenPoint(x: 377, y: 0), ScreenPoint(x: 466, y: 72)] {
            #expect(sideways.action(at: spot) == .trash)
        }
    }

    @Test func aTapBesideTrashDoesNothing() {
        for spot in [ScreenPoint(x: 149, y: 60), ScreenPoint(x: 240, y: 60), ScreenPoint(x: 130, y: 131)] {
            #expect(upright.action(at: spot) == nil)
        }
        for spot in [ScreenPoint(x: 376, y: 30), ScreenPoint(x: 467, y: 30)] {
            #expect(sideways.action(at: spot) == nil)
        }
    }

    @Test func theCenterReachesUpToTheEndOfTrash() {
        #expect(upright.action(at: ScreenPoint(x: 131, y: 132)) == .center)
        #expect(sideways.action(at: ScreenPoint(x: 422, y: 73)) == .center)
    }

    @Test func theLowestThirdOfTheMiddleIsLock() {
        #expect(upright.action(at: ScreenPoint(x: 195, y: 800)) == .lock)
    }

    @Test func aScreenWithNoAreaReadsAsTheCenter() {
        for empty in [ScreenSize.zero, ScreenSize(width: -390, height: 844), ScreenSize(width: 390, height: -844)] {
            #expect(TapZones(screen: empty, safeTop: 0).action(at: ScreenPoint(x: 5, y: 5)) == .center)
        }
    }
}
