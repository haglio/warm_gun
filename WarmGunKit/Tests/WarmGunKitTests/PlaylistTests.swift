import Foundation
import Testing
@testable import WarmGunKit

@Suite struct PlaylistTests {
    static func file(_ path: String, size: Int64 = 2_000_000,
                     seconds: Double? = 5.0, modifiedAt: Double = 1_000) -> LibraryFile {
        LibraryFile(path: path, fileID: 1, size: size, modified: Date(timeIntervalSince1970: modifiedAt),
                    duration: seconds, videoCodec: "h264", width: 752, height: 960)
    }

    @Test func anEmptyCatalogBuildsAnEmptyPlaylist() {
        var rng = PlaylistSeededRNG(seed: 1)

        let playlist = PlaylistBuilder.build(catalog: Catalog(files: []), options: Filters(),
                                             favoriteKeys: [], trash: [], weights: WatchWeights(), rng: &rng)

        #expect(playlist.isEmpty)
    }
}

extension PlaylistTests {
    @Test func onlyTheChosenGeometryEverPlays() {
        var rng = PlaylistSeededRNG(seed: 1)
        let catalog = Catalog(files: [
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4"),
            Self.file("items/originals/videos/2D/landscape/AI/external_site/beta/video-two.mp4"),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/gamma/video-three.mp4"),
        ])

        let portrait = PlaylistBuilder.build(catalog: catalog, options: Filters(geometries: [.portrait]),
                                             favoriteKeys: [], trash: [], weights: WatchWeights(), rng: &rng)
        let landscape = PlaylistBuilder.build(catalog: catalog, options: Filters(geometries: [.landscape]),
                                              favoriteKeys: [], trash: [], weights: WatchWeights(), rng: &rng)

        #expect(portrait.sorted() == ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4", "items/originals/videos/2D/portrait/AI/external_site/gamma/video-three.mp4"])
        #expect(landscape == ["items/originals/videos/2D/landscape/AI/external_site/beta/video-two.mp4"])
    }

    @Test func withPortraitAndLandscapeBothLitBothGeometriesPlay() {
        var rng = PlaylistSeededRNG(seed: 1)
        let catalog = Catalog(files: [
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4"),
            Self.file("items/originals/videos/2D/landscape/AI/external_site/beta/video-two.mp4"),
        ])

        let both = PlaylistBuilder.build(catalog: catalog, options: Filters(geometries: [.portrait, .landscape]),
                                         favoriteKeys: [], trash: [], weights: WatchWeights(), rng: &rng)

        #expect(both.sorted() == ["items/originals/videos/2D/landscape/AI/external_site/beta/video-two.mp4",
                                 "items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4"])
    }
}

extension PlaylistTests {
    @Test func aVideoMarkedTrashNeverComesBack() {
        var rng = PlaylistSeededRNG(seed: 2)
        let catalog = Catalog(files: [
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4"),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4"),
        ])

        let playlist = PlaylistBuilder.build(catalog: catalog, options: Filters(), favoriteKeys: [],
                                             trash: ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4"],
                                             weights: WatchWeights(), rng: &rng)

        #expect(playlist == ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4"])
    }
}

extension PlaylistTests {
    @Test func aVideoOverTheSizeCapIsLeftOutAndOneExactlyAtItPlays() {
        var rng = PlaylistSeededRNG(seed: 3)
        let catalog = Catalog(files: [
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4", size: 2_000_000),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4", size: 25_000_001),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-three.mp4", size: 25_000_000),
        ])

        let playlist = PlaylistBuilder.build(catalog: catalog, options: Filters(), favoriteKeys: [],
                                             trash: [], weights: WatchWeights(), rng: &rng)

        #expect(playlist.sorted() == ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4", "items/originals/videos/2D/portrait/AI/external_site/alpha/video-three.mp4"])
    }
}

extension PlaylistTests {
    @Test func fModeShowsOnlyTheFavoritesAndKnowsThemByStem() {
        var rng = PlaylistSeededRNG(seed: 4)
        let catalog = Catalog(files: [
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4"),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/beta/video-two.mp4"),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/gamma/video-three.mp4"),
        ])

