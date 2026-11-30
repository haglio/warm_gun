import Foundation

public struct VoiceHearing: Sendable {
    public static let figuring = "Figuring out what you said..."
    public static let quiet = 0.8

    public static func unrecognized(_ words: String) -> String { "unrecognized voice command: \(words)" }

    public static func ignoredWhilePaused(_ heard: HeardCommand) -> String { "ignored while paused: \(heard.shown)" }

    public enum Outcome: Equatable, Sendable {
        case figuring
        case heard(HeardCommand)
        case unrecognized(String)
    }

    private var words = ""
    private var changed = 0.0

    public init() {}

    public var settlesAt: Double? {
        words.isEmpty ? nil : changed + Self.quiet
    }

    public mutating func hear(_ heard: String, at moment: Double) -> Outcome? {
        let starting = words.isEmpty && !heard.isEmpty
        if heard != words { changed = moment }
        words = heard
        return starting ? .figuring : nil
    }

    public mutating func settle(at moment: Double, in vocabulary: VoiceVocabulary) -> Outcome? {
        guard let settlesAt, moment >= settlesAt else { return nil }
        return finish(in: vocabulary)
    }

    public mutating func finish(in vocabulary: VoiceVocabulary) -> Outcome? {
        guard !words.isEmpty else { return nil }
        defer { words = "" }
        return vocabulary.command(heard: words).map(Outcome.heard) ?? .unrecognized(words)
    }
}
