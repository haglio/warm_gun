import Foundation

public struct Trash: Equatable, Sendable {
    public static let undoLasts: TimeInterval = 6

    public private(set) var paths: Set<String>
    public private(set) var justSent: String?

    public init(_ paths: Set<String> = [], justSent: String? = nil) {
        self.paths = paths
        self.justSent = justSent
    }

    public mutating func send(_ path: String) {
        paths.insert(path)
        justSent = path
    }

    public mutating func undo() -> String? {
        guard let path = justSent else { return nil }
        paths.remove(path)
        justSent = nil
        return path
    }

    public mutating func settle() -> String? {
        defer { justSent = nil }
        return justSent
    }

    public mutating func rekeyByFileName(against current: Set<String>) {
        paths = LibraryPaths.rekeyedByFileName(paths, against: current)
    }
}
