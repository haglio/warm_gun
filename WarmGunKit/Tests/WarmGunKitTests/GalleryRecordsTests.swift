import Foundation
import Testing
@testable import WarmGunKit

@Suite struct GalleryRecordsTests {
    static let one = "items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mkv"

    static func file(_ json: String) -> Data { Data(json.utf8) }

    @Test func theGallerysFileIsLookedForAmongWarmGunsOwnDataAndNotAmongTheItemsRecords() {
        #expect(GalleryRecords.folder(inLibrary: "/alpha/lib") == "/alpha/lib/app_data/warm_gun")
    }

    @Test func anOriginalsRecordIsTheGalleryEntryOfItsEnhancedCopy() throws {
        let gallery = GalleryRecords(videoPaths: [Self.one])
        let records = gallery.records(in: Self.file(#"""
            {"items/enhanced/videos/2D/portrait/AI/external_site/alpha/video-one_topaz.mp4":
              {"video": {"seed": 7, "labels": ["Alpha"], "type": "excerpt"}, "favorite": true, "watch": {"weight": 2.5}}}
            """#))

        let sidecar = try JSONDecoder().decode(Sidecar.self, from: #require(records[Self.one]))
        #expect(sidecar.labels == ["Alpha"])
        #expect(sidecar.video?["type"] == "excerpt")
        #expect(sidecar.favorite)
        #expect(sidecar.watchWeight == 2.5)
    }

    static let aiFlick = "items/enhanced/loops/2D/portrait/AI/origenerator/m/loop-three_topaz.mp4"

    static let mixed = [
        one,
        aiFlick,
        "items/enhanced/loops/2D/landscape/non_AI/genaumacher/s/loop-four_topaz.mp4",
        "items/originals/videos/2D/landscape/non_AI/full/bucket/inner/scene-six.mkv",
    ]

    @Test func onlyTheAIVideosAreTheGallerysAndAFlickIsKeyedByItsOwnPath() {
        let gallery = GalleryRecords(videoPaths: Self.mixed)

        #expect(gallery.videos == [Self.one, Self.aiFlick])
        #expect(Array(gallery.records(in: Self.named([Self.aiFlick])).keys) == [Self.aiFlick])
    }

    static func named(_ keys: [String]) -> Data {
        try! JSONSerialization.data(withJSONObject: Dictionary(uniqueKeysWithValues: keys.map {
            ($0, ["video": ["action": $0]])
        }))
    }

    @Test func anAIOriginalTakesItsEnhancedCopysEntryOrElseItsOwnAndAnAIEnhancedCopyItsOwn() throws {
        let flickOriginal = "items/originals/loops/2D/portrait/AI/origenerator/m/loop-five.mp4"
        let itsEnhanced = "items/enhanced/loops/2D/portrait/AI/origenerator/m/loop-five_topaz.mp4"
        let lone = "items/enhanced/videos/2D/landscape/AI/origenerator/m/lone_topaz.mp4"
        let gallery = GalleryRecords(videoPaths: [flickOriginal, Self.one, lone])

        let entryTaken = try gallery.records(in: Self.named([flickOriginal, itsEnhanced, Self.one, lone]))
            .compactMapValues { try JSONDecoder().decode(Sidecar.self, from: $0).video?["action"] }

        #expect(entryTaken == [flickOriginal: itsEnhanced, Self.one: Self.one, lone: lone])
    }

    @Test func theSidecarsStillFetchedAreThoseOfTheVideosTheGalleryDoesNotKeep() {
        let gallery = GalleryRecords(videoPaths: Self.mixed)

        #expect(gallery.videosKeepingSidecars(of: Self.mixed) == Array(Self.mixed.suffix(2)))
    }
}
