import Foundation
import Testing
@testable import WarmGunKit

@Suite struct DownloadQueueTests {
    static let start = Date(timeIntervalSince1970: 1_000)

    static func queue(wanting order: [String]) -> DownloadQueue {
        var queue = DownloadQueue(atOnce: 3, cooldown: 8)
        _ = queue.want(order)
        return queue
    }

    @Test func theNearestAreFetchedFirstThreeAtATimeAndNoneAlreadyHere() {
        var queue = Self.queue(wanting: ["a", "b", "c", "d", "e"])
        #expect(queue.start(having: ["b"], at: Self.start).map(\.path) == ["a", "c", "d"])
        #expect(queue.start(having: ["b"], at: Self.start).isEmpty)
    }

    @Test func aFetchThatEndsMakesRoomForTheNext() {
        var queue = Self.queue(wanting: ["a", "b", "c", "d"])
        let running = queue.start(having: [], at: Self.start)
        queue.fetched(running[1])
        #expect(queue.start(having: ["b"], at: Self.start).map(\.path) == ["d"])
    }

    @Test func theLastDownloadToBeRefusedIsTriedAgainOnceItHasCooled() {
        var queue = Self.queue(wanting: ["a"])
        let only = queue.start(having: [], at: Self.start)[0]
        #expect(queue.refused(only, at: Self.start) == 1)

        #expect(queue.start(having: [], at: Self.start).isEmpty)
        #expect(queue.untilNextRetry(having: [], at: Self.start) == 8)
        #expect(queue.untilNextRetry(having: [], at: Self.start + 3) == 5)
        #expect(queue.start(having: [], at: Self.start + 8).map(\.path) == ["a"])
    }

    @Test func aRefusedDownloadIsWaitedForWhileAnotherIsStillRunning() {
        var queue = Self.queue(wanting: ["a", "b"])
        let running = queue.start(having: [], at: Self.start)
        _ = queue.refused(running[0], at: Self.start)
        #expect(queue.untilNextRetry(having: [], at: Self.start) == 8)
    }

    @Test func nothingIsWaitedForWhenAllIsHereOrNoRoomIsLeft() {
        var here = Self.queue(wanting: ["a"])
        let only = here.start(having: [], at: Self.start)[0]
        here.fetched(only)
        #expect(here.untilNextRetry(having: ["a"], at: Self.start) == nil)

        var full = Self.queue(wanting: ["a", "b", "c", "d"])
        let running = full.start(having: [], at: Self.start)
        _ = full.refused(running[0], at: Self.start)
        _ = full.start(having: [], at: Self.start)
        #expect(full.untilNextRetry(having: [], at: Self.start) == nil)
    }

    @Test func refusalsAreCountedInARowAndAFetchStartsTheCountAgain() {
        var queue = Self.queue(wanting: ["a"])
        var now = Self.start
        for count in 1...2 {
            #expect(queue.refused(queue.start(having: [], at: now)[0], at: now) == count)
            now += 8
        }
        queue.fetched(queue.start(having: [], at: now)[0])
        #expect(queue.refused(queue.start(having: [], at: now)[0], at: now) == 1)
    }

    @Test func aDownloadNoLongerWantedIsDroppedAndItsEndCountsForNothing() {
        var queue = Self.queue(wanting: ["a", "b"])
        let dropped = queue.start(having: [], at: Self.start)[0]
        #expect(queue.want(["b"]) == [dropped])

        _ = queue.want(["a", "b"])
        let again = queue.start(having: [], at: Self.start)
        #expect(again.map(\.path) == ["a"])
        #expect(queue.refused(dropped, at: Self.start) == nil)
        #expect(queue.refused(again[0], at: Self.start) == 1)
    }
}
