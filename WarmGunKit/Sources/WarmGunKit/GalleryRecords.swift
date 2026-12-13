import Foundation

public struct GalleryRecords: Sendable {
    public static let fileName = "gallery_records.json"

    public static func folder(inLibrary libraryPath: String) -> String {
        libraryPath + "/app_data/warm_gun"
    }

    public let videosByKey: [String: String]

    public init(videoPaths: [String]) {
        var videosByKey: [String: String] = [:]
        for video in videoPaths {
            if let key = Self.key(forVideo: video) { videosByKey[key] = video }
        }
        self.videosByKey = videosByKey
    }

    public func videosKeepingSidecars(of videoPaths: [String]) -> [String] {
        let kept = Set(videosByKey.values)
        return videoPaths.filter { !kept.contains($0) }
    }

    public func records(in file: Data) -> [String: Data] {
        guard let entries = (try? JSONSerialization.jsonObject(with: file)) as? [String: Any] else { return [:] }
        var records: [String: Data] = [:]
        for (key, video) in videosByKey {
            guard let entry = entries[key] as? [String: Any],
                  let record = try? JSONSerialization.data(withJSONObject: entry) else { continue }
            records[video] = record
        }
        return records
    }

    private static func key(forVideo video: String) -> String? {
        guard let filed = LibraryPaths.filed(video), filed.isAI else { return nil }
        return filed.stage == LibraryPaths.enhanced ? video : filed.enhancedTwin.path
    }
}
