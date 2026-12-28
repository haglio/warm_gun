import Foundation
import Testing
@testable import WarmGunKit

extension GroupIndex {
    init(sidecars: [String: Sidecar]) {
        self.init(videos: Set(sidecars.keys), sidecars: sidecars, filed: nil)
    }
}

@Suite struct GroupIndexTests {
    static func sidecar(action: String? = "alpha", prompt: String? = "a scene",
                        videoSeed: String? = "111", image: Bool = false,
                        imageSeed: String? = "901", positivePrompt: String? = "a subject") -> Sidecar {
        var video: [String: String] = [:]
        if let action { video["action"] = action }
        if let prompt { video["prompt"] = prompt }
        if let videoSeed { video["seed"] = videoSeed }
        video["model"] = "m1"; video["resolution"] = "720p"
        video["aspect_ratio"] = "9:16"; video["quality"] = "high"
        var sourceImage: [String: String]? = nil
        if image {
            var block: [String: String] = ["model": "im1", "resolution": "1080",
                                           "aspect_ratio": "9:16", "quality": "high",
                                           "style": "s", "creativity": "3",
                                           "negative_prompt": "none"]
            if let imageSeed { block["seed"] = imageSeed }
            if let positivePrompt { block["positive_prompt"] = positivePrompt }
            sourceImage = block
        }
        return Sidecar(video: video, sourceImage: sourceImage)
    }

