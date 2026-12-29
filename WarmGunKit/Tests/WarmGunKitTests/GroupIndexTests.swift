import Foundation
import Testing
@testable import WarmGunKit

@Suite struct GroupIndexTests {
    static let folder = "items/originals/videos/2D/portrait/AI/external_site/a/"
    static let one = folder + "one.mp4", two = folder + "two.mp4", three = folder + "three.mp4"

    static func groups(_ entries: [String: [String: String]], sidecars: [String: Sidecar] = [:],
                       videos: Set<String> = [one, two, three]) -> GroupIndex {
        GroupIndex(videos: videos, sidecars: sidecars,
                   filed: VideoNamesAndGroups(file: VideoNamesAndGroupsTests.file(entries)))
    }

    static func recorded(_ sidecars: [String: Sidecar]) -> GroupIndex {
        GroupIndex(videos: Set(sidecars.keys), sidecars: sidecars, filed: nil)
    }

    @Test func videosWithTheSameIdInTheFileBelongTogetherWithNoRecordOfTheirOwn() {
        let index = Self.groups([Self.one: ["action_group": "x", "seed_group": "s"],
                                 Self.two: ["action_group": "x", "seed_group": "t"],
                                 Self.three: ["action_group": "y", "seed_group": "s"]])
        #expect(index.actionVideos(of: Self.two) == [Self.two, Self.one])
        #expect(index.seedVideos(of: Self.one) == [Self.one, Self.three])
        #expect(!index.canLoop(.action, from: Self.three))
        #expect(!index.canLoop(.seed, from: Self.two))
    }

    @Test func aVideoTheFileGivesNoGroupAndOneItDoesNotHoldAreEachAGroupOfOne() {
        let index = Self.groups([Self.one: ["name": "An invented name"], Self.two: [:]])
        for path in [Self.one, Self.two, Self.three] {
            #expect(index.actionVideos(of: path) == [path])
            #expect(index.seedVideos(of: path) == [path])
            #expect(!index.canLoop(.action, from: path) && !index.canLoop(.seed, from: path))
        }
    }

    @Test func videosWithRecordsAlikeAreApartUnlessTheFilePutsThemTogether() {
        let alike = Sidecar(video: ["prompt": "an invented scene", "seed": "111", "action": "alpha"])
        let sidecars = [Self.one: alike, Self.two: alike]
        #expect(Self.recorded(sidecars).actionVideos(of: Self.one) == [Self.one])
        #expect(Self.recorded(sidecars).seedVideos(of: Self.one) == [Self.one])
        let index = Self.groups([Self.one: ["action_group": "x"], Self.three: ["action_group": "x"]], sidecars: sidecars)
        #expect(index.actionVideos(of: Self.one) == [Self.one, Self.three])
        #expect(index.actionVideos(of: Self.two) == [Self.two])
    }

    @Test func aVideoThatLeftTheLibraryIsInNoGroupHoweverLongItsRecordIsKept() {
        let index = Self.groups([Self.one: ["action_group": "x"], Self.two: ["action_group": "x"]],
                                sidecars: [Self.one: Sidecar(video: nil, labels: ["Alpha"]),
                                           Self.two: Sidecar(video: nil, labels: ["Beta"])],
                                videos: [Self.one])
        #expect(index.actionVideos(of: Self.one) == [Self.one])
        #expect(!index.canLoop(.action, from: Self.one))
        #expect(index.labelNames == ["Alpha"])
    }

    @Test func theLoopControlsGroupStopsWalkTheirGroupsAndItsPlaybackStopsWalkNone() {
        let index = Self.groups([Self.one: ["action_group": "x", "seed_group": "s"],
                                 Self.two: ["action_group": "x"], Self.three: ["seed_group": "s"]])
        #expect(index.group(.action, of: Self.one) == [Self.one, Self.two])
        #expect(index.group(.seed, of: Self.one) == [Self.one, Self.three])
        #expect(index.group(.all, of: Self.one) == nil)
        #expect(index.group(.single, of: Self.one) == nil)
    }

    @Test func onlyAGroupHoldingAnotherVideoCanBeLoopedWhileAllAndOneAlwaysCan() {
        let index = Self.groups([Self.one: ["action_group": "x", "seed_group": "s"], Self.two: ["action_group": "x"]])
        #expect(index.canLoop(.action, from: Self.one))
        #expect(!index.canLoop(.seed, from: Self.one))
        #expect(index.canLoop(.all, from: Self.one))
        #expect(index.canLoop(.single, from: Self.one))
        #expect(!Self.recorded([:]).canLoop(.action, from: Self.one))
    }
}

