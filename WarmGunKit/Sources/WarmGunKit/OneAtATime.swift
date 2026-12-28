import Foundation

@MainActor
public final class OneAtATime {
    private var running = false
    private var wanted = false

    public init() {}

    public func run(_ work: @MainActor () async -> Void) async {
        wanted = true
        guard !running else { return }
        running = true
        while wanted {
            wanted = false
            await work()
        }
        running = false
    }
}
