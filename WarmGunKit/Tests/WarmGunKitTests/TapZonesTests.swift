import Testing
@testable import WarmGunKit

@Suite struct TapZonesTests {
    private let upright = Self.upright(controlsShown: false)
    private let sideways = Self.sideways(controlsShown: false)
    private let uprightWithControls = Self.upright(controlsShown: true)
    private let sidewaysWithControls = Self.sideways(controlsShown: true)

    private static func upright(controlsShown: Bool) -> TapZones {
        TapZones(screen: ScreenSize(width: 390, height: 844), safe: SafeEdges(top: 59, left: 0, right: 0),
                 controlsShown: controlsShown, pointerShowsControls: false)
    }

    private static func sideways(controlsShown: Bool) -> TapZones {
        TapZones(screen: ScreenSize(width: 844, height: 390), safe: SafeEdges(top: 0, left: 59, right: 59),
                 controlsShown: controlsShown, pointerShowsControls: false)
    }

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

    @Test func withTheControlsShownPreviousAndNextAreOnlyAroundTheirButtons() {
        for spot in [ScreenPoint(x: 0, y: 374), ScreenPoint(x: 90, y: 469)] {
            #expect(uprightWithControls.action(at: spot) == .previous)
        }
        for spot in [ScreenPoint(x: 299, y: 374), ScreenPoint(x: 389, y: 469)] {
            #expect(uprightWithControls.action(at: spot) == .next)
        }
        for spot in [ScreenPoint(x: 0, y: 147), ScreenPoint(x: 149, y: 242)] {
            #expect(sidewaysWithControls.action(at: spot) == .previous)
        }
        for spot in [ScreenPoint(x: 694, y: 147), ScreenPoint(x: 843, y: 242)] {
            #expect(sidewaysWithControls.action(at: spot) == .next)
        }
    }

    @Test func withTheControlsShownATapThatMissesEveryZoneIsTheCenter() {
        for spot in [ScreenPoint(x: 91, y: 420), ScreenPoint(x: 40, y: 373), ScreenPoint(x: 350, y: 470),
                     ScreenPoint(x: 40, y: 800), ScreenPoint(x: 149, y: 60)] {
            #expect(uprightWithControls.action(at: spot) == .center)
        }
    }

    @Test func whereMovingThePointerShowsTheControlsPreviousAndNextStayWide() {
        let mac = TapZones(screen: ScreenSize(width: 1440, height: 900), safe: .none,
                           controlsShown: true, pointerShowsControls: true)
        for spot in [ScreenPoint(x: 0, y: 0), ScreenPoint(x: 479, y: 899)] {
            #expect(mac.action(at: spot) == .previous)
        }
        for spot in [ScreenPoint(x: 960, y: 0), ScreenPoint(x: 1439, y: 899)] {
            #expect(mac.action(at: spot) == .next)
        }
        #expect(mac.action(at: ScreenPoint(x: 720, y: 450)) == .center)
    }

    @Test func trashAndLockAreTheSameWithTheControlsShown() {
        for (spot, action) in [(ScreenPoint(x: 150, y: 0), TapAction.trash), (ScreenPoint(x: 239, y: 131), .trash),
                               (ScreenPoint(x: 130, y: 563), .lock), (ScreenPoint(x: 259, y: 843), .lock)] {
            #expect(uprightWithControls.action(at: spot) == action)
            #expect(upright.action(at: spot) == action)
        }
    }

    @Test func aScreenWithNoAreaReadsAsTheCenter() {
        for empty in [ScreenSize.zero, ScreenSize(width: -390, height: 844), ScreenSize(width: 390, height: -844)] {
            #expect(TapZones(screen: empty, safe: .none, controlsShown: false, pointerShowsControls: false)
                .action(at: ScreenPoint(x: 5, y: 5)) == .center)
        }
    }
}
