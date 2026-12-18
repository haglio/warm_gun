import Testing
@testable import WarmGunKit

@Suite struct VoiceCommandsTests {
    static let onTheMac = VoiceVocabulary(quits: true)
    static let onThePhone = VoiceVocabulary(quits: false)

    @Test func aSpokenWordNamesItsCommandWhateverItsCapitalsAndPunctuation() {
        #expect(Self.onTheMac.command(heard: "Next.")?.command == .next)
        #expect(Self.onTheMac.command(heard: "  TRASH ")?.command == .trash)
    }
}

extension VoiceCommandsTests {
    @Test func aWordFunTimeHearsAsTwoIsHeardWrittenAsOne() {
        #expect(Self.onTheMac.command(heard: "un pause")?.command == .play)
        #expect(Self.onTheMac.command(heard: "Unpause")?.command == .play)
    }
}

extension VoiceCommandsTests {
    static let funTimesWordsForWhatWarmGunDoes: [(String, VoiceCommand)] = [
        ("next", .next), ("next video", .next),
        ("previous", .previous), ("previous video", .previous),
        ("trash", .trash), ("trash video", .trash),
        ("lock", .lock), ("lock video", .lock),
        ("unlock", .unlock), ("unlock video", .unlock),
        ("pause", .pause), ("omni pause", .pause), ("stop", .pause), ("relief omni pause", .pause),
        ("play", .play), ("resume", .play), ("un pause", .play), ("omni play", .play),
        ("action loop", .loop(.action)), ("loop action", .loop(.action)), ("loop actions", .loop(.action)),
        ("loop scene", .loop(.action)), ("loop scenes", .loop(.action)), ("lock seed", .loop(.action)),
        ("seed loop", .loop(.seed)), ("loop seed", .loop(.seed)), ("loop seeds", .loop(.seed)),
        ("lock type", .loop(.seed)),
        ("end loop", .loop(.all)), ("no loop", .loop(.all)), ("loop off", .loop(.all)),
        ("no filter", .noFilter), ("filter off", .noFilter), ("clear filter", .noFilter),
        ("show everything", .noFilter),
        ("lock action", .actionOnScreen), ("action lock", .actionOnScreen), ("filter", .actionOnScreen),
        ("kino", .flicks(false)), ("kino mode", .flicks(false)),
        ("kenna", .flicks(false)), ("kenna mode", .flicks(false)),
        ("genau", .flicks(true)), ("genau mode", .flicks(true)), ("go now", .flicks(true)), ("go now mode", .flicks(true)),
        ("canal", .flicks(true)), ("canal mode", .flicks(true)),
        ("good night", .flicks(true)), ("good night mode", .flicks(true)),
        ("videos", .press(.videos)),
        ("ai", .press(.ai)), ("non ai", .press(.nonAI)), ("clips", .press(.length(VideoType.clips))), ("full", .press(.length([.fullLength]))),
        ("all", .loop(.all)), ("loop one", .loop(.single)), ("loop 1", .loop(.single)),
        ("action", .loop(.action)), ("seed", .loop(.seed)),
        ("portrait", .press(.geometry(.portrait))), ("landscape", .press(.geometry(.landscape))),
        ("latest", .latest), ("shuffle", .shuffle),
        ("favorites", .press(.favorites)), ("favorites on", .favorites(true)), ("favorites off", .favorites(false)),
        ("clips only", .lengths(VideoType.clips)), ("full only", .lengths([.fullLength])),
        ("clips and full", .lengths(VideoType.clips.union([.fullLength]))),
        ("full and clips", .lengths(VideoType.clips.union([.fullLength]))),
        ("portrait only", .geometries([.portrait])), ("only portrait", .geometries([.portrait])),
        ("landscape only", .geometries([.landscape])), ("only landscape", .geometries([.landscape])),
        ("portrait and landscape", .geometries([.portrait, .landscape])),
        ("landscape and portrait", .geometries([.portrait, .landscape])),
        ("voice off", .voiceOff), ("mic off", .voiceOff),
        ("quit", .quit),
    ]

