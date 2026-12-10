import Testing
@testable import WarmGunKit

@Suite struct LibraryPathsTests {
    static let aiVideo = "items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4"
    static let madeHere = "items/originals/videos/2D/landscape/AI/origenerator/a-model/video-two.mp4"
    static let scene = "items/originals/videos/2D/landscape/non_AI/full/bucket/inner/scene-three.mkv"
    static let flick = "items/enhanced/flicks/2D/portrait/AI/origenerator/a-model/loop-two_topaz.mp4"

    @Test func readsTheSevenFoldersAVideoIsFiledUnder() {
        let filed = LibraryPaths.filed(Self.aiVideo)
        #expect(filed?.stage == "originals")
        #expect(filed?.itemType == "videos")
        #expect(filed?.geometry == "portrait")
        #expect(filed?.intelligence == "AI")
        #expect(filed?.category == "external_site")
        #expect(filed?.subcategory == "alpha")
        #expect(filed?.stem == "video-one")
        #expect(LibraryPaths.filed(Self.scene)?.inside == ["inner", "scene-three.mkv"])
    }
}

extension LibraryPathsTests {
    @Test func refusesPathsOutsideTheItemsTree() {
        #expect(LibraryPaths.filed("1_sorted/alpha/portrait/video.mp4") == nil)
        #expect(LibraryPaths.filed("metadata/originals/videos/2D/portrait/AI/external_site/alpha/v.json") == nil)
        #expect(LibraryPaths.filed("items/originals/videos/2D/portrait/AI/external_site/alpha") == nil)
        #expect(LibraryPaths.filed("items/originals/videos/2D/portrait/AI/external_site/alpha/noext") == nil)
    }
}

extension LibraryPathsTests {
    @Test func anAIVideosSourceIsTheSiteItCameFromOrOrigenerator() {
        #expect(LibraryPaths.filed(Self.aiVideo)?.source == "alpha")
        #expect(LibraryPaths.filed(Self.madeHere)?.source == "origenerator")
        #expect(LibraryPaths.filed(Self.scene)?.source == "non_AI")
        #expect(LibraryPaths.filed(Self.flick)?.source == "genau")
    }

    @Test func tellsAIFromNonAIAndAFlickFromAVideoByTheFoldersAlone() {
        #expect(LibraryPaths.isAI(Self.aiVideo))
        #expect(LibraryPaths.isAI(Self.flick))
        #expect(!LibraryPaths.isAI(Self.scene))
        #expect(LibraryPaths.isGenauFlick(Self.flick))
        #expect(!LibraryPaths.isGenauFlick(Self.aiVideo))
        #expect(!LibraryPaths.isGenauFlick("genau/clips/2D/AI/loop.mp4"))
    }
}

extension LibraryPathsTests {
    @Test func namesTheEnhancedCopyOfAnAIVideoBesideItInTheEnhancedStage() {
        #expect(LibraryPaths.enhancedPath(forOriginal: Self.aiVideo)
                == "items/enhanced/videos/2D/portrait/AI/external_site/alpha/video-one_topaz.mp4")
        #expect(LibraryPaths.enhancedPath(forOriginal: Self.flick) == nil)
        #expect(LibraryPaths.enhancedPath(forOriginal: "not/a/library/path.mp4") == nil)
    }

    @Test func namesTheTrashPlaceOfAnItemWithTheSameFoldersBelowTheStage() {
        #expect(LibraryPaths.trashPath(for: "items/enhanced/videos/2D/portrait/AI/external_site/alpha/v_topaz.mp4")
                == "items/trash/videos/2D/portrait/AI/external_site/alpha/v_topaz.mp4")
    }

    @Test func theTrashGestureMovesAnAIVideosEnhancedCopyAndItsRecordAndLeavesTheOriginal() {
        let enhanced = "items/enhanced/videos/2D/portrait/AI/external_site/alpha/video-one_topaz.mp4"
        #expect(LibraryPaths.trashMoves(forVideo: Self.aiVideo) == [
            .init(from: enhanced, to: "items/trash/videos/2D/portrait/AI/external_site/alpha/video-one_topaz.mp4"),
            .init(from: "metadata/enhanced/videos/2D/portrait/AI/external_site/alpha/video-one_topaz.json",
                  to: "metadata/trash/videos/2D/portrait/AI/external_site/alpha/video-one_topaz.json"),
        ])
        #expect(LibraryPaths.trashMoves(forVideo: Self.scene).isEmpty)
        #expect(LibraryPaths.trashMoves(forVideo: Self.flick).isEmpty)
    }
}

