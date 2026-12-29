import Foundation

public struct PlayableVideo: Equatable, Sendable {
    public let path: String
    public let url: URL

    public init(path: String, url: URL) {
        self.path = path
        self.url = url
    }
}

public struct VideoSwap: Equatable, Sendable {
    public private(set) var onScreen: PlayableVideo?
    public private(set) var coming: PlayableVideo?
    private var afterThat: PlayableVideo?
    private var comingIsReady = false
    private var waiting = false
    private var repeats = false

    public init() {}

    public mutating func show(_ current: PlayableVideo, then next: PlayableVideo?, repeats: Bool = false) {
        self.repeats = repeats
        let next = repeats || next?.path == current.path ? nil : next
        guard onScreen?.path != current.path else {
            waiting = false
            prepare(next)
            return
        }
        waiting = true
        prepare(current)
        afterThat = next
        swapIfReady()
    }

    public mutating func waitForADownload() {
        waiting = true
        prepare(nil)
    }

    public mutating func ready(_ path: String) {
        guard coming?.path == path else { return }
        comingIsReady = true
        swapIfReady()
    }

    public mutating func ended() -> Bool {
        guard !waiting, !repeats else { return false }
        waiting = true
        swapIfReady()
        return true
    }

    private mutating func prepare(_ video: PlayableVideo?) {
        guard coming?.path != video?.path else { return }
        coming = video
        comingIsReady = false
    }

    private mutating func swapIfReady() {
        guard waiting, comingIsReady else { return }
        onScreen = coming
        waiting = false
        prepare(afterThat)
    }
}
