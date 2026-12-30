import Testing
@testable import WarmGunKit

@Suite struct TrashTests {
    static let one = SavedStateTests.one, two = SavedStateTests.two

    @Test func aVideoJustSentToTrashCanBeUndoneOnce() {
        var trash = Trash()
        trash.send(Self.one)
        #expect(trash.paths == [Self.one])
        #expect(trash.justSent == Self.one)
        #expect(trash.undo() == Self.one)
        #expect(trash == Trash())
        #expect(trash.undo() == nil)
    }
}

extension TrashTests {
    @Test func aVideoThatSettledStaysInTrashAndIsHandedOverOnceToBeMoved() {
        var trash = Trash()
        trash.send(Self.one)
        #expect(trash.settle() == Self.one)
        #expect(trash.settle() == nil)
        #expect(trash.undo() == nil)
        #expect(trash.paths == [Self.one])
    }
}
