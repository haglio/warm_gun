import Foundation

public struct DownloadQueue: Sendable {
    public struct Attempt: Hashable, Sendable {
        public let path: String
        let number: Int
    }

    private struct Refusals: Sendable {
        var count: Int
        var last: Date
    }

    public private(set) var wanted: [String] = []
    private let atOnce: Int
    private let cooldown: TimeInterval
    private var running: [String: Attempt] = [:]
    private var refusals: [String: Refusals] = [:]
    private var attemptsMade = 0

    public init(atOnce: Int = 3, cooldown: TimeInterval = 8) {
        self.atOnce = atOnce
        self.cooldown = cooldown
    }

    public mutating func want(_ order: [String]) -> [Attempt] {
        wanted = order
        let dropped = running.values.filter { !order.contains($0.path) }
        for attempt in dropped { running[attempt.path] = nil }
        return dropped
    }

    public mutating func start(having kept: Set<String>, at now: Date) -> [Attempt] {
        var started: [Attempt] = []
        for path in waiting(having: kept) where running.count < atOnce && cooling(path, at: now) == nil {
            attemptsMade += 1
            let attempt = Attempt(path: path, number: attemptsMade)
            running[path] = attempt
            started.append(attempt)
        }
        return started
    }

    public mutating func fetched(_ attempt: Attempt) {
        refusals[attempt.path] = nil
        end(attempt)
    }

    public mutating func refused(_ attempt: Attempt, at now: Date) -> Int? {
        guard running[attempt.path] == attempt else { return nil }
        end(attempt)
        let count = (refusals[attempt.path]?.count ?? 0) + 1
        refusals[attempt.path] = Refusals(count: count, last: now)
        return count
    }

    public func untilNextRetry(having kept: Set<String>, at now: Date) -> TimeInterval? {
        guard running.count < atOnce else { return nil }
        return waiting(having: kept).compactMap { cooling($0, at: now) }.min()
    }

    private mutating func end(_ attempt: Attempt) {
        if running[attempt.path] == attempt { running[attempt.path] = nil }
    }

    private func waiting(having kept: Set<String>) -> [String] {
        wanted.filter { !kept.contains($0) && running[$0] == nil }
    }

    private func cooling(_ path: String, at now: Date) -> TimeInterval? {
        guard let last = refusals[path]?.last else { return nil }
        let left = cooldown - now.timeIntervalSince(last)
        return left > 0 ? left : nil
    }
}