extension LibraryPathsTests {
    private static func folder(_ name: String, _ contents: [PCloudEntry] = []) -> PCloudEntry {
        PCloudEntry(name: name, isfolder: true, contents: contents)
    }

    private static func library(_ name: String) -> PCloudEntry {
        folder(name, [folder("items"), folder("metadata"), folder("funscripts")])
    }

    @Test func findsTheLibraryByItsSkeletonWithoutBeingToldWhereItLives() {
        let root = Self.folder("/", [Self.folder("alpha", [Self.folder("beta", [Self.library("gamma")])])])
        #expect(LibraryPaths.discoverLibrary(root: root) == "/alpha/beta/gamma")
    }

    @Test func aSubtreeListingYieldsAbsolutePathsWhenGivenItsBase() {
        #expect(LibraryPaths.discoverLibrary(root: Self.folder("beta", [Self.library("gamma")]), at: "/alpha/beta")
                == "/alpha/beta/gamma")
    }

    @Test func anArchivedCopyLosesToTheLiveTree() {
        let root = Self.folder("/", [Self.folder("_old", [Self.library("lib")]), Self.library("lib")])
        #expect(LibraryPaths.discoverLibrary(root: root) == "/lib")
        #expect(LibraryPaths.discoverLibrary(root: Self.folder("/", [Self.folder("empty")])) == nil)
    }

    @Test func aFolderOfTheRetiredLayoutIsNoLibrary() {
        let retired = Self.folder("lib", [Self.folder("0_inbox"), Self.folder("1_sorted")])
        #expect(LibraryPaths.discoverLibrary(root: Self.folder("/", [retired])) == nil)
        #expect(LibraryPaths.isLibrary(Self.library("lib")))
        #expect(!LibraryPaths.isLibrary(retired))
    }
}

extension LibraryPathsTests {
    @Test func findsGenausFlicksByTheShapeOfTheirFolderWhateverItIsCalled() {
        func stage(holdingFlicksIn name: String) -> PCloudEntry {
            Self.folder("enhanced", [Self.folder("images"), Self.folder(name), Self.folder("videos")])
        }

        #expect(LibraryPaths.flicksFolder(in: stage(holdingFlicksIn: "loops")) == "loops")
        #expect(LibraryPaths.flicksFolder(in: stage(holdingFlicksIn: "flicks")) == "flicks")
    }

    @Test func findsNoFlicksWhereNoFolderOrMoreThanOneHasTheirShape() {
        let none = Self.folder("enhanced", [Self.folder("images"), Self.folder("videos")])
        let two = Self.folder("enhanced", [Self.folder("alpha"), Self.folder("beta"), Self.folder("videos")])

        #expect(LibraryPaths.flicksFolder(in: none) == nil)
        #expect(LibraryPaths.flicksFolder(in: two) == nil)
    }

    @Test func listsTheOriginalVideosTheNonAIEnhancedCopiesAndBothStagesOfFlicks() {
        let videos = ["items/originals/videos/2D", "items/enhanced/videos/2D/portrait/non_AI",
                      "items/enhanced/videos/2D/landscape/non_AI"]
        #expect(LibraryPaths.listedFolders(flicksFolder: "loops")
                == videos + ["items/enhanced/loops/2D", "items/originals/loops/2D"])
        #expect(LibraryPaths.listedFolders(flicksFolder: nil) == videos)
    }
}

