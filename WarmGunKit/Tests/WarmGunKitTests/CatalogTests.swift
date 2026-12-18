import Foundation
import Testing
@testable import WarmGunKit

@Suite struct CatalogTests {
    static func file(_ path: String, id: Int64 = 1, size: Int64 = 2_000_000, seconds: Double? = 5.0) -> LibraryFile {
        LibraryFile(path: path, fileID: id, size: size, modified: Date(timeIntervalSince1970: 1_000),
                    duration: seconds, videoCodec: "h264", width: 752, height: 960)
    }

    static let originals = "items/originals/videos/2D"

    @Test func keepsOnlyTheOriginalFlatVideos() {
        let catalog = Catalog(files: [
            Self.file("\(Self.originals)/portrait/AI/external_site/alpha/one.mp4", id: 1),
            Self.file("\(Self.originals)/portrait/AI/external_site/alpha/two.funscript", id: 2),
            Self.file("\(Self.originals)/portrait/AI/external_site/alpha/brokenmp4", id: 3),
            Self.file("items/inbox/videos/2D/unspecified_geometry/AI/external_site/alpha/one.mp4", id: 4),
            Self.file("\(Self.originals)/landscape/AI/external_site/beta/three.MP4", id: 5),
            Self.file("items/enhanced/videos/2D/landscape/AI/external_site/beta/three_topaz.mp4", id: 6),
            Self.file("items/originals/videos/VR/a_projection/non_AI/full/x/four.mp4", id: 7),
            Self.file("\(Self.originals)/portrait/AI/origenerator/a-model/five.mp4", id: 8),
        ])
        #expect(catalog.videos.map(\.path) == ["\(Self.originals)/portrait/AI/external_site/alpha/one.mp4",
                                              "\(Self.originals)/landscape/AI/external_site/beta/three.MP4",
                                              "\(Self.originals)/portrait/AI/origenerator/a-model/five.mp4"])
        #expect(catalog.videos[1].geometry == .landscape)
        #expect(catalog.videos[1].source == "beta")
        #expect(catalog.videos[1].stem == "three")
        #expect(catalog.videos[2].source == "origenerator")
    }
}

extension CatalogTests {
    static let enhancedLoops = "items/enhanced/loops/2D"

    @Test func aGenauFlickJoinsTheCatalogUnderItsOwnSourceInTheGeometryItIsFiledIn() {
        let catalog = Catalog(files: [
            Self.file("\(Self.enhancedLoops)/landscape/AI/origenerator/m/loop-one_topaz.mp4", id: 1),
            Self.file("\(Self.enhancedLoops)/portrait/non_AI/genaumacher/s/loop-two_topaz.mp4", id: 2),
        ])
        #expect(catalog.videos.count == 2)
        #expect(catalog.videos[0].source == "genau")
        #expect(catalog.videos[0].geometry == .landscape)
        #expect(catalog.videos[0].stem == "loop-one_topaz")
        #expect(catalog.videos[1].geometry == .portrait)
    }

    @Test func aFlickPlaysItsOriginalOrItsEnhancedCopyWhenItHasNoOriginal() {
        let catalog = Catalog(files: [
            Self.file("items/originals/loops/2D/portrait/non_AI/genaumacher/s/twin.mp4", id: 2),
            Self.file("\(Self.enhancedLoops)/portrait/non_AI/genaumacher/s/twin_topaz.mp4", id: 3),
            Self.file("\(Self.enhancedLoops)/portrait/AI/origenerator/m/only-enhanced_topaz.mp4", id: 4),
            Self.file("items/enhanced/loops/VR/a_projection/AI/origenerator/m/round_topaz.mp4", id: 5),
        ])
        #expect(catalog.videos.map(\.path) == [
            "items/originals/loops/2D/portrait/non_AI/genaumacher/s/twin.mp4",
            "\(Self.enhancedLoops)/portrait/AI/origenerator/m/only-enhanced_topaz.mp4",
        ])
    }

    @Test func aGenauItemOrigeneratorMadeAndNeverSentStaysOutAndOneSentPlaysItsOriginal() {
        let originals = "items/originals/loops/2D/portrait/AI/origenerator/m"
        let catalog = Catalog(files: [
            Self.file("\(originals)/never-sent.mp4", id: 1),
            Self.file("\(originals)/sent.mp4", id: 2),
            Self.file("\(Self.enhancedLoops)/portrait/AI/origenerator/m/sent_topaz.mp4", id: 3),
        ])
        #expect(catalog.videos.map(\.path) == ["\(originals)/sent.mp4"])
    }

    @Test func whenTheEnhancedGenauFolderCouldNotBeListedOrigeneratorsGenauItemsStillPlay() {
        let original = "items/originals/loops/2D/portrait/AI/origenerator/m/maybe-sent.mp4"
        let catalog = Catalog(files: [Self.file(original)], unlisted: ["items/enhanced/loops/2D"])
        #expect(catalog.videos.map(\.path) == [original])
        #expect(Catalog(files: [Self.file(original)], unlisted: ["items/enhanced/videos/2D"]).videos.isEmpty)
    }

    @Test func aGenauItemAnythingButOrigeneratorMadePlaysItsOriginalWithNoEnhancedCopy() {
        let original = "items/originals/loops/2D/portrait/non_AI/genaumacher/s/never-enhanced.mp4"
        #expect(Catalog(files: [Self.file(original)]).videos.map(\.path) == [original])
    }
}

