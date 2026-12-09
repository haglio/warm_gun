import Testing
@testable import WarmGunKit

@Suite struct TapKeysTests {
    @Test func eachEdgeHasAnArrowAndALetterAndTheCenterHasNone() {
        #expect(TapKeys.of(.previous) == TapKeys(arrow: .left, letter: "a"))
        #expect(TapKeys.of(.next) == TapKeys(arrow: .right, letter: "d"))
        #expect(TapKeys.of(.trash) == TapKeys(arrow: .up, letter: "w"))
        #expect(TapKeys.of(.lock) == TapKeys(arrow: .down, letter: "s"))
        #expect(TapKeys.of(.center) == nil)
    }
}

extension TapKeysTests {
    @Test func aKeyFindsItsActionAmongTheOnesAsked() {
        #expect(TapKeys.action(arrow: .right, letter: nil, among: [.previous, .next]) == .next)
        #expect(TapKeys.action(arrow: nil, letter: "A", among: [.previous, .next]) == .previous)
        #expect(TapKeys.action(arrow: .up, letter: nil, among: [.previous, .next]) == nil)
    }
}