        let playlist = PlaylistBuilder.build(catalog: catalog, options: Filters(favoritesOnly: true),
                                             favoriteKeys: ["video-two", "video-absent"], trash: [],
                                             weights: WatchWeights(), rng: &rng)

        #expect(playlist == ["items/originals/videos/2D/portrait/AI/external_site/beta/video-two.mp4"])
    }
}

extension PlaylistTests {
}

extension PlaylistTests {
    @Test func latestIsNewestFirstTiedOnPathAndCarriesNoWeighting() {
        var rng = PlaylistSeededRNG(seed: 6)
        let catalog = Catalog(files: [
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-old.mp4", modifiedAt: 1_000),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/gamma/video-tied-b.mp4", modifiedAt: 2_000),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/beta/video-tied-a.mp4", modifiedAt: 2_000),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-new.mp4", modifiedAt: 3_000),
        ])
        let weights = WatchWeights(sidecars: ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-new.mp4":
            Sidecar(video: nil, sourceImage: nil, watch: Sidecar.Watch(weight: 0.125))])

        let playlist = PlaylistBuilder.build(catalog: catalog, options: Filters(latest: true),
                                             favoriteKeys: [], trash: [], weights: weights, rng: &rng)

        #expect(playlist == [
            "items/originals/videos/2D/portrait/AI/external_site/alpha/video-new.mp4",
            "items/originals/videos/2D/portrait/AI/external_site/beta/video-tied-a.mp4",
            "items/originals/videos/2D/portrait/AI/external_site/gamma/video-tied-b.mp4",
            "items/originals/videos/2D/portrait/AI/external_site/alpha/video-old.mp4",
        ])
    }
}

extension PlaylistTests {
    @Test func shuffleLeavesAChronicallySkippedVideoOutOfMostBuilds() {
        var rng = PlaylistSeededRNG(seed: 8)
        let catalog = Catalog(files: [
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4"),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4"),
        ])
        let weights = WatchWeights(sidecars: ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4":
            Sidecar(video: nil, sourceImage: nil, watch: Sidecar.Watch(weight: 0.125))])

        let builds = (0..<200).map { _ in
            PlaylistBuilder.build(catalog: catalog, options: Filters(), favoriteKeys: [],
                                  trash: [], weights: weights, rng: &rng)
        }

        #expect(builds.allSatisfy { $0.contains("items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4") })
        let skipped = builds.filter { $0.contains("items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4") }.count
        #expect(skipped > 5 && skipped < 60)
    }
}

extension PlaylistTests {
    @Test func oneSeedAlwaysBuildsTheSamePlaylistAndAnotherSeedDoesNot() {
        let catalog = Catalog(files: (0..<24).map { Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-\($0).mp4") })
        func build(seed: UInt64) -> [String] {
            var rng = PlaylistSeededRNG(seed: seed)
            return PlaylistBuilder.build(catalog: catalog, options: Filters(), favoriteKeys: [],
                                         trash: [], weights: WatchWeights(), rng: &rng)
        }

        #expect(build(seed: 11) == build(seed: 11))
        #expect(build(seed: 11) != build(seed: 12))
        #expect(build(seed: 11).sorted() == catalog.videos.map(\.path).sorted())
        #expect(build(seed: 11) != catalog.videos.map(\.path))
    }
}

extension PlaylistTests {
    @Test func theFiltersCompose() {
        var rng = PlaylistSeededRNG(seed: 9)
        let catalog = Catalog(files: [
            Self.file("items/originals/videos/2D/landscape/AI/external_site/alpha/video-one.mp4"),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4"),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/beta/video-three.mp4", size: 30_000_000),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/beta/video-four.mp4"),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/gamma/video-five.mp4", seconds: 30.0),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/gamma/video-six.mp4", seconds: 6.0),
        ])
        let favorites: Set<String> = ["video-one", "video-two", "video-three", "video-five", "video-six"]
        var options = Filters(geometries: [.portrait], favoritesOnly: true)

        let strict = PlaylistBuilder.build(catalog: catalog, options: options, favoriteKeys: favorites,
                                           trash: ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4"],
                                           weights: WatchWeights(), rng: &rng)
        #expect(strict.sorted() == ["items/originals/videos/2D/portrait/AI/external_site/gamma/video-five.mp4", "items/originals/videos/2D/portrait/AI/external_site/gamma/video-six.mp4"])

        options.favoritesOnly = false
        let relaxed = PlaylistBuilder.build(catalog: catalog, options: options, favoriteKeys: favorites,
                                            trash: ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-two.mp4"],
                                            weights: WatchWeights(), rng: &rng)
        #expect(relaxed.sorted() == ["items/originals/videos/2D/portrait/AI/external_site/beta/video-four.mp4", "items/originals/videos/2D/portrait/AI/external_site/gamma/video-five.mp4",
                                     "items/originals/videos/2D/portrait/AI/external_site/gamma/video-six.mp4"])
    }
}