    @Test(arguments: funTimesWordsForWhatWarmGunDoes)
    func eachOfFunTimesWordsForSomethingWarmGunDoesDoesIt(phrase: String, command: VoiceCommand) {
        #expect(Self.onTheMac.command(heard: phrase) == HeardCommand(phrase: phrase, command: command))
    }

    @Test func noPhraseIsHeardButFunTimesAndApplesHearingsOfThem() {
        #expect(Set(Self.onTheMac.everyPhrase) == Set(Self.funTimesWordsForWhatWarmGunDoes.map(\.0)))
    }
}

extension VoiceCommandsTests {
    @Test func aPhoneCannotQuitSoItHearsNoWordForIt() {
        #expect(Self.onThePhone.command(heard: "quit") == nil)
        #expect(Self.onThePhone.command(heard: "next")?.command == .next)
        #expect(Self.onThePhone.command(heard: "portrait and landscape")?.command == .geometries([.portrait, .landscape]))
    }
}

extension VoiceCommandsTests {
    @Test func anActionsNameOnItsOwnTogglesItsButton() {
        let vocabulary = VoiceVocabulary(labels: ["Dancing", "Hula Hoop"], quits: true)

        #expect(vocabulary.command(heard: "dancing") == HeardCommand(phrase: "dancing", command: .press(.action("Dancing"))))
        #expect(vocabulary.command(heard: "hula hoop")?.command == .press(.action("Hula Hoop")))
    }

    @Test func anActionNamedLikeACommandKeepsTheCommand() {
        let vocabulary = VoiceVocabulary(labels: ["Shuffle"], quits: true)

        #expect(vocabulary.command(heard: "shuffle")?.command == .shuffle)
    }
}

extension VoiceCommandsTests {
    @Test func aCommandShowsOnScreenSpelledAsFunTimeShowsIt() {
        #expect(Self.onTheMac.command(heard: "unpause")?.shown == "unpause")
        #expect(Self.onTheMac.command(heard: "omni pause")?.shown == "omnipause")
        #expect(Self.onTheMac.command(heard: "relief omni pause")?.shown == "relief omnipause")
        #expect(Self.onTheMac.command(heard: "next video")?.shown == "next video")
        #expect(Self.onTheMac.command(heard: "go now mode")?.shown == "genau mode")
        #expect(Self.onTheMac.command(heard: "Canal")?.shown == "genau")
        #expect(Self.onTheMac.command(heard: "loop one")?.shown == "loop 1")
        #expect(Self.onTheMac.command(heard: "Kenna")?.shown == "kino")
        #expect(Self.onTheMac.command(heard: "Good night.")?.shown == "genau")
    }
}

extension VoiceCommandsTests {
    @Test func whilePausedOnlyPlayStopAndQuitAreHeard() {
        let heard = Self.funTimesWordsForWhatWarmGunDoes.map(\.0)
            .filter { Self.onTheMac.command(heard: $0)!.heardWhilePaused }
        #expect(Set(heard) == ["play", "resume", "un pause", "omni play", "stop", "relief omni pause", "quit"])
    }
}

extension VoiceCommandsTests {
    @Test func theWordOnTheFlicksButtonPressesIt() {
        let vocabulary = VoiceVocabulary(flickWord: "Wiggles", quits: true)

        #expect(vocabulary.command(heard: "wiggles") == HeardCommand(phrase: "wiggles", command: .press(.flicks)))
    }

    @Test func aPhoneHearsTheWordsOnItsGeometryButtonsAsTheMacDoes() {
        #expect(Self.onThePhone.command(heard: "portrait")?.command == .press(.geometry(.portrait)))
        #expect(Self.onThePhone.command(heard: "landscape")?.command == .press(.geometry(.landscape)))
    }

    @Test func noWordWithAnAIWrittenInItIsMistakenForAnother() {
        #expect(Self.onTheMac.command(heard: "A.I.")?.command == .press(.ai))
        #expect(Self.onTheMac.command(heard: "Non-AI")?.command == .press(.nonAI))
    }
}
