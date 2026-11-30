import Foundation

public struct ContentOverlay: Codable, Equatable, Sendable {
    public struct Lane: Codable, Equatable, Sendable {
        public let prefix: String
        public let type: VideoType
        public let shape: VideoShape?

        private enum CodingKeys: String, CodingKey {
            case prefix, type
            case shape = "orientation"
        }

        public init(prefix: String, type: VideoType, shape: VideoShape?) {
            self.prefix = prefix
            self.type = type
            self.shape = shape
        }
    }

    public struct FlickWords: Codable, Equatable, Sendable {
        public let one: String
        public let many: String

        public init(one: String, many: String) {
            self.one = one
            self.many = many
        }

        public static let familyDefault = FlickWords(one: "flick", many: "flicks")
    }

    public let lanes: [Lane]
    public let flickWords: FlickWords

    private enum CodingKeys: String, CodingKey {
        case lanes
        case flickWords = "genau_flick_words"
    }

    public init(lanes: [Lane] = [], flickWords: FlickWords = .familyDefault) {
        self.lanes = lanes
        self.flickWords = flickWords
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lanes = try c.decodeIfPresent([Lane].self, forKey: .lanes) ?? []
        flickWords = try c.decodeIfPresent(FlickWords.self, forKey: .flickWords) ?? .familyDefault
    }

    public static let empty = ContentOverlay()

    public func lane(for path: String) -> Lane? {
        lanes.filter { path.hasPrefix($0.prefix) }
            .max { $0.prefix.count < $1.prefix.count }
    }
}
