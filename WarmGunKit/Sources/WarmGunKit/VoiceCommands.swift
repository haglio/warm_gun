import Foundation

public enum ToggledButton: Equatable, Sendable {
    case videos, flicks, ai, nonAI, favorites
    case action(String)
    case length(Set<VideoType>)
    case geometry(VideoGeometry)
}

public enum VoiceCommand: Equatable, Sendable {
    case next, previous, trash, lock, unlock
    case pause, play
    case loop(LoopMode)
    case noFilter, actionOnScreen
    case flicks(Bool)
    case press(ToggledButton)
    case latest, shuffle
    case favorites(Bool)
    case lengths(Set<VideoType>)
    case geometries(Set<VideoGeometry>)
    case voiceOff, quit
}

public struct HeardCommand: Equatable, Sendable {
    public let phrase: String
    public let command: VoiceCommand

    public var heardWhilePaused: Bool {
        command == .play || command == .quit || VoiceVocabulary.saidInAHurry.contains(phrase)
    }

    public var shown: String {
        Self.asHeReadsIt.reduce(phrase) { $0.replacingOccurrences(of: $1.heard, with: $1.read) }
    }

    private static let asHeReadsIt: [(heard: String, read: String)] = [
        ("go now", "genau"),
        ("loop one", "loop 1"),
        ("canal", "genau"),
        ("kenna", "kino"),
        ("good night", "genau"),
        ("un pause", "unpause"),
        ("omni pause", "omnipause"),
        ("omni play", "omniplay"),
    ]
}

public struct VoiceVocabulary: Sendable {
    static let saidInAHurry: Set<String> = ["stop", "relief omni pause"]

    private let phrases: [String: VoiceCommand]
    private let byLetters: [String: HeardCommand]

    public init(labels: [String] = [], flickWord: String? = nil, quits: Bool) {
        var phrases: [String: VoiceCommand] = [:]
        for label in labels { phrases[Self.spoken(label)] = .press(.action(label)) }
        func say(_ command: VoiceCommand, _ said: String...) {
            for phrase in said { phrases[phrase] = command }
        }
        say(.next, "next", "next video")
        say(.previous, "previous", "previous video")
        say(.trash, "trash", "trash video")
        say(.lock, "lock", "lock video")
        say(.unlock, "unlock", "unlock video")
        say(.pause, "pause", "omni pause", "stop", "relief omni pause")
        say(.play, "play", "resume", "un pause", "omni play")
        say(.loop(.action), "action loop", "loop action", "loop actions", "loop scene", "loop scenes", "lock seed")
        say(.loop(.seed), "seed loop", "loop seed", "loop seeds", "lock type")
        say(.loop(.all), "end loop", "no loop", "loop off")
        say(.noFilter, "no filter", "filter off", "clear filter", "show everything")
        say(.actionOnScreen, "lock action", "action lock", "filter")
        say(.flicks(false), "kino", "kino mode", "kenna", "kenna mode")
        say(.flicks(true), "genau", "genau mode", "go now", "go now mode", "canal", "canal mode", "good night", "good night mode")
        say(.press(.videos), "videos")
        if let flickWord { say(.press(.flicks), Self.spoken(flickWord)) }
        say(.press(.ai), "ai")
        say(.press(.nonAI), "non ai")
        say(.press(.length(VideoType.clips)), "clips")
        say(.press(.length([.fullLength])), "full")
        say(.loop(.all), "all")
        say(.loop(.single), "loop one", "loop 1")
        say(.loop(.action), "action")
        say(.loop(.seed), "seed")
        say(.latest, "latest")
        say(.shuffle, "shuffle")
        say(.press(.favorites), "favorites")
        say(.favorites(true), "favorites on")
        say(.favorites(false), "favorites off")
        say(.lengths(VideoType.clips), "clips only")
        say(.lengths([.fullLength]), "full only")
        say(.lengths(VideoType.clips.union([.fullLength])), "clips and full", "full and clips")
        say(.voiceOff, "voice off", "mic off")
        say(.press(.geometry(.portrait)), "portrait")
        say(.press(.geometry(.landscape)), "landscape")
        say(.geometries([.portrait]), "portrait only", "only portrait")
        say(.geometries([.landscape]), "landscape only", "only landscape")
        say(.geometries([.portrait, .landscape]), "portrait and landscape", "landscape and portrait")
        if quits { say(.quit, "quit") }
        self.phrases = phrases
        byLetters = Dictionary(phrases.map { (Self.letters(of: $0.key), HeardCommand(phrase: $0.key, command: $0.value)) },
                               uniquingKeysWith: { first, _ in first })
    }

    public var everyPhrase: [String] { phrases.keys.sorted() }

    public func command(heard: String) -> HeardCommand? {
        byLetters[Self.letters(of: heard)]
    }

    private static func spoken(_ label: String) -> String {
        label.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static func letters(of words: String) -> String {
        String(words.lowercased().unicodeScalars.filter(CharacterSet.alphanumerics.contains))
    }
}