extension LibraryPathsTests {
    @Test func readsTheFilenameOutOfACatalogPath() {
        #expect(LibraryPaths.filename(ofVideo: Self.aiVideo) == "video-one.mp4")
        #expect(LibraryPaths.filename(ofVideo: Self.scene) == "scene-three.mkv")
        #expect(LibraryPaths.filename(ofVideo: "bare.mp4") == "bare.mp4")
        #expect(LibraryPaths.filename(ofVideo: "items/enhanced/") == nil)
        #expect(LibraryPaths.filename(ofVideo: "") == nil)
    }
}

extension LibraryPathsTests {
    @Test func eachListedFolderKeepsItsRecordsInTheMirroredFolderUnderMetadata() {
        let videos = LibraryPaths.MetadataBranch(listed: "items/originals/videos/2D")
        let flicks = LibraryPaths.MetadataBranch(listed: "items/enhanced/flicks/2D")

        #expect(videos.path(forLibrary: "/alpha/lib") == "/alpha/lib/metadata/originals/videos/2D")
        #expect(videos.sidecarPath(forVideo: Self.aiVideo) == "portrait/AI/external_site/alpha/video-one")
        #expect(videos.sidecarPath(forVideo: Self.scene) == "landscape/non_AI/full/bucket/inner/scene-three")
        #expect(flicks.sidecarPath(forVideo: Self.flick) == "portrait/AI/origenerator/a-model/loop-two_topaz")
        #expect(flicks.sidecarPath(forVideo: Self.aiVideo) == nil)
    }
}

extension LibraryPathsTests {
    @Test func aNameFromBeforeTheLibraryMovedIsCarriedToWhereTheVideoIsNow() {
        let now: Set<String> = [Self.aiVideo, Self.flick, "items/enhanced/flicks/2D/portrait/AI/origenerator/b/twin.mp4",
                                "items/enhanced/flicks/2D/landscape/AI/origenerator/c/twin.mp4"]

        let carried = LibraryPaths.rekeyedByFileName(
            ["1_sorted/alpha/portrait/video-one.mp4", "genau/clips/2D/AI/loop-two_topaz.mp4",
             "genau/clips/twin.mp4", "genau/clips/gone.mp4", "video-one"],
            against: now)

        #expect(carried == [Self.aiVideo, Self.flick, "genau/clips/twin.mp4", "genau/clips/gone.mp4", "video-one"])
    }
}

extension LibraryPathsTests {
    @Test func aFavoriteOfAnAIVideoIsItsStemAndAnyOtherIsItsPathWithoutTheExtension() {
        #expect(LibraryPaths.favoriteKey(forVideo: Self.aiVideo) == "video-one")
        #expect(LibraryPaths.favoriteKey(forVideo: Self.flick)
                == "items/enhanced/flicks/2D/portrait/AI/origenerator/a-model/loop-two_topaz")
        #expect(LibraryPaths.favoriteKey(forVideo: Self.scene)
                == "items/originals/videos/2D/landscape/non_AI/full/bucket/inner/scene-three")
        #expect(LibraryPaths.favoriteKey(forVideo: "1_sorted/alpha/portrait/v.mp4") == nil)
    }
}

extension LibraryPathsTests {
    @Test func aMoveIntoTheTrashMakesEachFolderBelowTheTreeItIsIn() {
        #expect(LibraryPaths.foldersToMake(beforeWriting: "metadata/trash/videos/2D/portrait/AI/s/a/v.json") == [
            "metadata/trash", "metadata/trash/videos", "metadata/trash/videos/2D", "metadata/trash/videos/2D/portrait",
            "metadata/trash/videos/2D/portrait/AI", "metadata/trash/videos/2D/portrait/AI/s",
            "metadata/trash/videos/2D/portrait/AI/s/a",
        ])
    }
}