extension PlaylistTests {
    @Test func aLovedVideoOpensTheRunFarMoreOftenThanANeutralOne() {
        var rng = PlaylistSeededRNG(seed: 10)
        let catalog = Catalog(files: [
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-plain.mp4"),
            Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-loved.mp4"),
        ])
        let weights = WatchWeights(sidecars: ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-loved.mp4":
            Sidecar(video: nil, sourceImage: nil, watch: Sidecar.Watch(weight: 8.0))])

        let lovedFirst = (0..<200).filter { _ in
            PlaylistBuilder.build(catalog: catalog, options: Filters(), favoriteKeys: [],
                                  trash: [], weights: weights, rng: &rng).first == "items/originals/videos/2D/portrait/AI/external_site/alpha/video-loved.mp4"
        }.count

        #expect(lovedFirst > 150)
    }
}

extension PlaylistTests {
    @Test func theFiltersSurviveAJSONRoundTrip() throws {
        let options = Filters(geometries: [.portrait, .landscape], videos: false, flicks: true, ai: false, favoritesOnly: true, types: [.short], latest: true,
                                    maxBytes: 12_000_000)

        let data = try JSONEncoder().encode(options)

        #expect(try JSONDecoder().decode(Filters.self, from: data) == options)
    }
}

extension PlaylistTests {
    @Test func persistedFiltersFromBeforeANewSwitchStillDecode() throws {
        let old = Data(#"{"orientation":"landscape","favoritesOnly":true}"#.utf8)
        let options = try JSONDecoder().decode(Filters.self, from: old)
        #expect(options.geometries == [.landscape])
        #expect(options.favoritesOnly)
        #expect(options.maxBytes == 25_000_000)
    }

    @Test func filtersSavedBeforeTheGeometryWordStillDecode() throws {
        let old = Data(#"{"shapes":["portrait","landscape"]}"#.utf8)
        let options = try JSONDecoder().decode(Filters.self, from: old)
        #expect(options.geometries == [.portrait, .landscape])
        #expect(String(decoding: try JSONEncoder().encode(options), as: UTF8.self).contains("\"geometries\""))
    }
}

extension PlaylistTests {
    @Test func theSizeCeilingIsAnOptionNotAConstant() {
        var rng = PlaylistSeededRNG(seed: 9)
        let catalog = Catalog(files: [
            PlaylistTests.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-small.mp4", size: 5_000_000, seconds: 8),
            PlaylistTests.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-large.mp4", size: 20_000_000, seconds: 12),
        ])

        var sized = Filters()
        sized.maxBytes = 10_000_000
        #expect(PlaylistBuilder.build(catalog: catalog, options: sized, favoriteKeys: [],
                                      trash: [], weights: WatchWeights(), rng: &rng)
                == ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-small.mp4"])
    }
}

extension PlaylistTests {
    @Test func aFlickFolderMakesAFlickAndAVideoWithNothingRecordedIsFullWhateverItsLength() {
        let genau = PlaylistTests.file("items/enhanced/loops/2D/portrait/AI/origenerator/m/video-a.mp4", seconds: 4)
        let short = PlaylistTests.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-b.mp4", seconds: 4)
        let videos = Catalog(files: [genau, short]).videos
        #expect(VideoType.classify(videos[0]) == .genauFlick)
        #expect(VideoType.classify(videos[1]) == .fullLength)
    }

