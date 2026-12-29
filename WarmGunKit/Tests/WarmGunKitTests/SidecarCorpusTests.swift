import Foundation
import Testing
@testable import WarmGunKit

@Suite struct SidecarCorpusTests {
    static let one = "items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4"
    static let two = "items/originals/videos/2D/landscape/AI/external_site/beta/video-two.mp4"
    static let oneSidecar = "portrait/AI/external_site/alpha/video-one.json"
    static let twoSidecar = "landscape/AI/external_site/beta/video-two.json"

    static func branch(_ listed: [String: Double]) -> SurveyedBranch {
        let files = listed.map { path, written in
            LibraryFile(path: path, fileID: 1, size: 100, modified: Date(timeIntervalSince1970: written),
                        duration: nil, videoCodec: nil, width: nil, height: nil)
        }
        return SurveyedBranch(path: "/lib/metadata/originals/videos/2D", files: files,
                              index: SidecarIndex(branch: .init(listed: "items/originals/videos/2D"),
                                                  videoPaths: [one, two], listing: Array(listed.keys)))
    }

    @Test func theSavedCorpusKeepsEveryFieldASidecarCarriesForAReaderThatLearnsItLater() throws {
        let raw = Data(#"{"video": {"action": "site word", "labels": ["Alpha"], "later": {"x": 1}}}"#.utf8)
        var corpus = SidecarCorpus()
        corpus.keep(raw, for: "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4", written: Date(timeIntervalSince1970: 1_000))

        let saved = try JSONDecoder().decode(SidecarCorpus.self, from: JSONEncoder().encode(corpus))

        #expect(saved == corpus)
        #expect(saved.sidecars["items/originals/videos/2D/portrait/AI/external_site/a/one.mp4"]?.labels == ["Alpha"])
    }

    @Test func aCorpusSavedAsDecodedSidecarsReadsAsNoneSoTheMirrorIsFetchedAgain() {
        let old = Data(#"{"items/originals/videos/2D/portrait/AI/external_site/a/one.mp4": {"video": {"action": "site word"}, "favorite": false}}"#.utf8)
        #expect((try? JSONDecoder().decode(SidecarCorpus.self, from: old)) == nil)
    }

    @Test func onlyASidecarNotYetKeptOrWrittenSinceItWasKeptIsFetchedAgain() throws {
        let branch = Self.branch([Self.oneSidecar: 1_000, Self.twoSidecar: 2_000])
        var corpus = SidecarCorpus()
        corpus.keep(Data("{}".utf8), for: Self.one, written: Date(timeIntervalSince1970: 1_000))
        corpus.keep(Data("{}".utf8), for: Self.two, written: Date(timeIntervalSince1970: 1_500))

        #expect(corpus.stale(in: branch).map(\.path) == [Self.twoSidecar])
        let saved = try JSONDecoder().decode(SidecarCorpus.self, from: JSONEncoder().encode(corpus))
        #expect(saved.stale(in: branch).map(\.path) == [Self.twoSidecar])
    }

    @Test func theGallerysFileReplacesEveryAIVideosRecordAndLeavesTheSidecarsOfTheRest() throws {
        let scene = "items/originals/videos/2D/landscape/non_AI/full/bucket/scene-three.mkv"
        let gallery = GalleryRecords(videoPaths: [Self.one, Self.two, scene])
        var corpus = SidecarCorpus()
        corpus.keep(Data(#"{"favorite": false}"#.utf8), for: Self.one, written: Date(timeIntervalSince1970: 1_000))
        corpus.keep(Data(#"{"favorite": true}"#.utf8), for: Self.two, written: Date(timeIntervalSince1970: 1_000))
        corpus.keep(Data(#"{"favorite": true}"#.utf8), for: scene, written: Date(timeIntervalSince1970: 1_000))

        corpus.keepGallery(Data(#"{"items/enhanced/videos/2D/portrait/AI/external_site/alpha/video-one_topaz.mp4": {"favorite": true}}"#.utf8),
                           read: gallery, written: Date(timeIntervalSince1970: 2_000))

        #expect(corpus.sidecars[Self.one]?.favorite == true)
        #expect(corpus.sidecars[Self.two] == nil)
        #expect(corpus.sidecars[scene]?.favorite == true)
    }

    @Test func theGallerysFileIsFetchedAgainOnlyWhenWrittenSinceItWasKeptOrForAVideoItWasNotReadFor() throws {
        let gallery = GalleryRecords(videoPaths: [Self.one])
        var corpus = SidecarCorpus()
        #expect(corpus.galleryIsStale(Self.gallerysFile(1_000), reading: gallery))

        corpus.keepGallery(Data("{}".utf8), read: gallery, written: Date(timeIntervalSince1970: 1_000))
        let saved = try JSONDecoder().decode(SidecarCorpus.self, from: JSONEncoder().encode(corpus))

        #expect(!saved.galleryIsStale(Self.gallerysFile(1_000), reading: gallery))
        #expect(saved.galleryIsStale(Self.gallerysFile(1_500), reading: gallery))
        #expect(saved.galleryIsStale(Self.gallerysFile(1_000), reading: GalleryRecords(videoPaths: [Self.one, Self.two])))
    }

    @Test func theNamesAndGroupsAreKeptFromOneRunToTheNextAndFetchedAgainOnceWrittenSince() throws {
        var corpus = SidecarCorpus()
        #expect(corpus.namesAndGroups == nil)
        #expect(corpus.namesAndGroupsAreStale(Self.namesFile(1_000)))

        corpus.keepNamesAndGroups(VideoNamesAndGroupsTests.file([Self.one: ["name": "An invented name"]]),
                                  written: Date(timeIntervalSince1970: 1_000))
        let saved = try JSONDecoder().decode(SidecarCorpus.self, from: JSONEncoder().encode(corpus))

        #expect(VideoNamesAndGroups.nameShown(for: Self.one, from: saved.namesAndGroups) == "An invented name")
        #expect(!saved.namesAndGroupsAreStale(Self.namesFile(1_000)))
        #expect(saved.namesAndGroupsAreStale(Self.namesFile(1_500)))
    }

    @Test func eachOfWarmGunsOwnFilesIsStaleByItsOwnDateAndNeverByTheOthers() {
        let gallery = GalleryRecords(videoPaths: [Self.one])
        var corpus = SidecarCorpus()
        corpus.keepGallery(Data("{}".utf8), read: gallery, written: Date(timeIntervalSince1970: 5_000))
        #expect(corpus.namesAndGroupsAreStale(Self.namesFile(1_000)))

        corpus.keepNamesAndGroups(VideoNamesAndGroupsTests.file([:]), written: Date(timeIntervalSince1970: 1_000))
        #expect(!corpus.namesAndGroupsAreStale(Self.namesFile(1_000)))
        #expect(corpus.namesAndGroupsAreStale(Self.namesFile(2_000)))
        #expect(!corpus.galleryIsStale(Self.gallerysFile(5_000), reading: gallery))
        #expect(corpus.galleryIsStale(Self.gallerysFile(6_000), reading: gallery))
    }

    static func gallerysFile(_ written: Double) -> LibraryFile { listed(GalleryRecords.fileName, written) }
    static func namesFile(_ written: Double) -> LibraryFile { listed(VideoNamesAndGroups.fileName, written) }

    private static func listed(_ name: String, _ written: Double) -> LibraryFile {
        LibraryFile(path: name, fileID: 9, size: 100, modified: Date(timeIntervalSince1970: written),
                    duration: nil, videoCodec: nil, width: nil, height: nil)
    }
}
