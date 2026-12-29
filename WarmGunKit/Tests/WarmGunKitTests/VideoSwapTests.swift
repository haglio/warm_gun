import Foundation
import Testing
@testable import WarmGunKit

@Suite struct VideoSwapTests {
    static func video(_ name: String) -> PlayableVideo {
        PlayableVideo(path: name, url: URL(fileURLWithPath: "/invented/\(name).mp4"))
    }

    let one = video("one"), two = video("two"), three = video("three")

    func playing(_ video: PlayableVideo, then next: PlayableVideo? = nil) -> VideoSwap {
        var swap = VideoSwap()
        swap.show(video, then: next)
        swap.ready(video.path)
        return swap
    }

    @Test func thePreviousVideoStaysOnScreenUntilTheNextOneIsReady() {
        var swap = playing(one)
        swap.show(two, then: three)
        #expect(swap.onScreen == one)
        #expect(swap.coming == two)
        swap.ready("two")
        #expect(swap.onScreen == two)
        #expect(swap.coming == three)
    }
}

extension VideoSwapTests {
    @Test func aVideoReadyAheadOfItsTurnWaitsForItsTurn() {
        var swap = playing(one, then: two)
        swap.ready("two")
        #expect(swap.onScreen == one)
        swap.show(two, then: three)
        #expect(swap.onScreen == two)
    }
}

extension VideoSwapTests {
    @Test func thePreviousVideoStaysOnScreenThroughADownload() {
        var swap = playing(one, then: two)
        swap.ready("two")
        swap.waitForADownload()
        #expect(swap.onScreen == one)
        #expect(swap.coming == nil)
        swap.show(three, then: nil)
        #expect(swap.onScreen == one)
        swap.ready("three")
        #expect(swap.onScreen == three)
    }
}

extension VideoSwapTests {
    @Test func onlyTheVideoStoppedOnTakesTheScreenAfterSeveralQuickSteps() {
        var swap = playing(one)
        swap.show(two, then: three)
        swap.show(three, then: nil)
        swap.ready("two")
        #expect(swap.onScreen == one)
        swap.ready("three")
        #expect(swap.onScreen == three)
    }
}

extension VideoSwapTests {
    @Test func steppingBackToTheVideoOnScreenEndsTheWait() {
        var swap = playing(two)
        swap.show(three, then: nil)
        swap.show(two, then: three)
        swap.ready("three")
        #expect(swap.onScreen == two)
    }
}

extension VideoSwapTests {
    @Test func aVideoThatEndsHandsTheScreenToTheReadyNextOneAndTheRunMovesOn() {
        var swap = playing(one, then: two)
        swap.ready("two")
        let movesOn = swap.ended()
        #expect(movesOn)
        #expect(swap.onScreen == two)
    }
}

extension VideoSwapTests {
    @Test func aVideoThatEndsBeforeTheNextOneIsReadyMovesTheRunOnOnceAndStaysOnScreen() {
        var swap = playing(one, then: two)
        let movesOn = swap.ended()
        #expect(movesOn)
        #expect(swap.onScreen == one)
        swap.show(two, then: three)
        let movesOnAgain = swap.ended()
        #expect(!movesOnAgain)
        swap.ready("two")
        #expect(swap.onScreen == two)
    }
}

extension VideoSwapTests {
    @Test func aVideoThatEndsDuringADownloadDoesNotSkipTheVideoWaitedFor() {
        var swap = playing(one)
        swap.waitForADownload()
        let movesOn = swap.ended()
        #expect(!movesOn)
        #expect(swap.onScreen == one)
    }
}

extension VideoSwapTests {
    @Test func aRepeatingVideoNeverMovesOnAndPreparesNothing() {
        var swap = playing(one)
        swap.show(one, then: two, repeats: true)
        #expect(swap.coming == nil)
        let movesOn = swap.ended()
        #expect(!movesOn)
        #expect(swap.onScreen == one)
    }
}

extension VideoSwapTests {
    @Test func aRunOfOneVideoPreparesNoSecondCopyOfIt() {
        let swap = playing(one, then: one)
        #expect(swap.onScreen == one)
        #expect(swap.coming == nil)
    }
}

extension VideoSwapTests {
    @Test func aVideoSentToTrashIsNotKeptOnScreenWhileTheNextOneIsPrepared() {
        var swap = playing(one)
        swap.show(two, then: nil, keepingThePrevious: false)
        #expect(swap.onScreen == nil)
        swap.ready("two")
        #expect(swap.onScreen == two)
    }
}

extension VideoSwapTests {
    @Test func aVideoSentToTrashIsNotKeptOnScreenDuringADownload() {
        var swap = playing(one)
        swap.waitForADownload(keepingThePrevious: false)
        #expect(swap.onScreen == nil)
    }
}

extension VideoSwapTests {
    @Test func aVideoSentToTrashHandsTheScreenStraightToAReadyNextOne() {
        var swap = playing(one, then: two)
        swap.ready("two")
        swap.show(two, then: nil, keepingThePrevious: false)
        #expect(swap.onScreen == two)
    }
}

extension VideoSwapTests {
    @Test func aVideoThatWillNotPlayLeavesTheScreenAndIsLoadedAfreshWhenAskedForAgain() {
        var swap = playing(one, then: two)
        swap.lost("two")
        #expect(swap.coming == nil)
        swap.lost("one")
        #expect(swap.onScreen == nil)
        swap.show(one, then: nil)
        #expect(swap.coming == one)
    }
}

extension VideoSwapTests {
    static let zoomedIn = VideoZoom().pinched(by: 3, at: .zero, over: VideoZoomTests.upright)

    @Test func theNextVideoStartsAtFullSizeAndThePreviousOneKeepsItsZoomTillThen() {
        var swap = playing(one)
        swap.zoom = Self.zoomedIn
        swap.show(two, then: nil)
        #expect(swap.zoom == Self.zoomedIn)
        swap.ready("two")
        #expect(swap.zoom == VideoZoom())
    }
}

extension VideoSwapTests {
    @Test func aVideoThatRepeatsKeepsItsZoom() {
        var swap = playing(one)
        swap.show(one, then: nil, repeats: true)
        swap.zoom = Self.zoomedIn
        _ = swap.ended()
        swap.show(one, then: nil, repeats: true)
        #expect(swap.zoom == Self.zoomedIn)
    }
}
