import Foundation
import Testing
@testable import WarmGunKit

@Suite struct VideoZoomTests {
    static let upright = VideoFit(screen: ScreenSize(width: 400, height: 800), video: ScreenSize(width: 1000, height: 2000))
    static let wide = VideoFit(screen: ScreenSize(width: 400, height: 800), video: ScreenSize(width: 1600, height: 800))

    static func videoEdges(_ zoom: VideoZoom, over fit: VideoFit) -> ScreenArea {
        let spread = zoom.screenSpread(over: fit)
        let size = ScreenSize(width: fit.fitted.width * zoom.factor, height: fit.fitted.height * zoom.factor)
        return ScreenArea(x: spread.x + (spread.width - size.width) / 2,
                          y: spread.y + (spread.height - size.height) / 2,
                      width: size.width, height: size.height)
    }

    @Test func aPinchZoomsInOnTheSpotBetweenTheFingers() {
        let zoom = VideoZoom().pinched(by: 2, at: ScreenPoint(x: 100, y: 600), over: Self.upright)
        #expect(zoom.factor == 2)
        #expect(Self.videoEdges(zoom, over: Self.upright) == ScreenArea(x: -100, y: -600, width: 800, height: 1600))
        let closer = zoom.pinched(by: 2, at: ScreenPoint(x: 100, y: 600), over: Self.upright)
        #expect(Self.videoEdges(closer, over: Self.upright) == ScreenArea(x: -300, y: -1800, width: 1600, height: 3200))
    }
}

extension VideoZoomTests {
    @Test func zoomingOutNeverGoesBelowTheWholeVideo() {
        let zoom = VideoZoom().pinched(by: 3, at: ScreenPoint(x: 10, y: 10), over: Self.upright)
            .pinched(by: 0.1, at: ScreenPoint(x: 390, y: 700), over: Self.upright)
        #expect(zoom == VideoZoom())
        #expect(!zoom.isIn)
        #expect(zoom.screenSpread(over: Self.upright) == ScreenArea(x: 0, y: 0, width: 400, height: 800))
    }
}

extension VideoZoomTests {
    @Test func zoomingInStopsAtEightTimes() {
        let zoom = VideoZoom().pinched(by: 100, at: ScreenPoint(x: 200, y: 400), over: Self.upright)
        #expect(zoom.factor == 8)
    }
}

extension VideoZoomTests {
    @Test func aSideStillShorterThanTheScreenStaysInTheMiddle() {
        let zoom = VideoZoom().pinched(by: 2, at: ScreenPoint(x: 0, y: 300), over: Self.wide)
        #expect(Self.videoEdges(zoom, over: Self.wide) == ScreenArea(x: 0, y: 200, width: 800, height: 400))
    }
}

extension VideoZoomTests {
    @Test func aPinchBesideTheVideoLeavesNoBlackInsideItsEdges() {
        let zoom = VideoZoom().pinched(by: 5, at: ScreenPoint(x: 200, y: 0), over: Self.wide)
        #expect(Self.videoEdges(zoom, over: Self.wide) == ScreenArea(x: -800, y: 0, width: 2000, height: 1000))
    }
}

extension VideoZoomTests {
    @Test func aDragMovesTheZoomedVideoAndStopsAtItsEdges() {
        let zoom = VideoZoom().pinched(by: 2, at: ScreenPoint(x: 200, y: 400), over: Self.upright)
        let moved = zoom.dragged(by: ScreenSize(width: 50, height: -100), over: Self.upright)
        #expect(Self.videoEdges(moved, over: Self.upright) == ScreenArea(x: -150, y: -500, width: 800, height: 1600))
        let far = zoom.dragged(by: ScreenSize(width: 5000, height: -5000), over: Self.upright)
        #expect(Self.videoEdges(far, over: Self.upright) == ScreenArea(x: 0, y: -800, width: 800, height: 1600))
    }
}

extension VideoZoomTests {
    @Test func aDragPastAnEdgeDoesNotHaveToBeUndoneFirst() {
        let zoom = VideoZoom().pinched(by: 2, at: ScreenPoint(x: 200, y: 400), over: Self.upright)
            .dragged(by: ScreenSize(width: 5000, height: 0), over: Self.upright)
            .dragged(by: ScreenSize(width: -30, height: 0), over: Self.upright)
        #expect(Self.videoEdges(zoom, over: Self.upright).x == -30)
    }
}

extension VideoZoomTests {
    @Test func aVideoAtFullSizeDoesNotMoveUnderADrag() {
        #expect(VideoZoom().dragged(by: ScreenSize(width: 50, height: 50), over: Self.wide) == VideoZoom())
    }
}

extension VideoZoomTests {
    @Test func turningThePhoneKeepsTheZoomedVideoWithinItsEdges() {
        let zoom = VideoZoom().pinched(by: 2, at: ScreenPoint(x: 0, y: 800), over: Self.upright)
        let turned = VideoFit(screen: ScreenSize(width: 800, height: 400), video: Self.upright.video)
        let edges = Self.videoEdges(zoom.keptOnScreen(over: turned), over: turned)
        #expect(edges == ScreenArea(x: 200, y: -400, width: 400, height: 800))
    }
}
