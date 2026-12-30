import Foundation

public struct TouchTrack: Sendable {
    private enum Use {
        case undecided, holding, dragging, pinching
    }

    private static let tapSlop = 10.0

    public private(set) var action: TapAction?
    private var start: ScreenPoint?
    private var began = Date.distantPast
    private var lifted = false
    private var use = Use.undecided
    private var moved = ScreenSize.zero
    private var pinchedAt: ScreenPoint?
    private var pinchedTo = 1.0

    public init() {}

    public var countsAsATap: Bool { use != .dragging && use != .pinching }

    public mutating func arrives(at start: ScreenPoint, on action: TapAction?, when now: Date) -> Bool {
        guard lifted || start != self.start else { return false }
        self = TouchTrack()
        (self.start, self.action, began) = (start, action, now)
        return true
    }

    public mutating func drag(by whole: ScreenSize, zoomedIn: Bool, playingFast: Bool) -> ScreenSize? {
        if use == .undecided {
            if playingFast {
                use = .holding
            } else if zoomedIn, Self.isPastTheSlop(whole) {
                use = .dragging
            }
        }
        guard use == .dragging else { return nil }
        defer { moved = whole }
        return ScreenSize(width: whole.width - moved.width, height: whole.height - moved.height)
    }

    public mutating func lift(after whole: ScreenSize, at now: Date) -> PressPhase {
        lifted = true
        return countsAsATap && !Self.isPastTheSlop(whole) ? .released(after: now.timeIntervalSince(began)) : .dropped
    }

    public mutating func takenAway(since began: Date) -> Bool {
        guard !lifted, began == self.began else { return false }
        lifted = true
        return true
    }

    public mutating func pinch(at spot: ScreenPoint, to scale: Double) -> Double {
        let before = spot == pinchedAt ? pinchedTo : 1
        (use, pinchedAt, pinchedTo) = (.pinching, spot, scale)
        return scale / before
    }

    public mutating func endPinch() {
        pinchedAt = nil
    }

    private static func isPastTheSlop(_ whole: ScreenSize) -> Bool {
        hypot(whole.width, whole.height) > tapSlop
    }
}
