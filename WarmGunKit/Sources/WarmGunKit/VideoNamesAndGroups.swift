import Foundation

public struct VideoNamesAndGroups: Equatable, Sendable {
    public static let fileName = "video_names_and_groups.json"

    private struct Entry: Decodable, Equatable, Sendable {
        let name: String?
        let actionGroup: String?
        let seedGroup: String?

        enum CodingKeys: String, CodingKey {
            case name
            case actionGroup = "action_group"
            case seedGroup = "seed_group"
        }
    }

    private let byPath: [String: Entry]

    public init?(file: Data) {
        guard let byPath = try? JSONDecoder().decode([String: Entry].self, from: file) else { return nil }
        self.byPath = byPath
    }

    public static func nameShown(for path: String, from filed: VideoNamesAndGroups?) -> String? {
        filed?.byPath[path]?.name ?? LibraryPaths.filename(ofVideo: path)
    }

    func actionGroup(of path: String) -> String? {
        byPath[path]?.actionGroup
    }

    func seedGroup(of path: String) -> String? {
        byPath[path]?.seedGroup
    }
}
