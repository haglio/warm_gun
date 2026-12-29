import AVFoundation
import WarmGunKit

@MainActor
final class LoadedVideo {
    enum News {
        case readyToStart, ended, failed
        case stalled(Bool)
        case progress(seconds: Double, duration: Double)
    }

    let video: PlayableVideo
    let item: AVPlayerItem
    let player: AVPlayer
    let layer: AVPlayerLayer
    private let tell: (LoadedVideo, News) -> Void
    private var watches: [NSKeyValueObservation] = []
    private var endings: [NSObjectProtocol] = []
    private var clock: Any?
    private var readyToStart = false
    private var atItsStart = false
    private var flickRate: Float?

    init(_ video: PlayableVideo, tell: @escaping (LoadedVideo, News) -> Void) {
        self.video = video
        self.tell = tell
        item = AVPlayerItem(url: video.url)
        player = AVPlayer(playerItem: item)
        player.automaticallyWaitsToMinimizeStalling = false
        player.actionAtItemEnd = .none
        layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        layer.backgroundColor = CGColor(gray: 0, alpha: 1)
        watch()
        Task { await goToTheStart() }
    }

    private func watch() {
        watches = [
            item.observe(\.status) { [weak self] _, _ in Task { @MainActor in self?.statusChanged() } },
            item.observe(\.presentationSize) { [weak self] _, _ in Task { @MainActor in self?.look() } },
            layer.observe(\.isReadyForDisplay) { [weak self] _, _ in Task { @MainActor in self?.look() } },
            player.observe(\.timeControlStatus) { [weak self] _, _ in Task { @MainActor in self?.stallingChanged() } },
        ]
        endings = [(Notification.Name.AVPlayerItemDidPlayToEndTime, News.ended),
                   (.AVPlayerItemFailedToPlayToEndTime, .failed)].map { name, news in
            NotificationCenter.default.addObserver(forName: name, object: item, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.say(news) }
            }
        }
        clock = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
                                               queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.ticked(time.seconds) }
        }
    }

    func unload() {
        watches = []
        for ending in endings { NotificationCenter.default.removeObserver(ending) }
        endings = []
        if let clock { player.removeTimeObserver(clock) }
        clock = nil
        player.replaceCurrentItem(with: nil)
    }

    var isStalled: Bool { player.timeControlStatus == .waitingToPlayAtSpecifiedRate }

    func fit(on screen: CGSize) -> VideoFit { VideoFit(screen: ScreenSize(screen), video: ScreenSize(item.presentationSize)) }

    func play() {
        guard let flickRate, item.canPlayReverse else { player.play(); return }
        player.rate = -flickRate
    }

    func startOver(playing: Bool) {
        Task {
            await item.seek(to: startingPoint, toleranceBefore: .zero, toleranceAfter: .zero)
            if playing { play() }
        }
    }

    private var startingPoint: CMTime { flickRate != nil && item.canPlayReverse ? item.duration : .zero }

    private func goToTheStart() async {
        if LibraryPaths.isGenauFlick(video.path), let length = try? await item.asset.load(.duration) {
            while item.status == .unknown, player.currentItem != nil { try? await Task.sleep(for: .milliseconds(20)) }
            let rate = Float(FlickPace.rate(forFlickLasting: length.seconds))
            player.defaultRate = rate
            flickRate = rate
            await item.seek(to: startingPoint, toleranceBefore: .zero, toleranceAfter: .zero)
        }
        atItsStart = true
        look()
    }

    private func look() {
        guard !readyToStart, atItsStart, item.status == .readyToPlay, item.presentationSize != .zero,
              layer.isReadyForDisplay else { return }
        readyToStart = true
        say(.readyToStart)
    }

    private func statusChanged() {
        if item.status == .failed { say(.failed) }
        look()
    }

    private func stallingChanged() {
        say(.stalled(isStalled))
    }

    private func ticked(_ seconds: Double) {
        let duration = item.duration.seconds
        guard duration.isFinite, duration > 0 else { return }
        say(.progress(seconds: seconds, duration: duration))
    }

    private func say(_ news: News) {
        tell(self, news)
    }
}
