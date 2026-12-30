import Foundation

public struct Session: Equatable, Sendable {
    public private(set) var playlist: [String]
    public private(set) var index: Int
    public private(set) var locked: Bool

    public init(playlist: [String], index: Int = 0) {
        self.playlist = playlist
        self.index = playlist.isEmpty ? 0 : index.wrapped(into: playlist.count)
        self.locked = false
    }

    public init(restoring playlist: [String], at index: Int, locked: Bool, keeping known: Set<String>) {
        let itsVideoIsStillThere = playlist.indices.contains(index) && known.contains(playlist[index])
        self.init(playlist: playlist, index: itsVideoIsStillThere ? index : 0)
        self.locked = itsVideoIsStillThere && locked
        keep(only: known)
    }

    public var current: String? {
        playlist.isEmpty ? nil : playlist[index]
    }

    public var staged: String? {
        guard !locked, !playlist.isEmpty else { return nil }
        return playlist[(index + 1) % playlist.count]
    }

    public mutating func step(_ delta: Int) {
        guard !playlist.isEmpty else { return }
        locked = false
        index = (index + delta).wrapped(into: playlist.count)
    }

    public mutating func discard(_ path: String? = nil) -> String? {
        guard let place = (path ?? current).flatMap(playlist.firstIndex(of:)) else { return nil }
        if place == index { locked = false }
        guard playlist.count > 1 else { return nil }
        let dropped = playlist.remove(at: place)
        if place < index { index -= 1 }
        index %= playlist.count
        return dropped
    }

    public mutating func putBack(_ path: String) {
        locked = false
        if !playlist.contains(path) { playlist.insert(path, at: index) }
        playFile(path)
    }

    public mutating func setLocked(_ locked: Bool) {
        self.locked = locked
    }

    public mutating func advance() {
        guard !locked, !playlist.isEmpty else { return }
        index = (index + 1) % playlist.count
    }

    public mutating func playFile(_ path: String) {
        if let found = playlist.firstIndex(of: path) {
            index = found
            return
        }
        let slot = playlist.isEmpty ? 0 : index + 1
        playlist.insert(path, at: slot)
        index = slot
    }

    public mutating func putNext(_ paths: [String]) {
        guard let current else { return }
        let coming = paths.filter { $0 != current }
        playlist.removeAll(where: Set(coming).contains)
        index = playlist.firstIndex(of: current)!
        playlist.insert(contentsOf: coming, at: index + 1)
    }

    public mutating func replacePlaylist(_ playlist: [String]) {
        guard !playlist.isEmpty else { return }
        let playing = current
        self.playlist = playlist
        if let kept = playing.flatMap(playlist.firstIndex(of:)) {
            index = kept
        } else {
            index = 0
            locked = false
        }
    }

    public mutating func keep(only known: Set<String>) {
        guard let current, !playlist.allSatisfy(known.contains) else { return }
        let ahead = playlist[index...] + playlist[..<index]
        playlist.removeAll { !known.contains($0) }
        index = ahead.first(where: known.contains).flatMap(playlist.firstIndex(of:)) ?? 0
        if !known.contains(current) { locked = false }
    }

    public mutating func follow(_ loop: LoopMode, in groups: GroupIndex, leavingOut trash: Set<String>) -> LoopMode {
        guard loop.isGroup else { return loop }
        if let current, let videos = groups.group(loop, of: current)?.filter({ !trash.contains($0) }),
           Set(videos) != Set(playlist) {
            replacePlaylist(videos)
        }
        return playlist.count > 1 ? loop : .all
    }

    public func resumption(currentFits: Bool, looping mode: LoopMode) -> Resumption {
        if playlist.isEmpty { return .startFromTop }
        if mode.isGroup { return .keepLooping }
        return currentFits ? .keep : .rebuildAroundCurrent
    }
}

public enum Resumption: Equatable, Sendable {
    case startFromTop
    case rebuildAroundCurrent
    case keep
    case keepLooping
}
