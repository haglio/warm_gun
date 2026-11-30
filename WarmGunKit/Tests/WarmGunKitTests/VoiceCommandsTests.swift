import Testing
@testable import WarmGunKit

@Suite struct VoiceCommandsTests {
    @Test func aSpokenWordNamesItsCommandWhateverItsCapitalsAndPunctuation() {
        #expect(VoiceCommands.command(heard: "Next.")?.command == .next)
        #expect(VoiceCommands.command(heard: "  TRASH ")?.command == .trash)
    }
}

extension VoiceCommandsTests {
    @Test func aWordFunTimeHearsAsTwoIsHeardWrittenAsOne() {
        #expect(VoiceCommands.command(heard: "un pause")?.command == .play)
        #expect(VoiceCommands.command(heard: "Unpause")?.command == .play)
    }
}

extension VoiceCommandsTests {
    static let funTimesWordsForWhatWarmGunDoes: [(String, VoiceCommand)] = [
        ("next", .next), ("next video", .next),
        ("previous", .previous), ("previous video", .previous),
        ("trash", .trash), ("trash video", .trash),
        ("lock", .lock), ("lock video", .lock),
        ("unlock", .unlock), ("unlock video", .unlock),
        ("pause", .pause), ("omni pause", .pause), ("stop", .pause),
        ("play", .play), ("resume", .play), ("un pause", .play), ("omni play", .play),
        ("action loop", .loop(.action)), ("loop action", .loop(.action)), ("loop actions", .loop(.action)),
        ("loop scene", .loop(.action)), ("loop scenes", .loop(.action)), ("lock seed", .loop(.action)),
        ("seed loop", .loop(.seed)), ("loop seed", .loop(.seed)), ("loop seeds", .loop(.seed)),
        ("lock type", .loop(.seed)),
        ("end loop", .loop(.all)), ("no loop", .loop(.all)), ("loop off", .loop(.all)),
        ("latest", .latest), ("shuffle", .shuffle),
        ("favorites", .favorites(true)), ("favorites on", .favorites(true)), ("favorites off", .favorites(false)),
        ("clips only", .types(VideoType.clips)), ("full only", .types([.fullLength])),
        ("clips and full", .types(VideoType.clips.union([.fullLength]))),
        ("full and clips", .types(VideoType.clips.union([.fullLength]))),
        ("portrait only", .shape(.portrait)), ("only portrait", .shape(.portrait)),
        ("landscape only", .shape(.landscape)), ("only landscape", .shape(.landscape)),
        ("voice off", .voiceOff), ("mic off", .voiceOff),
        ("quit", .quit),
    ]

    @Test(arguments: funTimesWordsForWhatWarmGunDoes)
    func eachOfFunTimesWordsForSomethingWarmGunDoesDoesIt(phrase: String, command: VoiceCommand) {
        #expect(VoiceCommands.command(heard: phrase) == HeardCommand(phrase: phrase, command: command))
    }

    @Test func noPhraseIsHeardThatFunTimeDoesNotAlsoHear() {
        #expect(Set(VoiceCommands.phrases.keys) == Set(Self.funTimesWordsForWhatWarmGunDoes.map(\.0)))
    }
}

extension VoiceCommandsTests {
    @Test func aCommandShowsOnScreenSpelledAsFunTimeShowsIt() {
        #expect(VoiceCommands.command(heard: "unpause")?.shown == "unpause")
        #expect(VoiceCommands.command(heard: "omni pause")?.shown == "omnipause")
        #expect(VoiceCommands.command(heard: "omni play")?.shown == "omniplay")
        #expect(VoiceCommands.command(heard: "next video")?.shown == "next video")
    }
}

extension VoiceCommandsTests {
    @Test func whilePausedOnlyPlayStopAndQuitAreHeard() {
        let heard = Self.funTimesWordsForWhatWarmGunDoes.map(\.0)
            .filter { VoiceCommands.command(heard: $0)!.heardWhilePaused }
        #expect(Set(heard) == ["play", "resume", "un pause", "omni play", "stop", "quit"])
    }
}
