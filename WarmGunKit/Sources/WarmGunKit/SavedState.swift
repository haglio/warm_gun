import Foundation

public struct SavedState: Codable, Equatable, Sendable {
    public let favorites: Favorites
    public let trash: Set<String>
    private let playlist: [String]
    private let index: Int
    private let locked: Bool

    public init(favorites: Favorites, trash: Set<String>, session: Session) {
        self.favorites = favorites
        self.trash = trash
        playlist = session.playlist
        index = session.index
        locked = session.locked
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        favorites = try c.decode(Favorites.self, forKey: .favorites)
        trash = try c.decodeIfPresent(Set<String>.self, forKey: .trash) ?? []
        playlist = try c.decode([String].self, forKey: .playlist)
        index = try c.decode(Int.self, forKey: .index)
        locked = try c.decodeIfPresent(Bool.self, forKey: .locked) ?? false
    }

    public func session(keeping known: Set<String>) -> Session {
        Session(restoring: playlist, at: index, locked: locked, keeping: known)
    }
}
