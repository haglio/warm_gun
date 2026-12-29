import AVFoundation
import Foundation
import WarmGunKit

@MainActor
final class PlayerEngine {
    let stack = VideoStack()

    var onSwapped: (() -> Void)?
    var onProgress: ((_ seconds: Double, _ duration: Double) -> Void)?
    var onFastPlayCut: (() -> Void)?
    var onFinished: (() -> Void)?
    var onBuffering: ((Bool) -> Void)?
    var onItemFailed: ((String) -> Void)?

    private var swap = VideoSwap()
    private var front: LoadedVideo?
    private var back: LoadedVideo?
    private(set) var playing = false
    private var fastRate: Double?
    private var driving: Task<Void, Never>?

    init() {
        Platform.configurePlaybackToMixWithOtherAudio()
        stack.spreadOfTheFront = { [weak self] screen in
            self?.spreadOfTheFront(on: screen) ?? CGRect(origin: .zero, size: screen)
        }
    }

    var onScreen: String? { swap.onScreen?.path }
    var isPlaying: Bool { front?.player.timeControlStatus == .playing }
    var seconds: Double { front?.item.currentTime().seconds ?? .nan }
    var duration: Double { front?.item.duration.seconds ?? .nan }

    func loaded(_ path: String) -> PlayableVideo? {
        [swap.onScreen, swap.coming].compactMap { $0 }.first { $0.path == path }
    }

    func show(_ current: PlayableVideo, then next: PlayableVideo?, repeats: Bool, keepingThePrevious: Bool) {
        swap.show(current, then: next, repeats: repeats, keepingThePrevious: keepingThePrevious)
        carryOut()
    }

    func waitForADownload(keepingThePrevious: Bool) {
        swap.waitForADownload(keepingThePrevious: keepingThePrevious)
        carryOut()
    }

    func clear() {
        swap = VideoSwap()
        carryOut()
    }

    var zoomedIn: Bool { swap.zoom.isIn }

    func pinch(by scale: Double, at spot: ScreenPoint) {
        guard let front else { return }
        swap.zoom = swap.zoom.pinched(by: scale, at: spot, over: front.fit(on: stack.bounds.size))
        stack.setNeedsLayout()
    }

    func drag(by moved: ScreenSize) {
        guard let front else { return }
        swap.zoom = swap.zoom.dragged(by: moved, over: front.fit(on: stack.bounds.size))
        stack.setNeedsLayout()
    }

    private func spreadOfTheFront(on screen: CGSize) -> CGRect? {
        guard let fit = front?.fit(on: screen) else { return nil }
        swap.zoom = swap.zoom.keptOnScreen(over: fit)
        return CGRect(swap.zoom.screenSpread(over: fit))
    }

    func pause() {
        playing = false
        front?.player.pause()
    }

    func resume() {
        playing = true
        if fastRate == nil { front?.play() }
    }

    func playFast(_ rate: Double) {
        guard let front else { return }
        fastRate = rate
        driving = Task { [weak self] in await self?.drive(front, rate: rate) }
    }

    func endFastPlay() {
        guard fastRate != nil else { return }
        stopFastPlay()
        playing ? front?.play() : front?.player.pause()
    }

    private func drive(_ loaded: LoadedVideo, rate startRate: Double) async {
        let (item, player) = (loaded.item, loaded.player)
        let clock = ContinuousClock()
        let heldSince = clock.now
        let direction: Double = startRate < 0 ? -1 : 1
        var last = heldSince
        var planned = item.currentTime().seconds
        while !Task.isCancelled, front === loaded {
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
                    loaded.play()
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
        fastRate = nil
        driving?.cancel()
        driving = nil
    }

    private func cutFastPlay() {
        guard fastRate != nil else { return }
        stopFastPlay()
        onFastPlayCut?()
    }

    private func carryOut() {
        if front?.video.path != swap.onScreen?.path {
            cutFastPlay()
            front?.unload()
            front = back?.video.path == swap.onScreen?.path ? back : nil
            if front != nil { back = nil }
            if playing { front?.play() }
            onBuffering?(front?.isStalled ?? false)
        }
        if back?.video.path != swap.coming?.path {
            back?.unload()
            back = swap.coming.map { video in
                LoadedVideo(video) { [weak self] loaded, news in self?.heard(news, from: loaded) }
            }
        }
        stack.put(front?.layer, over: back?.layer)
    }

    private func heard(_ news: LoadedVideo.News, from loaded: LoadedVideo) {
        guard loaded === front || loaded === back else { return }
        switch news {
        case .readyToStart:
            swap.ready(loaded.video.path)
            carryOut()
            onSwapped?()
        case .failed:
            swap.lost(loaded.video.path)
            carryOut()
            onItemFailed?(loaded.video.path)
        case .ended where loaded === front: ended(loaded)
        case .stalled(let stalled) where loaded === front: onBuffering?(stalled)
        case .progress(let seconds, let duration) where loaded === front: onProgress?(seconds, duration)
        case .ended, .stalled, .progress: break
        }
    }

    private func ended(_ loaded: LoadedVideo) {
        if let fastRate, fastRate < 0 { return }
        cutFastPlay()
        let movesOn = swap.ended()
        carryOut()
        if front === loaded { loaded.startOver(playing: playing) }
        if movesOn { onFinished?() }
    }
}
