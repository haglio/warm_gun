import AVFoundation
import Foundation
import WarmGunKit

@MainActor
final class PlayerEngine {
    let player = AVQueuePlayer()

    var onAdvanced: ((URL) -> Void)?
    var onProgress: ((_ seconds: Double, _ duration: Double) -> Void)?
    var onFastPlayCut: (() -> Void)?
    var onFinished: (() -> Void)?
    var onBuffering: ((Bool) -> Void)?
    var onItemFailed: ((URL) -> Void)?

    private(set) var currentURL: URL?
    private var stagedURL: URL?
    private var loop = false
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var timeObserver: Any?
    private var itemObservation: NSKeyValueObservation?
    private var rateObservation: NSKeyValueObservation?
    private var statusObservations: [NSKeyValueObservation] = []
    private var fastRate: Double?
    private var stepping: Task<Void, Never>?

    init() {
        Platform.configurePlaybackToMixWithOtherAudio()
        player.automaticallyWaitsToMinimizeStalling = false
        player.actionAtItemEnd = .advance
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { [weak self] time in
            guard let self, let item = self.player.currentItem else { return }
            let duration = item.duration.seconds
            guard duration.isFinite, duration > 0 else { return }
            self.onProgress?(time.seconds, duration)
        }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            guard let self, let item = note.object as? AVPlayerItem else { return }
            self.itemEnded(item)
        }
        failObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            guard let self, let item = note.object as? AVPlayerItem else { return }
            self.itemFailed(item)
        }
        rateObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let stalled = player.timeControlStatus == .waitingToPlayAtSpecifiedRate
            Task { @MainActor in self?.onBuffering?(stalled) }
        }
        itemObservation = player.observe(\.currentItem, options: [.old, .new]) { [weak self] _, change in
            guard let self, let old = change.oldValue ?? nil, let new = change.newValue ?? nil, old !== new else { return }
            Task { @MainActor in self.queueAdvanced(to: new) }
        }
    }

    func show(current: URL, next: URL?, loop: Bool, autoplay: Bool = true) {
        self.loop = loop
        if currentURL != current {
            cutFastPlay()
            player.removeAllItems()
            statusObservations.removeAll()
            insert(url: current)
            currentURL = current
            stagedURL = nil
        }
        stage(next)
        if autoplay { player.play() }
    }

    func pause() {
        player.pause()
    }

    func holdCurrent() {
        stage(nil)
    }

    /// AVPlayer does not resume by itself.
    func resume() {
        player.play()
    }

    func playFast(_ rate: Double) {
        guard let item = player.currentItem else { return }
        fastRate = rate
        if rate > 0 ? item.canPlayFastForward : item.canPlayFastReverse {
            player.rate = Float(rate)
        } else {
            jumpAlong(item, rate: rate)
        }
    }

    func endFastPlay(paused: Bool) {
        guard fastRate != nil else { return }
        stopFastPlay()
        paused ? player.pause() : player.play()
    }

    private func jumpAlong(_ item: AVPlayerItem, rate: Double) {
        let tick = 0.125
        player.pause()
        stepping = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.player.currentItem === item else { return }
                let duration = item.duration.seconds
                guard duration.isFinite else { return }
                let target = FastPlay.stepped(from: item.currentTime().seconds, rate: rate, after: tick, within: duration)
                await item.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                                toleranceBefore: .zero, toleranceAfter: .zero)
                self.onProgress?(target, duration)
                try? await Task.sleep(for: .seconds(tick))
            }
        }
    }

    private func stopFastPlay() {
        fastRate = nil
        stepping?.cancel()
        stepping = nil
    }

    private func cutFastPlay() {
        guard fastRate != nil else { return }
        stopFastPlay()
        player.rate = 1
        onFastPlayCut?()
    }

    func clear() {
        cutFastPlay()
        player.removeAllItems()
        statusObservations.removeAll()
        currentURL = nil
        stagedURL = nil
    }

    private func insert(url: URL) {
        let item = AVPlayerItem(url: url)
        // An AVPlayerItem that fails to load posts no end-of-play notification; its status is its only word.
        statusObservations.append(item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.itemFailed(item) }
        })
        player.insert(item, after: player.items().last)
    }

    private func stage(_ next: URL?) {
        let wanted = loop ? nil : next
        // With nothing staged, AVQueuePlayer would advance off its only item into a black empty queue.
        player.actionAtItemEnd = wanted == nil ? .none : .advance
        guard stagedURL != wanted else { return }
        for item in player.items().dropFirst() { player.remove(item) }
        stagedURL = wanted
        if let wanted, player.items().last != nil {
            insert(url: wanted)
        }
    }

    /// A late AVPlayerItem notification seeks a detached item, which is harmless.
    private func itemEnded(_ item: AVPlayerItem) {
        if let fastRate, fastRate < 0 { return }
        cutFastPlay()
        guard loop || stagedURL == nil else { return }
        if !loop { onFinished?() }
        item.seek(to: .zero, completionHandler: nil)
        player.play()
    }

    private func itemFailed(_ item: AVPlayerItem) {
        guard let asset = item.asset as? AVURLAsset else { return }
        onItemFailed?(asset.url)
    }

    private func queueAdvanced(to item: AVPlayerItem) {
        guard let asset = item.asset as? AVURLAsset, asset.url == stagedURL else { return }
        cutFastPlay()
        currentURL = stagedURL
        stagedURL = nil
        onAdvanced?(asset.url)
    }
}
