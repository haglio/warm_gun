import Foundation

public struct Arrivals: Equatable, Sendable {
    private(set) var waiting: [Video] = []

    public init() {}

    public mutating func look(from known: Catalog?, to fresh: Catalog) {
        guard let known else { return }
        let before = Set(known.videos.map(\.path))
        let there = Set(fresh.videos.map(\.path))
        waiting = waiting.filter { there.contains($0.path) } + fresh.videos.filter { !before.contains($0.path) }
    }

    public mutating func take(latest: Bool, looping mode: LoopMode) -> [Video] {
        guard latest else {
            waiting = []
            return []
        }
        guard !mode.isGroup else { return [] }
        defer { waiting = [] }
        return waiting
    }
}
