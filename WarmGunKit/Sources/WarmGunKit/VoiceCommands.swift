import Foundation

public enum VoiceCommand: Equatable, Sendable {
    case next, previous, trash, lock, unlock
    case pause, play
    case loop(LoopMode)
    case latest, shuffle
    case favorites(Bool)
    case types(Set<VideoType>)
    case shape(VideoShape)
    case voiceOff, quit
}

public struct HeardCommand: Equatable, Sendable {
    public let phrase: String
    public let command: VoiceCommand

    public var heardWhilePaused: Bool {
        command == .play || command == .quit || phrase == VoiceCommands.saidInAHurry
    }

    public var shown: String {
        Self.asHeReadsIt.reduce(phrase) { $0.replacingOccurrences(of: $1.heard, with: $1.read) }
    }

    private static let asHeReadsIt: [(heard: String, read: String)] = [
        ("un pause", "unpause"),
        ("omni pause", "omnipause"),
        ("omni play", "omniplay"),
    ]
}

public enum VoiceCommands {
    static let saidInAHurry = "stop"

    static let phrases: [String: VoiceCommand] = {
        var phrases: [String: VoiceCommand] = [:]
        func say(_ command: VoiceCommand, _ said: String...) {
            for phrase in said { phrases[phrase] = command }
        }
        say(.next, "next", "next video")
        say(.previous, "previous", "previous video")
        say(.trash, "trash", "trash video")
        say(.lock, "lock", "lock video")
        say(.unlock, "unlock", "unlock video")
        say(.pause, "pause", "omni pause", saidInAHurry)
        say(.play, "play", "resume", "un pause", "omni play")
        say(.loop(.action), "action loop", "loop action", "loop actions", "loop scene", "loop scenes", "lock seed")
        say(.loop(.seed), "seed loop", "loop seed", "loop seeds", "lock type")
        say(.loop(.all), "end loop", "no loop", "loop off")
        say(.latest, "latest")
        say(.shuffle, "shuffle")
        say(.favorites(true), "favorites", "favorites on")
        say(.favorites(false), "favorites off")
        say(.types(VideoType.clips), "clips only")
        say(.types([.fullLength]), "full only")
        say(.types(VideoType.clips.union([.fullLength])), "clips and full", "full and clips")
        say(.shape(.portrait), "portrait only", "only portrait")
        say(.shape(.landscape), "landscape only", "only landscape")
        say(.voiceOff, "voice off", "mic off")
        say(.quit, "quit")
        return phrases
    }()

    private static let byLetters: [String: HeardCommand] = Dictionary(
        uniqueKeysWithValues: phrases.map { (letters(of: $0.key), HeardCommand(phrase: $0.key, command: $0.value)) })

    public static func command(heard: String) -> HeardCommand? {
        byLetters[letters(of: heard)]
    }

    private static func letters(of words: String) -> String {
        String(words.lowercased().unicodeScalars.filter(CharacterSet.alphanumerics.contains))
    }
}