extension CatalogTests {
    @Test func nonAIVideosJoinTheCatalogInTheGeometryTheyAreFiledIn() {
        let catalog = Catalog(files: [
            Self.file("\(Self.originals)/portrait/non_AI/clips/alpha/tall-one.mp4"),
            Self.file("\(Self.originals)/landscape/non_AI/full/beta/deeper/scene-three.mp4"),
        ])
        #expect(catalog.videos.map(\.source) == ["non_AI", "non_AI"])
        #expect(catalog.videos.map(\.geometry) == [.portrait, .landscape])
        #expect(catalog.videos[1].stem == "scene-three")
    }

    @Test func everyVideoPlaysItsOriginalOrItsEnhancedCopyWhenItHasNoOriginal() {
        let enhanced = "items/enhanced/videos/2D/landscape"
        let catalog = Catalog(files: [
            Self.file("\(Self.originals)/landscape/non_AI/full/alpha/scene-one.mp4"),
            Self.file("\(enhanced)/non_AI/full/alpha/scene-one_apo8_iris2.mp4"),
            Self.file("\(enhanced)/non_AI/clips/alpha/only-enhanced_iris2.mp4"),
            Self.file("\(Self.originals)/landscape/AI/external_site/beta/three.mp4"),
            Self.file("\(enhanced)/AI/external_site/beta/three_topaz.mp4"),
            Self.file("\(enhanced)/AI/external_site/beta/orphan_topaz.mp4"),
        ])
        #expect(catalog.videos.map(\.path) == ["\(Self.originals)/landscape/non_AI/full/alpha/scene-one.mp4",
                                              "\(enhanced)/non_AI/clips/alpha/only-enhanced_iris2.mp4",
                                              "\(Self.originals)/landscape/AI/external_site/beta/three.mp4",
                                              "\(enhanced)/AI/external_site/beta/orphan_topaz.mp4"])
    }

    @Test func anOriginalWhoseOwnNameEndsInAProcessingSuffixStillHidesItsEnhancedCopy() {
        let catalog = Catalog(files: [
            Self.file("\(Self.originals)/landscape/AI/external_site/beta/four_apo8_gcg5.mp4"),
            Self.file("items/enhanced/videos/2D/landscape/AI/external_site/beta/four_apo8_gcg5_topaz.mp4"),
        ])
        #expect(catalog.videos.map(\.path) == ["\(Self.originals)/landscape/AI/external_site/beta/four_apo8_gcg5.mp4"])
    }
}

extension CatalogTests {
    @Test func aListingJoinsTheCatalogNamespaceUnderItsPrefix() {
        let file = LibraryFile(path: "loop-one.mp4", fileID: 3, size: 9, modified: Date(timeIntervalSince1970: 5),
                               duration: 2.0, videoCodec: "h264", width: 10, height: 20)
        let prefixed = file.prefixed("items/enhanced/loops/2D/")
        #expect(prefixed.path == "items/enhanced/loops/2D/loop-one.mp4")
        #expect(prefixed.fileID == 3)
        #expect(prefixed.modified == Date(timeIntervalSince1970: 5))
    }
}

extension CatalogTests {
    @Test func aVideoOverTwentyFiveMegabytesStreamsAndOneAtItIsFetchedWhole() {
        let videos = Catalog(files: [
            Self.file("\(Self.originals)/portrait/AI/external_site/alpha/at.mp4", id: 1, size: 25_000_000),
            Self.file("\(Self.originals)/portrait/AI/external_site/alpha/over.mp4", id: 2, size: 25_000_001),
        ]).videos
        #expect(videos.map(\.streams) == [false, true])
    }
}

extension CatalogTests {
    @Test func eachGeometryHasTheWordTheScreenSays() {
        #expect(VideoGeometry.portrait.label == "Portrait")
        #expect(VideoGeometry.landscape.label == "Landscape")
    }
}

extension CatalogTests {
    @Test func theWordsForWhatPlaysNamePortraitBeforeLandscapeAndNothingWhenNeitherIsLit() {
        #expect(VideoGeometry.wordsForWhatPlays([.portrait]) == "Portrait")
        #expect(VideoGeometry.wordsForWhatPlays([.landscape]) == "Landscape")
        #expect(VideoGeometry.wordsForWhatPlays([.landscape, .portrait]) == "Portrait and Landscape")
        #expect(VideoGeometry.wordsForWhatPlays([]) == nil)
    }
}

extension CatalogTests {
    @Test func aCatalogSavedBeforeTheGeometryWordStillLoads() throws {
        let catalog = Catalog(files: [Self.file("\(Self.originals)/landscape/AI/external_site/beta/three.mp4")])
        let saved = String(decoding: try JSONEncoder().encode(catalog), as: UTF8.self)
        let older = Data(saved.replacingOccurrences(of: "\"geometry\"", with: "\"orientation\"").utf8)
        #expect(saved.contains("\"geometry\""))
        #expect(try JSONDecoder().decode(Catalog.self, from: older) == catalog)
    }
}
