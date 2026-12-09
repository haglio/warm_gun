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
    private var fast: FastHold?
    private var driving: Task<Void, Never>?
    private var flickRate: Float?

    private struct FastHold {
        let rate: Double
        let paused: Bool
    }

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

    func show(current: URL, next: URL?, loop: Bool, autoplay: Bool = true, pacedAsAFlick: Bool = false) {
        self.loop = loop
        if currentURL != current {
            cutFastPlay()
            player.removeAllItems()
            statusObservations.removeAll()
            let item = insert(url: current)
            currentURL = current
            stagedURL = nil
            pace(item, asAFlick: pacedAsAFlick)
        }
        stage(next)
        if autoplay && fast == nil { playOn() }
    }

    func pause() {
        player.pause()
    }

    func holdCurrent() {
        stage(nil)
    }

    /// AVPlayer does not resume by itself.
    func resume() {
        playOn()
    }

    func playFast(_ rate: Double, paused: Bool) {
        guard let item = player.currentItem else { return }
        fast = FastHold(rate: rate, paused: paused)
        player.actionAtItemEnd = endAction(staging: stagedURL)
        driving = Task { [weak self] in await self?.drive(item, rate: rate) }
    }

    func endFastPlay(paused: Bool) {
        guard fast != nil else { return }
        stopFastPlay()
        paused ? player.pause() : playOn()
    }

    private func drive(_ item: AVPlayerItem, rate startRate: Double) async {
        let clock = ContinuousClock()
        let heldSince = clock.now
        let direction: Double = startRate < 0 ? -1 : 1
        var last = heldSince
        var planned = item.currentTime().seconds
        while !Task.isCancelled, player.currentItem === item {
            let now = clock.now
            let elapsed = (now - last) / .seconds(1)
            last = now
            let rate = direction * FastPlay.rate(heldFor: (now - heldSince) / .seconds(1))
            let duration = item.duration.seconds
            let move = FastPlay.move(ready: item.status == .readyToPlay,
                                     canPlayFast: rate > 0 ? item.canPlayFastForward : item.canPlayFastReverse,
                                     playingAt: Double(player.rate), wanted: rate,
                                     from: item.currentTime().seconds)
            switch move {
            case .keepGoing:
                planned = item.currentTime().seconds
            case .play:
                player.rate = Float(rate)
            case .waitAtStart:
                player.pause()
                await item.seek(to: .zero)
            case .step where duration.isFinite:
                player.pause()
                planned = FastPlay.stepped(from: planned, rate: rate, after: elapsed, within: duration)
                if rate > 0, planned >= duration {
                    playOn()
                    return
                }
                await seekToTheKeyframe(of: item, at: planned, rate: rate)
                onProgress?(planned, duration)
            case .step:
                break
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    private func seekToTheKeyframe(of item: AVPlayerItem, at seconds: Double, rate: Double) async {
        let behind = rate < 0 ? CMTime.positiveInfinity : .zero
        let ahead = rate < 0 ? CMTime.zero : .positiveInfinity
        await item.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: behind, toleranceAfter: ahead)
    }

    private func stopFastPlay() {
        fast = nil
        driving?.cancel()
        driving = nil
        player.actionAtItemEnd = endAction(staging: stagedURL)
    }

    private func cutFastPlay() {
        guard let cut = fast else { return }
        stopFastPlay()
        if cut.paused { player.pause() } else { playOn() }
        onFastPlayCut?()
    }

    func clear() {
        cutFastPlay()
        player.removeAllItems()
        statusObservations.removeAll()
        currentURL = nil
        stagedURL = nil
    }

    @discardableResult
    private func insert(url: URL) -> AVPlayerItem {
        let item = AVPlayerItem(url: url)
        // An AVPlayerItem that fails to load posts no end-of-play notification; its status is its only word.
        statusObservations.append(item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.itemFailed(item) }
        })
        player.insert(item, after: player.items().last)
        return item
    }

    private func pace(_ item: AVPlayerItem, asAFlick flick: Bool) {
        flickRate = nil
        player.defaultRate = 1
        guard flick else { return }
        Task { [weak self] in
            guard let length = try? await item.asset.load(.duration) else { return }
            while item.status == .unknown { try? await Task.sleep(for: .milliseconds(20)) }
            guard let self, self.player.currentItem === item, item.status == .readyToPlay else { return }
            let rate = Float(FlickPace.rate(forFlickLasting: length.seconds))
            self.player.defaultRate = rate
            self.flickRate = rate
            let playing = self.player.rate != 0
            await self.seekToTheLastFrame(of: item)
            if playing, self.fast == nil { self.playOn() }
        }
    }

    private var playsBackward: Bool {
        flickRate != nil && player.currentItem?.canPlayReverse == true
    }

    private func playOn() {
        guard playsBackward, let flickRate else { player.play(); return }
        player.rate = -flickRate
    }

    private func seekToTheLastFrame(of item: AVPlayerItem) async {
        await item.seek(to: item.duration, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    /// AVQueuePlayer counts reaching the start backward as an end, and an end with nothing staged empties the queue.
    private func endAction(staging next: URL?) -> AVPlayer.ActionAtItemEnd {
        next == nil || (fast?.rate ?? 0) < 0 ? .none : .advance
    }

    private func stage(_ next: URL?) {
        let wanted = loop ? nil : next
        player.actionAtItemEnd = endAction(staging: wanted)
        guard stagedURL != wanted else { return }
        for item in player.items().dropFirst() { player.remove(item) }
        stagedURL = wanted
        if let wanted, player.items().last != nil {
            insert(url: wanted)
        }
    }

    /// A late AVPlayerItem notification seeks a detached item, which is harmless.
    private func itemEnded(_ item: AVPlayerItem) {
        if let fast, fast.rate < 0 { return }
        let paused = fast?.paused ?? false
        cutFastPlay()
        guard loop || stagedURL == nil else { return }
        if !loop { onFinished?() }
        if playsBackward {
            Task { [weak self] in
                await self?.seekToTheLastFrame(of: item)
                if !paused { self?.playOn() }
            }
            return
        }
        item.seek(to: .zero, completionHandler: nil)
        if !paused { player.play() }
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
