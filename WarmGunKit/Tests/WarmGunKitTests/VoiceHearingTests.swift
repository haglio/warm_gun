import Testing
@testable import WarmGunKit

@Suite struct VoiceHearingTests {
    static let words = VoiceVocabulary(screenTurns: false, quits: true)

    @Test func theFirstWordsOfWhatHeSaysAreMetWithFiguringOutWhatYouSaid() {
        var hearing = VoiceHearing()

        #expect(hearing.hear("loop", at: 10) == .figuring)
        #expect(hearing.hear("loop seeds", at: 10.3) == nil)
        #expect(VoiceHearing.figuring == "Figuring out what you said...")
    }
}

extension VoiceHearingTests {
    @Test func wordsThatStopChangingBecomeTheCommand() {
        var hearing = VoiceHearing()
        _ = hearing.hear("loop", at: 10)
        _ = hearing.hear("loop seeds", at: 10.3)

        #expect(hearing.settlesAt == 10.3 + VoiceHearing.quiet)
        #expect(hearing.settle(at: 10.3 + VoiceHearing.quiet / 2, in: Self.words) == nil)
        #expect(hearing.settle(at: 10.3 + VoiceHearing.quiet, in: Self.words)
                == .heard(HeardCommand(phrase: "loop seeds", command: .loop(.seed))))
    }
}

extension VoiceHearingTests {
    @Test func wordsThatNameNoCommandAreSaidBackAsUnrecognized() {
        var hearing = VoiceHearing()
        _ = hearing.hear("make it louder", at: 4)

        #expect(hearing.settle(at: 4 + VoiceHearing.quiet, in: Self.words) == .unrecognized("make it louder"))
        #expect(VoiceHearing.unrecognized("make it louder") == "unrecognized voice command: make it louder")
    }
}

extension VoiceHearingTests {
    @Test func onceSettledTheNextWordsBeginANewCommand() {
        var hearing = VoiceHearing()
        _ = hearing.hear("next", at: 1)
        _ = hearing.settle(at: 1 + VoiceHearing.quiet, in: Self.words)

        #expect(hearing.settlesAt == nil)
        #expect(hearing.hear("trash", at: 5) == .figuring)
        #expect(hearing.settle(at: 5 + VoiceHearing.quiet, in: Self.words)
                == .heard(HeardCommand(phrase: "trash", command: .trash)))
    }
}

extension VoiceHearingTests {
    @Test func aCommandHeardWhilePausedIsSaidBackAsIgnored() {
        let heard = Self.words.command(heard: "omni pause")!

        #expect(VoiceHearing.ignoredWhilePaused(heard) == "ignored while paused: omnipause")
    }
}

extension VoiceHearingTests {
    @Test func wordsTheRecognizerCallsFinishedSettleAtOnce() {
        var hearing = VoiceHearing()
        _ = hearing.hear("shuffle", at: 2)

        #expect(hearing.finish(in: Self.words) == .heard(HeardCommand(phrase: "shuffle", command: .shuffle)))
        #expect(hearing.finish(in: Self.words) == nil)
    }
}