    @Test func theTypeTheDesktopRecordedOutranksEveryGuessHere() {
        let long = Catalog(files: [Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-c.mp4", seconds: 40)]).videos[0]
        let inGenauLane = Catalog(files: [Self.file("items/enhanced/loops/2D/portrait/AI/origenerator/m/video-a.mp4", seconds: 4)]).videos[0]

        #expect(VideoType.classify(long, recorded: "short") == .short)
        #expect(VideoType.classify(long, recorded: "excerpt") == .excerpt)
        #expect(VideoType.classify(inGenauLane, recorded: "full_length") == .fullLength)
        #expect(VideoType.classify(long, recorded: "medium_length") == .fullLength)
    }

    @Test func theTypeButtonsNarrowTheRecordedTypesToo() {
        var rng = PlaylistSeededRNG(seed: 31)
        let catalog = Catalog(files: [
            Self.nonAI("items/originals/videos/2D/landscape/non_AI/full/alpha/scene-a.mp4"),
            Self.nonAI("items/originals/videos/2D/landscape/non_AI/full/alpha/scene-b.mp4"),
        ])
        var options = Filters(geometries: [.landscape])
        options.types = [.excerpt]

        let built = PlaylistBuilder.build(catalog: catalog, options: options, favoriteKeys: [],
                                          trash: [], weights: WatchWeights(),
                                          recordedTypes: ["items/originals/videos/2D/landscape/non_AI/full/alpha/scene-a.mp4": "excerpt"],
                                          rng: &rng)

        #expect(built == ["items/originals/videos/2D/landscape/non_AI/full/alpha/scene-a.mp4"])
    }


    @Test func aPersistedShortsOnlyFiltersMigrateToTheTypes() throws {
        let old = Data(#"{"orientation":"portrait","shortsOnly":true}"#.utf8)
        #expect(try JSONDecoder().decode(Filters.self, from: old).types == [.short])
        let plain = Data(#"{"orientation":"portrait"}"#.utf8)
        #expect(try JSONDecoder().decode(Filters.self, from: plain).types == VideoType.lengths)
    }
}

extension PlaylistTests {
    @Test func genauLoopsFollowTheGeometryFilter() {
        var rng = PlaylistSeededRNG(seed: 11)
        let genau = LibraryFile(path: "items/enhanced/loops/2D/landscape/AI/origenerator/m/loop-one.mp4", fileID: 9, size: 2_000_000,
                                modified: Date(timeIntervalSince1970: 0), duration: nil,
                                videoCodec: nil, width: 1920, height: 1080)
        let catalog = Catalog(files: [
            genau,
            PlaylistTests.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-small.mp4", size: 2_000_000, seconds: nil),
        ])
        var options = Filters(geometries: [.landscape], videos: false, flicks: true)
        #expect(PlaylistBuilder.build(catalog: catalog, options: options, favoriteKeys: [],
                                      trash: [], weights: WatchWeights(), rng: &rng)
                == ["items/enhanced/loops/2D/landscape/AI/origenerator/m/loop-one.mp4"])
        options.geometries = [.portrait]
        #expect(PlaylistBuilder.build(catalog: catalog, options: options, favoriteKeys: [],
                                      trash: [], weights: WatchWeights(), rng: &rng).isEmpty)
        options.flicks = false
        options.videos = true
        #expect(PlaylistBuilder.build(catalog: catalog, options: options, favoriteKeys: [],
                                      trash: [], weights: WatchWeights(), rng: &rng)
                == ["items/originals/videos/2D/portrait/AI/external_site/alpha/video-small.mp4"])
    }
}

extension PlaylistTests {
    private static func nonAI(_ path: String, size: Int64 = 300_000_000,
                              width: Int? = 1920, height: Int? = 1080) -> LibraryFile {
        LibraryFile(path: path, fileID: 7, size: size, modified: Date(timeIntervalSince1970: 0),
                    duration: nil, videoCodec: nil, width: width, height: height)
    }

