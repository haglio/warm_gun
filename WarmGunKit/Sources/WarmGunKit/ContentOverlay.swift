import Foundation

public struct ContentOverlay: Codable, Equatable, Sendable {
    public struct FlickWords: Codable, Equatable, Sendable {
        public let one: String
        public let many: String

        public init(one: String, many: String) {
            self.one = one
            self.many = many
        }

        public static let familyDefault = FlickWords(one: "flick", many: "flicks")
    }

    public let flickWords: FlickWords

    private enum CodingKeys: String, CodingKey {
        case flickWords = "genau_flick_words"
    }

    public init(flickWords: FlickWords = .familyDefault) {
        self.flickWords = flickWords
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        flickWords = try c.decodeIfPresent(FlickWords.self, forKey: .flickWords) ?? .familyDefault
    }

    public static let empty = ContentOverlay()
}
