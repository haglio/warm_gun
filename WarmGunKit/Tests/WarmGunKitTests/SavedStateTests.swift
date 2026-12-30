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
        let saved = try Self.reread(SavedState(favorites: Favorites(held: ["a/one"]), trash: Trash([Self.two]), session: session, looping: .all))
        #expect(saved.favorites == Favorites(held: ["a/one"]))
        #expect(saved.trash == Trash([Self.two]))
        #expect(saved.session(keeping: [Self.one, Self.two, Self.three]) == session)
        #expect(saved.session(keeping: [Self.one, Self.three]).playlist == [Self.one, Self.three])
    }

    @Test func aStateSavedBeforeTheTrashAndTheLockWereKeptStillLoads() throws {
        let old = Data(#"{"favorites": {"stems": ["a/one"]}, "playlist": ["\#(Self.one)", "\#(Self.two)"], "index": 1}"#.utf8)
        let saved = try JSONDecoder().decode(SavedState.self, from: old)
        #expect(saved.favorites.held == ["a/one"])
        #expect(saved.trash == Trash())
        #expect(saved.session(keeping: [Self.one, Self.two]).current == Self.two)
        #expect(!saved.session(keeping: [Self.one, Self.two]).locked)
        #expect(saved.loopMode(orElse: .single) == .single)
    }

    @Test func aRelaunchStillKnowsTheVideoWhoseMoveToTrashWasNotMadeYet() throws {
        let trash = Trash([Self.one, Self.two], justSent: Self.two)
        let saved = try Self.reread(SavedState(favorites: Favorites(), trash: trash, session: Session(playlist: []), looping: .all))
        #expect(saved.trash == trash)
    }

    static func relaunched(_ session: Session, looping mode: LoopMode, known: Set<String>,
                           in groups: GroupIndex) throws -> (Session, LoopMode) {
        let saved = try reread(SavedState(favorites: Favorites(), trash: Trash(), session: session, looping: mode))
        var restored = saved.session(keeping: known)
        let loop = restored.follow(saved.loopMode(orElse: .all), in: groups, leavingOut: [])
        return (restored, loop)
    }

    @Test(arguments: [LoopMode.action, .seed]) func aRelaunchDuringALoopIsStillInItWithItsGroupAsTheFileNowHasIt(mode: LoopMode) throws {
        let field = "\(mode.rawValue)_group"
        let groups = GroupIndexTests.groups([Self.one: [field: "new"], Self.two: [field: "new"], Self.three: [field: "new"]],
                                            videos: [Self.one, Self.two, Self.three])
        let (session, loop) = try Self.relaunched(Session(playlist: [Self.one, Self.two], index: 1), looping: mode,
                                                  known: [Self.one, Self.two, Self.three], in: groups)
        #expect(loop == mode)
        #expect(session.current == Self.two)
        #expect(Set(session.playlist) == [Self.one, Self.two, Self.three])
    }

    @Test func aRelaunchDuringALoopWhoseOtherVideosLeftTheLibraryIsBackToAll() throws {
        let groups = GroupIndexTests.groups([Self.one: ["action_group": "x"], Self.two: ["action_group": "x"]], videos: [Self.one])
        let (session, loop) = try Self.relaunched(Session(playlist: [Self.one, Self.two]), looping: .action,
                                                  known: [Self.one], in: groups)
        #expect(loop == .all)
        #expect(session.playlist == [Self.one])
    }

    @Test func onlyAGroupsLoopIsSavedWithTheRunAndNothingOfWhichGroupItWas() throws {
        func kept(_ mode: LoopMode) throws -> [String: Any] {
            let state = SavedState(favorites: Favorites(), trash: Trash(), session: Session(playlist: [Self.one]), looping: mode)
            return try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
        }
        #expect(try kept(.action)["loop"] as? String == "action")
        #expect(try Set(kept(.action).keys) == ["favorites", "trash", "playlist", "index", "locked", "loop"])
        #expect(try kept(.single)["loop"] == nil)
        #expect(try kept(.all)["loop"] == nil)
    }

    @Test func aLoopThisVersionDoesNotKnowLosesNothingElseOfTheState() throws {
        let odd = Data(#"{"favorites": {"stems": ["a/one"]}, "playlist": [], "index": 0, "loop": "invented"}"#.utf8)
        let saved = try JSONDecoder().decode(SavedState.self, from: odd)
        #expect(saved.favorites.held == ["a/one"])
        #expect(saved.loopMode(orElse: .all) == .all)
    }
}