    @Test func aNonAIVideoFiledAmongClipsIsAnExcerptAndOneAmongFullVideosIsFullLength() {
        let clip = Catalog(files: [Self.nonAI("items/originals/videos/2D/landscape/non_AI/clips/alpha/scene-one.mp4")]).videos[0]
        let full = Catalog(files: [Self.nonAI("items/originals/videos/2D/landscape/non_AI/full/beta/scene-three.mp4")]).videos[0]
        #expect(VideoType.classify(clip) == .excerpt)
        #expect(VideoType.classify(full) == .fullLength)

        var rng = PlaylistSeededRNG(seed: 13)
        var options = Filters(geometries: [.landscape])
        options.types = [.excerpt]
        #expect(PlaylistBuilder.build(catalog: Catalog(videos: [clip, full]), options: options, favoriteKeys: [],
                                      trash: [], weights: WatchWeights(), rng: &rng)
                == [clip.path])
    }

    @Test func aVideoPlaysInTheGeometryItIsFiledInWhateverItsPixelsAndTheSizeGateSparesTheScenes() {
        let upright = Catalog(files: [Self.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4")]).videos[0]
        let tall = Catalog(files: [Self.nonAI("items/originals/videos/2D/portrait/non_AI/full/tall/scene-two.mp4")]).videos[0]
        let flick = Catalog(files: [LibraryFile(path: "items/enhanced/loops/2D/landscape/AI/origenerator/m/loop-one.mp4", fileID: 9,
                                                size: 2_000_000, modified: Date(timeIntervalSince1970: 0),
                                                duration: nil, videoCodec: nil, width: 1080, height: 1920)]).videos[0]
        let portrait = Filters(geometries: [.portrait])
        let landscape = Filters(geometries: [.landscape])

        #expect(PlaylistBuilder.playsInGeometry(upright, options: portrait))
        #expect(!PlaylistBuilder.playsInGeometry(upright, options: landscape))
        #expect(PlaylistBuilder.playsInGeometry(tall, options: portrait))
        #expect(!PlaylistBuilder.playsInGeometry(tall, options: landscape))
        #expect(!PlaylistBuilder.playsInGeometry(flick, options: portrait))
        #expect(PlaylistBuilder.playsInGeometry(flick, options: landscape))

        var rng = PlaylistSeededRNG(seed: 17)
        let catalog = Catalog(files: [
            Self.nonAI("items/originals/videos/2D/portrait/non_AI/full/tall/scene-two.mp4"),
            PlaylistTests.file("items/originals/videos/2D/portrait/AI/external_site/alpha/video-huge.mp4",
                               size: 300_000_000, seconds: 40),
        ])
        var options = Filters(geometries: [.portrait])
        options.types = [.fullLength]
        #expect(PlaylistBuilder.build(catalog: catalog, options: options, favoriteKeys: [],
                                      trash: [], weights: WatchWeights(), rng: &rng)
                == ["items/originals/videos/2D/portrait/non_AI/full/tall/scene-two.mp4"])
    }
}

extension PlaylistTests {
    @Test func theRetiredShortsOnlySwitchIsNeverWrittenBack() throws {
        let old = Data(#"{"shape":"portrait","shortsOnly":true}"#.utf8)
        let saved = try JSONEncoder().encode(JSONDecoder().decode(Filters.self, from: old))
        #expect(!String(decoding: saved, as: UTF8.self).contains("shortsOnly"))
    }
}

extension PlaylistTests {
    @Test func aGenauLoopPCloudGivesNoSizeTakesTheGeometryItsRecordNames() {
        var rng = PlaylistSeededRNG(seed: 11)
        let wide = "items/enhanced/loops/2D/portrait/AI/origenerator/m/loop-wide.mp4"
        let catalog = Catalog(files: [LibraryFile(path: wide, fileID: 9, size: 2_000_000,
                                                  modified: Date(timeIntervalSince1970: 0), duration: nil,
                                                  videoCodec: nil, width: nil, height: nil)])
        var options = Filters(geometries: [.landscape], videos: false, flicks: true)
        #expect(PlaylistBuilder.build(catalog: catalog, options: options, favoriteKeys: [], trash: [],
                                      weights: WatchWeights(), recordedGeometries: [wide: .landscape], rng: &rng)
                == [wide])
        options.geometries = [.portrait]
        #expect(PlaylistBuilder.build(catalog: catalog, options: options, favoriteKeys: [], trash: [],
                                      weights: WatchWeights(), recordedGeometries: [wide: .landscape], rng: &rng)
                .isEmpty)
        #expect(!PlaylistBuilder.playsInGeometry(catalog.videos[0], options: options, recorded: .landscape))
    }
}