    @Test func textToVideoTwinsShareAnActionGroupAcrossActions() {
        let index = GroupIndex(sidecars: [
            "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4": Self.sidecar(action: "alpha"),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": Self.sidecar(action: "beta"),
            "items/originals/videos/2D/portrait/AI/external_site/a/three.mp4": Self.sidecar(action: "beta", videoSeed: "222"),
        ])
        #expect(index.actionVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4")
                == ["items/originals/videos/2D/portrait/AI/external_site/a/one.mp4", "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4"])
        #expect(index.actionVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/three.mp4")
                == ["items/originals/videos/2D/portrait/AI/external_site/a/three.mp4"])
    }

    @Test func seedFamiliesHoldTheActionFixedAndLetTheSeedVary() {
        let index = GroupIndex(sidecars: [
            "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4": Self.sidecar(action: "Alpha", videoSeed: "111"),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": Self.sidecar(action: "alpha", videoSeed: "222"),
            "items/originals/videos/2D/portrait/AI/external_site/a/three.mp4": Self.sidecar(action: "beta", videoSeed: "333"),
        ])
        #expect(index.seedVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4")
                == ["items/originals/videos/2D/portrait/AI/external_site/a/one.mp4", "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4"])
    }

    @Test func imageToVideoVideosGroupOnTheSourceImageIdentity() {
        let index = GroupIndex(sidecars: [
            "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4": Self.sidecar(action: "alpha", image: true, imageSeed: "901"),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": Self.sidecar(action: "beta", image: true, imageSeed: "901"),
            "items/originals/videos/2D/portrait/AI/external_site/a/three.mp4": Self.sidecar(action: "alpha", image: true, imageSeed: "902"),
        ])
        #expect(index.actionVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4")
                == ["items/originals/videos/2D/portrait/AI/external_site/a/one.mp4", "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4"])
        #expect(index.seedVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4")
                == ["items/originals/videos/2D/portrait/AI/external_site/a/one.mp4", "items/originals/videos/2D/portrait/AI/external_site/a/three.mp4"])
    }

    @Test func aVideoWithoutTheKeyFieldsBelongsToNoGroup() {
        let index = GroupIndex(sidecars: [
            "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4": Self.sidecar(prompt: nil),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": Self.sidecar(videoSeed: nil),
        ])
        #expect(index.actionVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4") == ["items/originals/videos/2D/portrait/AI/external_site/a/one.mp4"])
        #expect(index.seedVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4") == ["items/originals/videos/2D/portrait/AI/external_site/a/two.mp4"])
        #expect(index.actionVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/unknown.mp4") == ["items/originals/videos/2D/portrait/AI/external_site/a/unknown.mp4"])
    }

    @Test func sidecarsDecodeFromTheRealJSONShape() throws {
        let json = Data("""
        {"video": {"action": "alpha", "prompt": "a scene", "seed": "111", "model": "m1"},
         "source_image": {"positive_prompt": "a subject", "seed": "901", "model": "im1"}}
        """.utf8)
        let sidecar = try JSONDecoder().decode(Sidecar.self, from: json)
        #expect(sidecar.video?["action"] == "alpha")
        #expect(sidecar.sourceImage?["seed"] == "901")
        let stub = try JSONDecoder().decode(Sidecar.self, from: Data(#"{"video": {"action": "beta"}}"#.utf8))
        #expect(stub.video?["action"] == "beta")
        #expect(stub.sourceImage == nil)
    }
}

extension GroupIndexTests {
    @Test func handsOutEachVideosLabelsForTheBuildToFilterOn() {
        let index = GroupIndex(sidecars: [
            "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4": Sidecar(video: ["action": "site word"], labels: ["Alpha", "Second box"],
                                                    sourceImage: nil),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": Self.sidecar(action: "site word"),
        ])
        #expect(index.labelsByPath == ["items/originals/videos/2D/portrait/AI/external_site/a/one.mp4": ["Alpha", "Second box"]])
    }

    @Test func everyLabelInTheLibraryNamesOneActionButtonInAlphabeticalOrder() {
        let index = GroupIndex(sidecars: [
            "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4": Sidecar(video: [:], labels: ["beta", "Second box"], sourceImage: nil),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": Sidecar(video: [:], labels: ["Alpha", "beta"], sourceImage: nil),
            "items/originals/videos/2D/portrait/AI/external_site/a/three.mp4": Self.sidecar(action: "site word"),
        ])
        #expect(index.labelNames == ["Alpha", "beta", "Second box"])
    }
}

extension GroupIndexTests {
    @Test func theLoopControlsGroupStopsWalkTheirGroupsAndItsPlaybackStopsWalkNone() {
        let one = "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4"
        let index = GroupIndex(sidecars: [
            one: Self.sidecar(action: "alpha", videoSeed: "111"),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": Self.sidecar(action: "beta", videoSeed: "111"),
            "items/originals/videos/2D/portrait/AI/external_site/a/three.mp4": Self.sidecar(action: "alpha", videoSeed: "222"),
        ])
        #expect(index.group(.action, of: one) == [one, "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4"])
        #expect(index.group(.seed, of: one) == [one, "items/originals/videos/2D/portrait/AI/external_site/a/three.mp4"])
        #expect(index.group(.all, of: one) == nil)
        #expect(index.group(.single, of: one) == nil)
    }
}

extension GroupIndexTests {
    @Test func onlyAGroupHoldingAnotherVideoCanBeLoopedWhileAllAndOneAlwaysCan() {
        let one = "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4"
        let index = GroupIndex(sidecars: [
            one: Self.sidecar(action: "alpha", videoSeed: "111"),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": Self.sidecar(action: "beta", videoSeed: "111"),
        ])
        #expect(index.canLoop(.action, from: one))
        #expect(!index.canLoop(.seed, from: one))
        #expect(index.canLoop(.all, from: one))
        #expect(index.canLoop(.single, from: one))
        #expect(!GroupIndex(sidecars: [:]).canLoop(.action, from: one))
    }
}

extension GroupIndexTests {
    @Test func aFieldOutsideTheKeysDoesNotSplitAGroup() {
        var later = Self.sidecar(action: "beta").video ?? [:]
        later["created"] = "2026-01-02"
        let index = GroupIndex(sidecars: [
            "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4": Self.sidecar(action: "alpha"),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": Sidecar(video: later, sourceImage: nil),
        ])
        #expect(index.actionVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4")
                == ["items/originals/videos/2D/portrait/AI/external_site/a/one.mp4", "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4"])
    }

    @Test func normalizedTextCollapsesWhitespaceLowersCaseAndReadsNilAsEmpty() {
        #expect(GroupIndex.normText("  Big\t ALPHA\n") == "big alpha")
        #expect(GroupIndex.normText(nil) == "")
    }
}

