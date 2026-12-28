import Testing
@testable import WarmGunKit

@MainActor
@Suite struct OneAtATimeTests {
    @Test func whatIsAskedForWhileItRunsIsDoneOnceMoreAfterwardsHoweverOftenItWasAsked() async {
        let looks = OneAtATime()
        var said: [String] = []
        await looks.run {
            said.append("began")
            if said.count == 1 {
                for _ in 0..<3 { await looks.run { said.append("never beside the first") } }
            }
            said.append("ended")
        }
        #expect(said == ["began", "ended", "began", "ended"])
    }

    @Test func itRunsAgainWhenAskedAfterItHasEnded() async {
        let looks = OneAtATime()
        var runs = 0
        await looks.run { runs += 1 }
        await looks.run { runs += 1 }
        #expect(runs == 2)
    }
}
