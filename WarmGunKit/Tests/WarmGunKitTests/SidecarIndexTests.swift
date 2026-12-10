import Foundation
import Testing
@testable import WarmGunKit

@Suite struct SidecarIndexTests {
    static let videos = [
        "items/originals/videos/2D/portrait/AI/external_site/alpha/video-one.mp4",
        "items/originals/videos/2D/landscape/AI/external_site/beta/video-two.mp4",
        "items/enhanced/loops/2D/portrait/AI/origenerator/m/loop-three.mp4",
        "items/originals/videos/2D/landscape/non_AI/full/bucket/inner/scene-four.mkv",
    ]

    @Test func keepsTheListedSidecarsThatNameAVideoAndDropsTheRest() {
        let index = SidecarIndex(branch: .init(listed: "items/originals/videos/2D"), videoPaths: Self.videos, listing: [
            "portrait/AI/external_site/alpha/video-one.json",
            "landscape/non_AI/full/bucket/inner/scene-four.json",
            "portrait/AI/external_site/alpha/video-gone.json",
            "landscape/AI/external_site/alpha/video-one.json",
            "not-a-sidecar.txt",
        ])

        #expect(index.videosByListedSidecar == [
            "portrait/AI/external_site/alpha/video-one.json": Self.videos[0],
            "landscape/non_AI/full/bucket/inner/scene-four.json": Self.videos[3],
        ])
    }
}

extension SidecarIndexTests {
    @Test func aFlicksBranchJoinsOnlyTheFlicksOfItsOwnFolder() {
        let flicks = SidecarIndex(branch: .init(listed: "items/enhanced/loops/2D"), videoPaths: Self.videos,
                                  listing: ["portrait/AI/origenerator/m/loop-three.json",
                                            "portrait/AI/external_site/alpha/video-one.json"])

        #expect(flicks.videosByListedSidecar == ["portrait/AI/origenerator/m/loop-three.json": Self.videos[2]])
    }
}
