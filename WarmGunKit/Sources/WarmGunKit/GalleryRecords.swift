import Foundation

public struct GalleryRecords: Sendable {
    public static let fileName = "gallery_records.json"

    public static func folder(inLibrary libraryPath: String) -> String {
        libraryPath + "/app_data/warm_gun"
    }

    private let keysByVideo: [String: [String]]

    public init(videoPaths: [String]) {
        keysByVideo = Dictionary(videoPaths.compactMap { video in
            Self.keys(forVideo: video).map { (video, $0) }
        }, uniquingKeysWith: { first, _ in first })
    }

    public var videos: Set<String> { Set(keysByVideo.keys) }

    public func videosKeepingSidecars(of videoPaths: [String]) -> [String] {
        videoPaths.filter { keysByVideo[$0] == nil }
    }

    public func records(in file: Data) -> [String: Data] {
        guard let entries = (try? JSONSerialization.jsonObject(with: file)) as? [String: Any] else { return [:] }
        var records: [String: Data] = [:]
        for (video, keys) in keysByVideo {
            guard let entry = keys.lazy.compactMap({ entries[$0] as? [String: Any] }).first,
                  let record = try? JSONSerialization.data(withJSONObject: entry) else { continue }
            records[video] = record
        }
        return records
    }

    private static func keys(forVideo video: String) -> [String]? {
        guard let filed = LibraryPaths.filed(video), filed.isAI else { return nil }
        return filed.stage == LibraryPaths.enhanced ? [video] : [filed.enhancedTwin.path, video]
    }
}
