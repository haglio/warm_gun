import Foundation
import Testing
@testable import WarmGunKit

@Suite struct SavedStateTests {
    static let folder = "items/originals/videos/2D/portrait/AI/external_site/a/"
    static let one = folder + "one.mp4", two = folder + "two.mp4", three = folder + "three.mp4"

    static func reread(_ state: SavedState) throws -> SavedState {
        try JSONDecoder().decode(SavedState.self, from: JSONEncoder().encode(state))
    }

    @Test func aRelaunchHasTheFavoritesTheTrashAndTheRunAsTheyWereSaved() throws {
        var session = Session(playlist: [Self.one, Self.two, Self.three], index: 2)
        session.setLocked(true)
        let saved = try Self.reread(SavedState(favorites: Favorites(held: ["a/one"]), trash: [Self.two], session: session))
        #expect(saved.favorites == Favorites(held: ["a/one"]))
        #expect(saved.trash == [Self.two])
        #expect(saved.session(keeping: [Self.one, Self.two, Self.three]) == session)
        #expect(saved.session(keeping: [Self.one, Self.three]).playlist == [Self.one, Self.three])
    }

    @Test func aStateSavedBeforeTheTrashAndTheLockWereKeptStillLoads() throws {
        let old = Data(#"{"favorites": {"stems": ["a/one"]}, "playlist": ["\#(Self.one)", "\#(Self.two)"], "index": 1}"#.utf8)
        let saved = try JSONDecoder().decode(SavedState.self, from: old)
        #expect(saved.favorites.held == ["a/one"])
        #expect(saved.trash.isEmpty)
        #expect(saved.session(keeping: [Self.one, Self.two]).current == Self.two)
        #expect(!saved.session(keeping: [Self.one, Self.two]).locked)
    }
}
