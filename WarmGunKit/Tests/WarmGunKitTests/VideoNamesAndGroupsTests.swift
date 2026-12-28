import Foundation
import Testing
@testable import WarmGunKit

@Suite struct VideoNamesAndGroupsTests {
    static let folder = "items/originals/videos/2D/portrait/AI/external_site/a/"
    static let one = folder + "one.mp4", two = folder + "two.mp4", three = folder + "three.mp4"

    static func file(_ entries: [String: [String: String]]) -> Data {
        try! JSONSerialization.data(withJSONObject: entries)
    }

    static func groups(_ entries: [String: [String: String]], sidecars: [String: Sidecar] = [:],
                       videos: Set<String> = [one, two, three]) -> GroupIndex {
        GroupIndex(videos: videos, sidecars: sidecars, filed: VideoNamesAndGroups(file: file(entries)))
    }

    @Test func aVideoHasTheNameTheFileGivesItAndNoneWhereTheFileIsSilent() throws {
        let filed = try #require(VideoNamesAndGroups(file: Self.file([Self.one: ["name": "An invented name"], Self.two: [:]])))
        #expect(filed.name(of: Self.one) == "An invented name")
        #expect(filed.name(of: Self.two) == nil)
        #expect(filed.name(of: Self.three) == nil)
    }

    @Test func aFileThatIsNotOneIsNoFile() {
        #expect(VideoNamesAndGroups(file: Data("<html>".utf8)) == nil)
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

    @Test func theFilesGroupsStandInPlaceOfTheOnesTheRecordsWouldMake() {
        let alike = [Self.one: GroupIndexTests.sidecar(action: "alpha"), Self.two: GroupIndexTests.sidecar(action: "beta")]
        let index = Self.groups([Self.one: ["action_group": "x"], Self.three: ["action_group": "x"]], sidecars: alike)
        #expect(index.actionVideos(of: Self.one) == [Self.one, Self.three])
        #expect(index.actionVideos(of: Self.two) == [Self.two])
    }

    @Test func aVideoTheCatalogDoesNotHaveIsInNoGroupOfTheFiles() {
        let index = Self.groups([Self.one: ["action_group": "x"], Self.two: ["action_group": "x"]], videos: [Self.one])
        #expect(!index.canLoop(.action, from: Self.one))
    }
}
