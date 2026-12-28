import Foundation
import Testing
@testable import WarmGunKit

@Suite struct ArrivalsTests {
    static func catalog(_ names: String...) -> Catalog {
        Catalog(files: names.map {
            PlaylistTests.file("items/originals/videos/2D/portrait/AI/external_site/alpha/\($0).mp4")
        })
    }

    static func waiting(from known: Catalog?, to fresh: Catalog) -> Arrivals {
        var arrivals = Arrivals()
        arrivals.look(from: known, to: fresh)
        return arrivals
    }

    @Test func whatTheLastCatalogDidNotHaveHasArrived() {
        var arrivals = Self.waiting(from: Self.catalog("one", "gone"), to: Self.catalog("one", "two", "three"))
        #expect(arrivals.take(latest: true, looping: .all).map(\.stem) == ["two", "three"])
        #expect(arrivals.take(latest: true, looping: .all).isEmpty)
    }

    @Test func aFirstCatalogBringsNoArrivals() {
        #expect(Self.waiting(from: nil, to: Self.catalog("one", "two")).waiting.isEmpty)
    }

    @Test func outsideLatestTheyAreLetGo() {
        var arrivals = Self.waiting(from: Self.catalog("one"), to: Self.catalog("one", "two"))
        #expect(arrivals.take(latest: false, looping: .all).isEmpty)
        #expect(arrivals.take(latest: true, looping: .all).isEmpty)
    }

    @Test(arguments: [LoopMode.action, .seed])
    func anActionOrSeedLoopKeepsThemWaitingUntilItIsOver(mode: LoopMode) {
        var arrivals = Self.waiting(from: Self.catalog("one"), to: Self.catalog("one", "two"))
        #expect(arrivals.take(latest: true, looping: mode).isEmpty)
        #expect(arrivals.take(latest: true, looping: .all).map(\.stem) == ["two"])
    }

    @Test func oneThatLeavesAgainBeforeItsTurnIsNotPlayedAndTheRestStillWait() {
        var arrivals = Self.waiting(from: Self.catalog("one"), to: Self.catalog("one", "two", "three"))
        arrivals.look(from: Self.catalog("one", "two", "three"), to: Self.catalog("one", "three", "four"))
        #expect(arrivals.waiting.map(\.stem) == ["three", "four"])
    }
}
