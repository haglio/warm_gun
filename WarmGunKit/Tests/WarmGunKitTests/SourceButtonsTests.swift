import Foundation
import Testing
@testable import WarmGunKit

@Suite struct SourceButtonsTests {
    static let aiVideo = "items/originals/videos/2D/landscape/AI/external_site/alpha/video-one.mp4"
    static let nonAIVideo = "items/originals/videos/2D/landscape/non_AI/full/beta/scene-two.mp4"
    static let aiFlick = "items/enhanced/loops/2D/landscape/AI/origenerator/m/loop-three.mp4"
    static let nonAIFlick = "items/enhanced/loops/2D/landscape/non_AI/genaumacher/s/loop-four.mp4"

    static func catalog() -> Catalog {
        Catalog(files: [aiVideo, nonAIVideo, aiFlick, nonAIFlick].map {
            LibraryFile(path: $0, fileID: 1, size: 2_000_000, modified: Date(timeIntervalSince1970: 0),
                        duration: 5, videoCodec: "h264", width: 1920, height: 1080)
        })
    }

    static func built(_ options: Filters) -> Set<String> {
        var rng = PlaylistSeededRNG(seed: 3)
        return Set(PlaylistBuilder.build(catalog: catalog(), options: options, favoriteKeys: [],
                                         trash: [], weights: WatchWeights(), rng: &rng))
    }

    @Test func theVideosAndFlicksButtonsEachTakeTheirOwnInAndOut() {
        var options = Filters(geometries: [.landscape])
        #expect(Self.built(options) == [Self.aiVideo, Self.nonAIVideo])
        options.flicks = true
        #expect(Self.built(options) == [Self.aiVideo, Self.nonAIVideo, Self.aiFlick, Self.nonAIFlick])
        options.videos = false
        #expect(Self.built(options) == [Self.aiFlick, Self.nonAIFlick])
        options.flicks = false
        #expect(Self.built(options).isEmpty)
    }

    @Test func filtersSavedWhileOnlyOneCouldBeOnOpenOnThatOneAlone() throws {
        let onFlicks = try JSONDecoder().decode(Filters.self, from: Data(#"{"flicks":true}"#.utf8))
        #expect(onFlicks.flicks && !onFlicks.videos)
        let onVideos = try JSONDecoder().decode(Filters.self, from: Data(#"{"flicks":false}"#.utf8))
        #expect(onVideos.videos && !onVideos.flicks)
    }

    @Test func theAIAndNonAIButtonsNarrowVideosAndFlicksAlike() {
        var options = Filters(geometries: [.landscape])
        options.nonAI = false
        #expect(Self.built(options) == [Self.aiVideo])
        options.flicks = true
        options.videos = false
        #expect(Self.built(options) == [Self.aiFlick])
        options.nonAI = true
        options.ai = false
        #expect(Self.built(options) == [Self.nonAIFlick])
        options.flicks = false
        options.videos = true
        #expect(Self.built(options) == [Self.nonAIVideo])
    }

    @Test func clipsAndFullNarrowOnlyTheNonAIVideos() {
        var options = Filters(geometries: [.landscape])
        options.setIncluded(VideoType.clips, false)
        #expect(Self.built(options) == [Self.aiVideo, Self.nonAIVideo])
        options.setIncluded(VideoType.clips, true)
        options.setIncluded([.fullLength], false)
        #expect(Self.built(options) == [Self.aiVideo])
    }

    @Test func filtersSavedWhenGenauWasATypeOpenOnFlicksOnlyIfGenauAloneWasOn() throws {
        let genauAlone = try JSONDecoder().decode(Filters.self, from: Data(#"{"types":["genau_flick"]}"#.utf8))
        #expect(genauAlone.flicks && !genauAlone.videos)
        #expect(genauAlone.types == [.excerpt, .short, .fullLength])

        let mixed = try JSONDecoder().decode(Filters.self,
                                             from: Data(#"{"types":["genau_flick","full_length"]}"#.utf8))
        #expect(!mixed.flicks)
        #expect(mixed.types == [.fullLength])
    }
}

extension SourceButtonsTests {
    @Test func theOverlayGivesTheButtonForGenausVideosItsWordAndTheFamilysDefaultStandsWithoutOne() throws {
        let named = try JSONDecoder().decode(ContentOverlay.self, from: Data(
            #"{"lanes": [], "genau_flick_words": {"one": "loop", "many": "loops"}}"#.utf8))
        #expect(named.flickWords == ContentOverlay.FlickWords(one: "loop", many: "loops"))
        #expect(ContentOverlay.empty.flickWords == ContentOverlay.FlickWords(one: "flick", many: "flicks"))
    }
}
