import Foundation

public enum PressPhase: Equatable, Sendable {
    case pressed, released(after: TimeInterval), dropped
}

public enum PressEnd: Equatable, Sendable {
    case tap(TapAction)
    case none
}

public struct HeldPress: Sendable {
    public static let holdAfter: TimeInterval = 0.3
    public static let holdable = TapAction.allCases.filter { direction(of: $0) != nil }

    public let action: TapAction
    private let holdsFrom: Date
    private var becameAHold = false
    private var spent = false

    public init(action: TapAction, at: Date) {
        self.action = action
        holdsFrom = at.addingTimeInterval(Self.holdAfter)
    }

    public mutating func held(at now: Date) -> Double? {
        guard !spent, let direction = Self.direction(of: action),
              now >= holdsFrom else { return nil }
        becameAHold = true
        return direction * FastPlay.rate(heldFor: 0)
    }

    public mutating func videoChanged() {
        spent = becameAHold
    }

    public func ended(_ phase: PressPhase) -> PressEnd {
        guard case .released(let seconds) = phase else { return .none }
        return !becameAHold || seconds < Self.holdAfter ? .tap(action) : .none
    }

    private static func direction(of action: TapAction) -> Double? {
        switch action {
        case .previous: -1
        case .next: 1
        case .trash, .lock, .center: nil
        }
    }
}