extension GroupIndexTests {
    @Test func aRecordsFieldsDecodeFromTheRealJSONShape() throws {
        let json = Data("""
        {"video": {"action": "alpha", "type": "short", "labels": ["Alpha", "Second box"]},
         "source_image": {"model": "im1"}}
        """.utf8)
        let sidecar = try JSONDecoder().decode(Sidecar.self, from: json)
        #expect(sidecar.video?["action"] == "alpha")
        #expect(sidecar.video?["type"] == "short")
        #expect(sidecar.labels == ["Alpha", "Second box"])
        #expect(try JSONDecoder().decode(Sidecar.self, from: Data(#"{"video": {}}"#.utf8)).labels == [])
    }

    @Test func handsOutEachVideosLabelsForTheBuildToFilterOn() {
        let index = Self.recorded([Self.one: Sidecar(video: ["action": "site word"], labels: ["Alpha", "Second box"]),
                                   Self.two: Sidecar(video: ["action": "site word"])])
        #expect(index.labelsByPath == [Self.one: ["Alpha", "Second box"]])
    }

    @Test func everyLabelInTheLibraryNamesOneActionButtonInAlphabeticalOrder() {
        let index = Self.recorded([Self.one: Sidecar(video: [:], labels: ["beta", "Second box"]),
                                   Self.two: Sidecar(video: [:], labels: ["Alpha", "beta"]),
                                   Self.three: Sidecar(video: ["action": "site word"])])
        #expect(index.labelNames == ["Alpha", "beta", "Second box"])
    }

    @Test func aRecordedGeometryIsTheVideosGeometryAndAnyOtherAnswerIsNone() {
        let index = Self.recorded([Self.one: Sidecar(video: ["geometry": "landscape"]),
                                   Self.two: Sidecar(video: ["geometry": "portrait"]),
                                   Self.three: Sidecar(video: ["geometry": "square"]),
                                   Self.folder + "bare.mp4": Sidecar(video: nil)])
        #expect(index.geometriesByPath == [Self.one: .landscape, Self.two: .portrait])
    }
}

extension GroupIndexTests {
    static func looping(_ mode: LoopMode, from path: String, in index: GroupIndex) -> Session {
        Session(playlist: index.group(mode, of: path)!)
    }

    @Test func aLoopGoesOnUntouchedWhenANewCopyOfTheFileGivesItsGroupAnotherId() {
        let before = Self.groups([Self.one: ["action_group": "x"], Self.two: ["action_group": "x"], Self.three: ["action_group": "y"]])
        let after = Self.groups([Self.one: ["action_group": "z"], Self.two: ["action_group": "z"], Self.three: ["action_group": "x"]])
        var session = Self.looping(.action, from: Self.one, in: before)
        session.advance()
        #expect(session.follow(.action, in: after, leavingOut: []) == .action)
        #expect(session.playlist == [Self.one, Self.two])
        #expect(session.current == Self.two)
    }

    @Test func aLoopTakesTheGroupItsVideoOnScreenIsInOnceANewCopyPutsItWithOthers() {
        let before = Self.groups([Self.one: ["seed_group": "x"], Self.two: ["seed_group": "x"], Self.three: ["seed_group": "y"]])
        let after = Self.groups([Self.one: ["seed_group": "x"], Self.two: ["seed_group": "y"], Self.three: ["seed_group": "y"]])
        var session = Self.looping(.seed, from: Self.one, in: before)
        session.advance()
        session.setLocked(true)
        #expect(session.follow(.seed, in: after, leavingOut: []) == .seed)
        #expect(session.playlist == [Self.two, Self.three])
        #expect(session.current == Self.two)
        #expect(session.locked)
    }

    @Test func aLoopLeavesOutWhatIsInTrashAndEndsOnceItsVideoIsAlone() {
        let index = Self.groups([Self.one: ["action_group": "x"], Self.two: ["action_group": "x"], Self.three: ["action_group": "x"]])
        var session = Self.looping(.action, from: Self.one, in: index)
        #expect(session.follow(.action, in: index, leavingOut: [Self.two]) == .action)
        #expect(session.playlist == [Self.one, Self.three])
        #expect(session.follow(.action, in: index, leavingOut: [Self.two, Self.three]) == .all)
        #expect(session.current == Self.one)
    }

    @Test func noGroupIsLookedForWhileNoLoopIsGoing() {
        let index = Self.groups([Self.one: ["action_group": "x"], Self.two: ["action_group": "x"]])
        var session = Session(playlist: [Self.one, Self.three])
        #expect(session.follow(.all, in: index, leavingOut: []) == .all)
        #expect(session.follow(.single, in: index, leavingOut: []) == .single)
        #expect(session.playlist == [Self.one, Self.three])
    }
}
