import Foundation
import WarmGunKit

actor Prefetcher {
    enum Event: Sendable {
        case ready(String)
        case failed(String, attempts: Int, loginRequired: Bool)
        case evicted([String])
    }

    private let client: PCloudClient
    private let cache: VideoCache
    private var links = LinkCache()
    private var videos: [String: Video] = [:]
    private var planGeneration = 0
    private var queue = DownloadQueue()
    private var downloads: [DownloadQueue.Attempt: Task<Void, Never>] = [:]
    private var retry: Task<Void, Never>?
    private let capBytes: Int64
    private let continuation: AsyncStream<Event>.Continuation
    let events: AsyncStream<Event>

    init(client: PCloudClient, cache: VideoCache, capBytes: Int64) {
        self.client = client
        self.cache = cache
        self.capBytes = capBytes
        var continuation: AsyncStream<Event>.Continuation!
        events = AsyncStream { continuation = $0 }
        self.continuation = continuation
    }

    func replan(_ order: [Video], generation: Int) async {
        guard generation >= planGeneration else { return }
        planGeneration = generation
        videos = Dictionary(uniqueKeysWithValues: order.map { ($0.path, $0) })
        for dropped in queue.want(order.map(\.path)) {
            downloads.removeValue(forKey: dropped)?.cancel()
        }
        await pump()
    }

    func streamURL(for video: Video) async throws -> URL {
        try await link(for: video)
    }

    private func pump() async {
        let cached = await cache.cachedPaths()
        let now = Date()
        for attempt in queue.start(having: cached, at: now) {
            let video = videos[attempt.path]!
            downloads[attempt] = Task { [weak self] in _ = await self?.fetch(video, attempt) }
        }
        retry?.cancel()
        retry = queue.untilNextRetry(having: cached, at: now).map { wait in
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled else { return }
                await self?.pump()
            }
        }
    }

    private func fetch(_ video: Video, _ attempt: DownloadQueue.Attempt) async {
        do {
            try await fetchOnce(video, retryOnStaleLink: true)
            queue.fetched(attempt)
            continuation.yield(.ready(video.path))
            await evict()
        } catch {
            if let attempts = queue.refused(attempt, at: Date()) {
                let loginRequired = (error as? PCloudError)?.isLoginRequired ?? false
                continuation.yield(.failed(video.path, attempts: attempts, loginRequired: loginRequired))
            }
        }
        downloads[attempt] = nil
        await pump()
    }

    enum FetchFailure: Error, LocalizedError {
        case wrongSize(got: Int64, expected: Int64)
        var errorDescription: String? {
            switch self {
            case .wrongSize(let got, let expected):
                return "Downloaded \(got) bytes where the index says \(expected) — not the video (a captive portal?)"
            }
        }
    }

    /// An expired pCloud link answers 4xx.
    private func fetchOnce(_ video: Video, retryOnStaleLink: Bool) async throws {
        let url = try await link(for: video)
        do {
            let tmp = try await client.download(url)
            try Task.checkCancellation()
            // A 200 of any other length is a captive portal or a proxy page off travel wifi.
            let got = (try? FileManager.default.attributesOfItem(atPath: tmp.path)[.size] as? Int64) ?? -1
            guard got == video.size else {
                try? FileManager.default.removeItem(at: tmp)
                throw FetchFailure.wrongSize(got: got, expected: video.size)
            }
            try await cache.store(temporary: tmp, for: video.path)
        } catch PCloudClient.Failure.http(let code) where retryOnStaleLink && (400..<500).contains(code) {
            links.forget(video.fileID)
            try await fetchOnce(video, retryOnStaleLink: false)
        }
    }

    private func link(for video: Video) async throws -> URL {
        if let url = links.url(for: video.fileID, now: Date()) { return url }
        let response = try await client.fileLink(fileID: video.fileID)
        guard let url = response.url else { throw PCloudClient.Failure.noLink }
        links.store(url: url, for: video.fileID, expires: response.expires)
        return url
    }

    private func evict() async {
        let cached = await cache.cachedFiles()
        let doomed = PrefetchPlanner.evictions(cached: cached, keep: Set(queue.wanted), capBytes: capBytes)
        if !doomed.isEmpty {
            await cache.remove(doomed)
            continuation.yield(.evicted(doomed))
        }
    }
}
