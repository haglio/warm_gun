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
