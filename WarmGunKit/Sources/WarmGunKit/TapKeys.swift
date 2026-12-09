import Foundation

public struct TapKeys: Equatable, Sendable {
    public enum Arrow: Sendable { case left, right, up, down }

    public let arrow: Arrow
    public let letter: Character

    public static func of(_ action: TapAction) -> TapKeys? {
        switch action {
        case .previous: TapKeys(arrow: .left, letter: "a")
        case .next: TapKeys(arrow: .right, letter: "d")
        case .trash: TapKeys(arrow: .up, letter: "w")
        case .lock: TapKeys(arrow: .down, letter: "s")
        case .center: nil
        }
    }

    public static func action(arrow: Arrow?, letter: Character?, among actions: [TapAction]) -> TapAction? {
        actions.first { action in
            guard let keys = of(action) else { return false }
            return keys.arrow == arrow || letter.map { Character($0.lowercased()) } == keys.letter
        }
    }
}