extension GroupIndexTests {
    @Test func aSidecarReadsTheLabelsGivenItsVideo() throws {
        let json = Data("""
        {"video": {"action": "alpha act", "labels": ["Alpha", "Second box"], "seed": "111"}}
        """.utf8)
        let sidecar = try JSONDecoder().decode(Sidecar.self, from: json)
        #expect(sidecar.labels == ["Alpha", "Second box"])
        #expect(sidecar.video?["action"] == "alpha act")
        #expect(try JSONDecoder().decode(Sidecar.self, from: Data(#"{"video": {}}"#.utf8)).labels == [])
    }

    @Test func aSeedFamilyHoldsItsLabelsFixedAndFallsBackToTheSitesWordWithoutThem() {
        func labeled(_ labels: [String], action: String, seed: String) -> Sidecar {
            Sidecar(video: Self.sidecar(action: action, videoSeed: seed).video, labels: labels,
                    sourceImage: Self.sidecar(image: true).sourceImage)
        }
        let one = "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4"
        let index = GroupIndex(sidecars: [
            one: labeled(["Alpha", "Second box"], action: "site word", seed: "111"),
            "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4": labeled(["alpha", "second box"], action: "other word", seed: "222"),
            "items/originals/videos/2D/portrait/AI/external_site/a/three.mp4": labeled(["Alpha"], action: "site word", seed: "333"),
            "items/originals/videos/2D/portrait/AI/external_site/a/four.mp4": labeled([], action: "site word", seed: "444"),
        ])
        #expect(index.seedVideos(of: one) == [one, "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4"])
        #expect(index.seedVideos(of: "items/originals/videos/2D/portrait/AI/external_site/a/four.mp4") == ["items/originals/videos/2D/portrait/AI/external_site/a/four.mp4"])
    }
}

extension GroupIndexTests {
    @Test func aRecordedGeometryIsTheVideosGeometryAndAnyOtherAnswerIsNone() {
        let index = GroupIndex(sidecars: [
            "items/enhanced/loops/2D/portrait/AI/origenerator/m/wide.mp4": Sidecar(video: ["geometry": "landscape"], sourceImage: nil),
            "items/enhanced/loops/2D/portrait/AI/origenerator/m/tall.mp4": Sidecar(video: ["geometry": "portrait"], sourceImage: nil),
            "items/enhanced/loops/2D/portrait/AI/origenerator/m/odd.mp4": Sidecar(video: ["geometry": "square"], sourceImage: nil),
            "items/enhanced/loops/2D/portrait/AI/origenerator/m/bare.mp4": Sidecar(video: nil, sourceImage: nil),
        ])
        #expect(index.geometriesByPath == ["items/enhanced/loops/2D/portrait/AI/origenerator/m/wide.mp4": .landscape,
                                       "items/enhanced/loops/2D/portrait/AI/origenerator/m/tall.mp4": .portrait])
    }
}

extension GroupIndexTests {
    @Test func aVideoThatLeftTheLibraryIsInNoGroupHoweverLongItsRecordIsKept() {
        let one = "items/originals/videos/2D/portrait/AI/external_site/a/one.mp4"
        let gone = "items/originals/videos/2D/portrait/AI/external_site/a/two.mp4"
        let index = GroupIndex(videos: [one], sidecars: [
            one: Sidecar(video: Self.sidecar(action: "alpha").video, labels: ["Alpha"], sourceImage: nil),
            gone: Sidecar(video: Self.sidecar(action: "beta").video, labels: ["Beta"], sourceImage: nil),
        ], filed: nil)
        #expect(!index.canLoop(.action, from: one))
        #expect(index.actionVideos(of: one) == [one])
        #expect(index.labelNames == ["Alpha"])
    }
}
