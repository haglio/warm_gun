import Foundation
import Testing
@testable import WarmGunKit

@Suite struct VideoNamesAndGroupsTests {
    static let folder = "items/originals/videos/2D/portrait/AI/external_site/a/"
    static let one = folder + "one.mp4", two = folder + "two.mp4", three = folder + "three.mp4"

    static func file(_ entries: [String: [String: String]]) -> Data {
        try! JSONSerialization.data(withJSONObject: entries)
    }

    @Test func aVideoShowsTheNameTheFileGivesItAndItsFilesNameWhereTheFileIsSilentOrNotHere() throws {
        let filed = try #require(VideoNamesAndGroups(file: Self.file([Self.one: ["name": "An invented name"], Self.two: [:]])))
        #expect(VideoNamesAndGroups.nameShown(for: Self.one, from: filed) == "An invented name")
        #expect(VideoNamesAndGroups.nameShown(for: Self.two, from: filed) == "two.mp4")
        #expect(VideoNamesAndGroups.nameShown(for: Self.three, from: filed) == "three.mp4")
        #expect(VideoNamesAndGroups.nameShown(for: Self.one, from: nil) == "one.mp4")
    }

    @Test func aFileThatIsNotOneIsNoFile() {
        #expect(VideoNamesAndGroups(file: Data("<html>".utf8)) == nil)
    }
}
