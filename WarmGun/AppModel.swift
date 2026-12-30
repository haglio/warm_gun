import Foundation
import WarmGunKit

@MainActor
final class AppModel: ObservableObject {
    enum Phase: Equatable {
        case needsLogin
        case needsLibrary
        case indexing
        case ready
        case failed
    }

    struct FastPlayReadout: Equatable {
        let backward: Bool
        var text: String
    }

    struct Message: Equatable {
        let id = UUID()
        let text: String
        let favorite: Bool
    }

    @Published var settings: Settings {
        didSet { settings.save() }
    }
    @Published private(set) var phase: Phase = .needsLogin
    @Published private(set) var catalog: Catalog?
    @Published private(set) var session = Session(playlist: [])
    @Published private(set) var favorites = Favorites()
    @Published private(set) var trash = Trash()
    @Published private(set) var loopMode: LoopMode = .all
    @Published private(set) var trashedEmpty = false

    @Published private var groupIndex = GroupIndex(videos: [], sidecars: [:], filed: nil)
    @Published private var namesAndGroups: VideoNamesAndGroups?
    private var weights = WatchWeights()
    private var corpus = SidecarCorpus()
    private let libraryLooks = OneAtATime()
    private let recordLooks = OneAtATime()
    private let cloudSyncs = OneAtATime()
    private var arrivals = Arrivals()
    private var recordAttempts = 0
    private var recordRetry: Task<Void, Never>?
    private var listedFolders: [String] = []
    @Published private(set) var message: Message?
    @Published private(set) var paused = false
    @Published private(set) var fastPlay: FastPlayReadout?
    private var undoTimer: Task<Void, Never>?
    private var heldPress: HeldPress?
    private var holdTimer: Task<Void, Never>?
    @Published private(set) var listening = false
    @Published private(set) var buffering = false
    private var bufferingTask: Task<Void, Never>?
    @Published private(set) var waitingFor: String?
    private var cached: Set<String> = []
    @Published private(set) var lastProblem: String?
    @Published private(set) var loginForm = LoginState()

    private let engine = PlayerEngine()
    var videoStack: VideoStack { engine.stack }
    private let cache: VideoCache
    private let stateDirectory: URL
    let overlay: ContentOverlay
    private var client: PCloudClient?
    private var prefetcher: Prefetcher?
    private var eventPump: Task<Void, Never>?
    private var tracker = WatchTracker()
    private var flickClock = FlickClock()
    private var flickTicker: Task<Void, Never>?
    @Published private(set) var showing: String?
    private var planGeneration = 0
    @Published private var fetchFailures = FetchFailures()
    var holding: Bool { fetchFailures.holding }
    private var streamRefusals: [String: Int] = [:]
    private var streamRetry: Task<Void, Never>?
    @Published private(set) var streamRetrying: String?
    private var streamAsking: String?
    private var overlayProblem: String?
    private var persistTask: Task<Void, Never>?
    private var videosByPath: [String: Video] = [:]
    private var rng = SystemRandomNumberGenerator()
    private var keepsThePrevious = true
    private var messageTask: Task<Void, Never>?
    private let listener = VoiceListener()
    private var hearing = VoiceHearing()
    private var voiceAim: String?
    private var seenWhenSaid: String?
    private var pausedWhenSaid = false
    private var voiceStarting = false
    private var onScreen = true
    private var settling: Task<Void, Never>?
    private var launched = false
    private var stateLoaded = false

    init(stateDirectory: URL = AppModel.defaultStateDirectory, cache: VideoCache? = nil) {
        if let url = Bundle.main.url(forResource: "content.local", withExtension: "json") {
            do {
                overlay = try JSONDecoder().decode(ContentOverlay.self, from: Data(contentsOf: url))
            } catch {
                overlay = .empty
                overlayProblem = "Content overlay unreadable"
            }
        } else {
            overlay = .empty
        }
        self.stateDirectory = stateDirectory
        self.cache = cache ?? VideoCache(directory: VideoCache.defaultDirectory)
        settings = Settings.load()
        loopMode = settings.loopVideo ? .single : .all
        try? FileManager.default.createDirectory(at: stateDirectory, withIntermediateDirectories: true)
        engine.onSwapped = { [weak self] in self?.seeWhatIsOnScreen() }
        engine.onFinished = { [weak self] in self?.finished() }
        engine.onBuffering = { [weak self] stalled in self?.buffering(stalled) }
        engine.onProgress = { [weak self] seconds, duration in self?.progressed(seconds, of: duration) }
        engine.onFastPlayCut = { [weak self] in self?.fastPlayCut() }
        engine.onItemFailed = { [weak self] path in self?.itemFailed(path) }
    }

    nonisolated static var defaultStateDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("State", isDirectory: true)
    }

    func launch() async {
        guard !launched else { return }
        launched = true
        tickTheFlickClockSteadily()
        await start()
    }

    func tryAgain() async {
        lastProblem = nil
        await start()
    }

    func start() async {
        cached = await cache.cachedPaths()
        loadPersistedState()
        guard let token = Keychain.token() else { askForLogin(saying: nil); return }
        do {
            try connect(token: token)
        } catch {
            fail(error)
            return
        }
        settleTrash()
        if journalDirty { Task { await syncWithCloud() } }
        if await !holdsTheLibrary(settings.libraryPath) {
            phase = .indexing
            do {
                guard let client, let found = try await Self.discoverLibrary(client: client) else {
                    lastProblem = "No folder holding both items and metadata found in this account"
                    phase = .needsLibrary
                    return
                }
                settings.libraryPath = found
            } catch {
                fail(error)
                return
            }
        }
        if catalog == nil {
            await index()
        } else {
            phase = .ready
            if !rebuildIfStale() { sync() }
            Task { await index() }
        }
        if phase == .ready, let overlayProblem {
            flash(overlayProblem, favorite: false)
            self.overlayProblem = nil
        }
    }

    func login(username: String, password: String, code: String) async -> Bool {
        settings.username = username
        Keychain.storePending(password: password)
        let attempt = loginForm.attempt(code: code)
        do {
            let response: LoginResponse
            switch attempt {
            case .secondFactor(let token, let code, let isRecovery):
                response = try await PCloudClient.tfaLogin(apiHost: apiHost, token: token,
                                                           code: code, isRecovery: isRecovery)
            case .emailedCode(let code):
                try await checkEmailedLoginCode(email: username, code: code)
                response = try await PCloudClient.login(apiHost: apiHost, username: username,
                                                        password: password, code: code)
            case .password:
                response = try await PCloudClient.login(apiHost: apiHost, username: username,
                                                        password: password)
            }
            Keychain.store(token: response.auth)
            guard Keychain.token() != nil else {
                lastProblem = "The Keychain refused to store the token"
                return false
            }
            lastProblem = nil
            loginForm = LoginState()
            Keychain.forgetPending()
            await start()
            return true
        } catch let refusal as PCloudError {
            switch loginForm.refused(by: refusal, to: attempt) {
            case .say(let problem):
                lastProblem = problem
            case .emailCode:
                await emailLoginCode(to: username)
            }
            return false
        } catch {
            lastProblem = error.localizedDescription
            return false
        }
    }

    private func checkEmailedLoginCode(email: String, code: String) async throws {
        do {
            try await PCloudClient.checkEmailedLoginCode(apiHost: apiHost, email: email, code: code)
        } catch let check as PCloudError where !LoginState.stopsTheLogin(check) {
        }
    }

    private func emailLoginCode(to email: String) async {
        do {
            try await PCloudClient.emailLoginCode(apiHost: apiHost, email: email)
            lastProblem = LoginState.emailed(to: email)
        } catch let answer as PCloudError where LoginState.sentTheEmail(despite: answer) {
            lastProblem = LoginState.emailed(to: email)
        } catch {
            lastProblem = error.localizedDescription
        }
    }

    func sendTFACode(viaSMS: Bool) async {
        guard let token = loginForm.challengeToken else { return }
        do {
            try await PCloudClient.sendTFACode(apiHost: apiHost, token: token, viaSMS: viaSMS)
            lastProblem = viaSMS ? "Code sent by SMS." : "Code sent — check the pCloud app on your other machines."
        } catch {
            lastProblem = error.localizedDescription
        }
    }

    func logout() {
        UserDefaults.standard.removeObject(forKey: Self.journalUploadedKey)
        askForLogin(saying: nil)
    }

    private func fail(_ error: Error) {
        lastProblem = error.localizedDescription
        phase = .failed
    }

    private func loginRanOut() {
        guard phase != .needsLogin else { return }
        askForLogin(saying: LoginState.ranOut)
    }

    private func askForLogin(saying problem: String?) {
        Keychain.forget()
        eventPump?.cancel()
        client = nil
        prefetcher = nil
        engine.clear()
        seeWhatIsOnScreen()
        lastProblem = problem
        loginForm = LoginState()
        phase = .needsLogin
    }

    /// pCloud refuses a recursive listing of the root (error 1101), so the walk starts shallow there
    /// and recurses per top-level folder.
    private static func discoverLibrary(client: PCloudClient) async throws -> String? {
        var queue = ["/"]
        var visited = 0
        while !queue.isEmpty, visited < 50 {
            let path = queue.removeFirst()
            visited += 1
            do {
                let tree = try await client.folderSkeleton(path: path, recursive: true)
                if let found = LibraryPaths.discoverLibrary(root: tree, at: path) { return found }
            } catch let error as PCloudError where error.code == 1101 {
                let shallow = try await client.folderSkeleton(path: path, recursive: false)
                let base = path == "/" ? "" : path
                if let found = LibraryPaths.discoverLibrary(root: shallow, at: path) { return found }
                for child in shallow.contents ?? [] where child.isfolder {
                    queue.append(base + "/" + child.name)
                }
            }
        }
        return nil
    }

    private var apiHost: String { Platform.developmentAPIHost ?? settings.apiHost }

    private func connect(token: String) throws {
        let client = try PCloudClient(apiHost: apiHost, auth: token)
        self.client = client
        fetchFailures = FetchFailures()
        let prefetcher = Prefetcher(client: client, cache: cache, capBytes: settings.cacheCapBytes)
        self.prefetcher = prefetcher
        eventPump?.cancel()
        eventPump = Task { [weak self] in
            for await event in prefetcher.events {
                guard let self else { return }
                await self.handle(event)
            }
        }
    }

    private func handle(_ event: Prefetcher.Event) async {
        switch event {
        case .ready(let path):
            fetchFailures.fetched()
            cached.insert(path)
            cached = await cache.cachedPaths()
            if path == waitingFor || path == session.staged { sync() }
        case .failed(let path, let attempts, let loginRequired):
            if loginRequired {
                loginRanOut()
                return
            }
            guard path == waitingFor else { return }
            switch fetchFailures.failed(attempts: attempts) {
            case .skip:
                flash("Skipping — video won't fetch", favorite: false)
                session.step(1)
                sync()
            case .hold, .keepWaiting:
                break
            }
        case .evicted(let paths):
            cached.subtract(paths)
        }
    }

    func index() async {
        await libraryLooks.run { await lookForVideos() }
    }

    private func lookForVideos() async {
        guard let client else { return }
        if catalog == nil { phase = .indexing }
        do {
            let library = settings.libraryPath
            let stage = try await answerUnlessCutShort {
                try await client.folderSkeleton(path: library + "/" + LibraryPaths.enhancedFolder, recursive: false)
            }
            let folders = LibraryPaths.listedFolders(flicksFolder: stage.flatMap(LibraryPaths.flicksFolder(in:)))
            var files = try await client.listLibrary(path: library + "/" + folders[0]).map { $0.prefixed(folders[0] + "/") }
            var unlisted: Set<String> = []
            for folder in folders.dropFirst() {
                guard let listed = try await answerUnlessCutShort({
                    try await client.listLibrary(path: library + "/" + folder)
                }) else {
                    unlisted.insert(folder)
                    continue
                }
                files += listed.map { $0.prefixed(folder + "/") }
            }
            listedFolders = folders
            let fresh = Catalog(files: files, unlisted: unlisted)
            carryNamesFromBeforeTheLibraryMoved(to: Set(fresh.videos.map(\.path)))
            let changed = fresh != catalog
            arrivals.look(from: catalog, to: fresh)
            catalog = fresh
            videosByPath = Dictionary(uniqueKeysWithValues: fresh.videos.map { ($0.path, $0) })
            if changed {
                persistCatalog()
                adopt(corpus)
                session.keep(only: Set(videosByPath.keys))
                followTheLoopsGroup()
            }
            phase = .ready
            refreshMetadata()
            if !rebuildIfStale(), changed { sync() }
        } catch {
            if catalog == nil {
                fail(error)
            } else {
                flash("Couldn't refresh the library from pCloud", favorite: false)
            }
        }
    }

    private func answerUnlessCutShort<Answer: Sendable>(_ ask: () async throws -> Answer) async throws -> Answer? {
        do {
            return try await ask()
        } catch let refusal as PCloudError where refusal.saysNoSuchFolder {
            return nil
        } catch {
            guard catalog == nil else { throw error }
            return nil
        }
    }

    private func carryNamesFromBeforeTheLibraryMoved(to paths: Set<String>) {
        let before = (trash, favorites)
        trash.rekeyByFileName(against: paths)
        favorites.rekeyByFileName(against: Set(paths.compactMap(LibraryPaths.favoriteKey(forVideo:))))
        if before != (trash, favorites) { persistState() }
    }

    private func refreshMetadata() {
        recordAttempts = 0
        lookForRecords()
    }

    private func lookForRecords() {
        recordRetry?.cancel()
        Task {
            await recordLooks.run {
                await fetchRecords()
                putTheArrivalsNext()
            }
        }
    }

    private func fetchRecords() async {
        guard let client, let catalog else { return }
        recordAttempts += 1
        let libraryPath = settings.libraryPath
        let folders = listedFolders
        let videoPaths = catalog.videos.map(\.path)
        var missed = 0
        let gallery = GalleryRecords(videoPaths: videoPaths)
        let ours = await MetadataFetcher.warmGunsOwnFiles(client: client, libraryPath: libraryPath)
        let galleryFile = ours.first { $0.path == GalleryRecords.fileName }
        let namesFile = ours.first { $0.path == VideoNamesAndGroups.fileName }
        let wanted = [galleryFile.flatMap { corpus.galleryIsStale($0, reading: gallery) ? $0 : nil },
                      namesFile.flatMap { corpus.namesAndGroupsAreStale($0) ? $0 : nil }].compactMap { $0 }
        MetadataFetcher.log.notice("Warm Gun's own files in the library: \(ours.count) there, \(wanted.count) to fetch")
        let fetched = await MetadataFetcher.fetch(client: client, files: wanted)
        missed += wanted.count - fetched.count
        if !fetched.isEmpty {
            var grown = corpus
            if let galleryFile, let file = fetched[galleryFile.path] {
                grown.keepGallery(file, read: gallery, written: galleryFile.modified)
            }
            if let namesFile, let file = fetched[namesFile.path] {
                grown.keepNamesAndGroups(file, written: namesFile.modified)
            }
            adoptAndSave(grown)
        }
        let branches = await MetadataFetcher.survey(client: client, libraryPath: libraryPath,
                                                  listedFolders: folders,
                                                  videoPaths: gallery.videosKeepingSidecars(of: videoPaths))
        guard !branches.isEmpty || galleryFile != nil else {
            flash("Couldn't reach the videos' records in pCloud", favorite: false)
            MetadataFetcher.log.error("no branch of the metadata mirror answered")
            retryMetadataLater()
            return
        }
        for branch in branches {
            let stale = corpus.stale(in: branch)
            MetadataFetcher.log.notice("\(branch.path, privacy: .private): \(stale.count) sidecars to fetch")
            for start in stride(from: 0, to: stale.count, by: Self.sidecarsPerSave) {
                let batch = Array(stale[start..<min(start + Self.sidecarsPerSave, stale.count)])
                let fetched = await MetadataFetcher.fetch(client: client, files: batch)
                var grown = corpus
                for file in batch {
                    guard let record = fetched[file.path],
                          let video = branch.index.videosByListedSidecar[file.path] else { continue }
                    grown.keep(record, for: video, written: file.modified)
                }
                missed += batch.count - fetched.count
                adoptAndSave(grown)
            }
        }
        if missed > 0 {
            flash("\(missed) videos' records wouldn't download", favorite: false)
            MetadataFetcher.log.error("\(missed) sidecars would not download")
            retryMetadataLater()
        }
    }

    private func putTheArrivalsNext() {
        let arrived = arrivals.take(latest: settings.filters.latest, looping: loopMode)
        guard !arrived.isEmpty else { return }
        session.putNext(build(Catalog(videos: arrived), leavingOut: trash.paths))
        sync()
    }

    private static let sidecarsPerSave = 100

    private func adoptAndSave(_ grown: SidecarCorpus) {
        let geometriesBefore = groupIndex.geometriesByPath
        adopt(grown)
        if session.playlist.isEmpty {
            rebuild(startAtTop: true)
        } else if loopMode.isGroup {
            followTheLoopsGroup()
        } else if groupIndex.geometriesByPath != geometriesBefore {
            rebuild(startAtTop: false)
        }
        try? JSONEncoder().encode(corpus).write(to: sidecarsURL, options: .atomic)
    }

    private func retryMetadataLater() {
        guard recordAttempts < 5 else {
            MetadataFetcher.log.error("giving up on the metadata until the next look for new videos")
            return
        }
        recordRetry = Task {
            try? await Task.sleep(for: .seconds(60))
            guard !Task.isCancelled else { return }
            lookForRecords()
        }
    }

    private func followTheLoopsGroup() {
        let before = session
        let loop = session.follow(loopMode, in: groupIndex, leavingOut: trash.paths)
        if loop != loopMode {
            setLoop(loop)
        } else if session != before {
            sync()
        }
    }

    private func adopt(_ corpus: SidecarCorpus) {
        self.corpus = corpus
        let sidecars = corpus.sidecars
        namesAndGroups = corpus.namesAndGroups
        groupIndex = GroupIndex(videos: Set(videosByPath.keys), sidecars: sidecars, filed: namesAndGroups)
        weights = WatchWeights(sidecars: sidecars)
        let flagged = Set(sidecars.filter(\.value.favorite).keys.compactMap(LibraryPaths.favoriteKey(forVideo:)))
        let before = favorites
        favorites.adopt(flagged: flagged,
                        covering: Set(sidecars.keys.compactMap(LibraryPaths.favoriteKey(forVideo:))))
        if favorites != before { persistState() }
    }

    private func rebuild(startAtTop: Bool) {
        guard let catalog else { return }
        let playlist = build(catalog, leavingOut: trash.paths)
        if playlist.isEmpty {
            trashedEmpty = !build(catalog, leavingOut: []).isEmpty
            session = Session(playlist: [])
            sync()
            return
        }
        let before = session.current
        if startAtTop {
            session = Session(playlist: playlist)
        } else {
            session.replacePlaylist(playlist)
            if let current = session.current, !cached.contains(current),
               let nearby = playlist.first(where: cached.contains) {
                session.playFile(nearby)
            }
        }
        keepsThePrevious = session.current == before
        sync()
    }

    private func build(_ catalog: Catalog, leavingOut trash: Set<String>) -> [String] {
        PlaylistBuilder.build(catalog: catalog, options: settings.filters,
                              favoriteKeys: favorites.held, trash: trash,
                              weights: weights,
                              labels: groupIndex.labelsByPath,
                              recordedTypes: groupIndex.typesByPath,
                              recordedGeometries: groupIndex.geometriesByPath, rng: &rng)
    }

    func tap(_ action: TapAction) {
        switch action {
        case .previous: previous()
        case .next: next()
        case .trash: trash.justSent == nil ? videoOnScreen.map(sendToTrash) : undoTrash()
        case .lock: toggleLock()
        case .center: break
        }
    }

    func next() {
        tracker.noteUserNav(now: Date())
        paused = false
        session.step(1)
        sync()
    }

    func previous() {
        tracker.noteUserNav(now: Date())
        paused = false
        session.step(-1)
        sync()
    }

    func press(_ action: TapAction, _ phase: PressPhase) {
        switch phase {
        case .pressed: pressBegan(action)
        case .released, .dropped: pressEnded(action, phase)
        }
    }

    private func pressBegan(_ action: TapAction) {
        guard heldPress == nil else { return }
        heldPress = HeldPress(action: action, at: Date())
        holdTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(HeldPress.holdAfter))
            guard !Task.isCancelled else { return }
            self?.pressHeld()
        }
    }

    private func pressEnded(_ action: TapAction, _ phase: PressPhase) {
        guard let ended = heldPress, ended.action == action else { return }
        letGoOfThePress()
        if case .tap(let action) = ended.ended(phase) { tap(action) }
    }

    private func letGoOfThePress() {
        holdTimer?.cancel()
        heldPress = nil
        fastPlay = nil
        engine.endFastPlay()
    }

    private func pressHeld() {
        guard var held = heldPress, let rate = held.held(at: Date()), showing != nil else { return }
        heldPress = held
        fastPlay = FastPlayReadout(backward: rate < 0,
                                   text: FastPlay.readout(at: engine.seconds, of: engine.duration))
        engine.playFast(rate)
    }

    private func fastPlayCut() {
        heldPress?.videoChanged()
        fastPlay = nil
    }

    var zoomedIn: Bool { engine.zoomedIn }

    func pinch(by scale: Double, at spot: ScreenPoint) {
        engine.pinch(by: scale, at: spot)
    }

    func drag(by moved: ScreenSize) {
        engine.drag(by: moved)
    }

    func togglePause() {
        paused.toggle()
        if paused {
            engine.pause()
        } else {
            engine.resume()
        }
    }

    func toggleVoice() {
        if listening {
            stopListening()
        } else if !voiceStarting {
            voiceStarting = true
            listening = true
            Task { await startListening() }
        }
    }

    private func startListening() async {
        defer { voiceStarting = false }
        try? await Task.sleep(for: Self.timeForThePressToShow)
        let allowed = await VoiceListener.allowed()
        noteForVoice(allowed ? "the microphone and speech recognition are allowed" : "permission refused")
        guard allowed else {
            listening = false
            flash("Voice needs the microphone — allow it in Settings", favorite: false)
            return
        }
        guard listening else { return }
        if onScreen { listenOrSayWhyNot() }
    }

    private func listenOrSayWhyNot() {
        guard !listen() else { return }
        listening = false
        flash(Self.microphoneWontStart, favorite: false)
    }

    private var vocabulary: VoiceVocabulary {
        VoiceVocabulary(labels: labelNames, flickWord: overlay.flickWords.many, quits: Platform.quits)
    }

    private func listen() -> Bool {
        listener.start(phrases: vocabulary.everyPhrase,
                       onWords: { [weak self] words, finished in self?.heard(words, finished: finished) },
                       onGivingUp: { [weak self] why in self?.voiceGaveUp(why) },
                       onTrouble: { [weak self] line in self?.noteForVoice(line) })
    }

    private var voiceLogURL: URL { stateDirectory.appendingPathComponent("voice-log.txt") }

    private func noteForVoice(_ line: String) {
        let stamped = "\(Date().ISO8601Format()) \(line)\n"
        let size = (try? FileManager.default.attributesOfItem(atPath: voiceLogURL.path)[.size] as? Int) ?? 0
        if size > 200_000 { try? FileManager.default.removeItem(at: voiceLogURL) }
        if let handle = try? FileHandle(forWritingTo: voiceLogURL) {
            handle.seekToEndOfFile()
            handle.write(Data(stamped.utf8))
            try? handle.close()
        } else {
            try? Data(stamped.utf8).write(to: voiceLogURL)
        }
    }

    private func voiceGaveUp(_ why: VoiceListener.GivingUp) {
        noteForVoice("gave up: \(why)")
        stopListening()
        switch why {
        case .recognizerSilent: flash("Voice stopped — the speech recognizer isn't answering", favorite: false, for: .seconds(6))
        case .microphoneGone: flash(Self.microphoneWontStart, favorite: false, for: .seconds(6))
        case .dictationOff: flash("Voice needs Dictation — turn it on in \(Platform.dictationSetting)", favorite: false,
                                  for: .seconds(6))
        }
    }

    private static func showsItsOwnWords(_ command: VoiceCommand) -> Bool {
        command == .loop(.single) || command == .loop(.all)
    }

    private static let timeForThePressToShow = Duration.milliseconds(60)

    private static let microphoneWontStart = "Voice couldn't start the microphone"

    private func stopListening() {
        listening = false
        stopHearing()
    }

    private func stopHearing() {
        listener.stop()
        hearing = VoiceHearing()
        settling?.cancel()
    }

    private func heard(_ words: String, finished: Bool) {
        if !words.isEmpty, hearing.hear(words, at: Date.timeIntervalSinceReferenceDate) == .figuring {
            voiceAim = session.current
            seenWhenSaid = videoOnScreen
            pausedWhenSaid = paused
            flash(VoiceHearing.figuring, favorite: false)
        }
        settling?.cancel()
        if finished {
            answer(hearing.finish(in: vocabulary))
            return
        }
        guard let settlesAt = hearing.settlesAt else { return }
        settling = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, settlesAt - Date.timeIntervalSinceReferenceDate)))
            guard !Task.isCancelled, let self else { return }
            self.answer(self.hearing.settle(at: Date.timeIntervalSinceReferenceDate, in: self.vocabulary))
        }
    }

    private func answer(_ outcome: VoiceHearing.Outcome?) {
        switch outcome {
        case .heard(let heard):
            listener.beginAfresh()
            obey(heard)
        case .unrecognized(let words):
            listener.beginAfresh()
            flash(VoiceHearing.unrecognized(words), favorite: false)
        case .figuring, nil:
            break
        }
    }

    private func obey(_ heard: HeardCommand) {
        guard !pausedWhenSaid || heard.heardWhilePaused else {
            flash(VoiceHearing.ignoredWhilePaused(heard), favorite: false)
            return
        }
        let shownBefore = message?.id
        let before = (index: session.index, count: session.playlist.count, onAim: session.current == voiceAim)
        let carried = carryOut(heard.command)
        noteForVoice("\(heard.command): carried out \(carried), run position \(before.index) of \(before.count) "
                     + "then \(session.index) of \(session.playlist.count), the spoken video was "
                     + (before.onAim ? "still playing" : "no longer playing"))
        guard carried else { return }
        if message?.id == shownBefore || Self.showsItsOwnWords(heard.command) { flash(heard.shown, favorite: false) }
    }

    private func carryOut(_ command: VoiceCommand) -> Bool {
        var filters = settings.filters
        switch command {
        case .next: return onTheAimedVideo { next() }
        case .previous: return onTheAimedVideo { previous() }
        case .trash: return onTheVideoSeen(sendToTrash)
        case .lock: return onTheVideoSeen { if !session.locked { lock($0) } }
        case .unlock:
            guard session.locked, session.current == voiceAim else { return false }
            toggleLock()
            return true
        case .loop(let mode):
            guard let aimed = voiceAim else { return false }
            guard !mode.isGroup || groupIndex.canLoop(mode, from: aimed) else {
                sayWhyGrayed(mode)
                return true
            }
            return onTheAimedVideo { setLoop(mode) }
        case .pause:
            if !paused { togglePause() }
            return true
        case .play:
            if paused { togglePause() }
            return true
        case .geometries(let lit):
            light(lit)
            return true
        case .press(.geometry(let geometry)):
            toggleGeometry(geometry)
            return true
        case .voiceOff:
            stopListening()
            return true
        case .quit:
            Platform.quit()
            return true
        case .actionOnScreen:
            guard let aimed = voiceAim, let onScreen = groupIndex.labelsByPath[aimed], !onScreen.isEmpty else {
                return false
            }
            filters.disabledActions = Set(labelNames).subtracting(onScreen)
        case .noFilter: filters.disabledActions = []
        case .flicks(let flicks):
            filters.flicks = flicks
            filters.videos = !flicks
        case .press(.videos): filters.videos.toggle()
        case .press(.flicks): filters.flicks.toggle()
        case .press(.ai): filters.ai.toggle()
        case .press(.nonAI): filters.nonAI.toggle()
        case .press(.favorites): filters.favoritesOnly.toggle()
        case .press(.action(let label)):
            if filters.disabledActions.remove(label) == nil { filters.disabledActions.insert(label) }
        case .press(.length(let types)): filters.setIncluded(types, !filters.includes(types))
        case .latest: filters.latest = true
        case .shuffle: filters.latest = false
        case .favorites(let only): filters.favoritesOnly = only
        case .lengths(let lit):
            filters.setIncluded(VideoType.clips, lit.isSuperset(of: VideoType.clips))
            filters.setIncluded([.fullLength], lit.contains(.fullLength))
        }
        update(filters: filters)
        return true
    }

    private func onTheVideoSeen(_ command: (String) -> Void) -> Bool {
        guard let seen = seenWhenSaid, session.playlist.contains(seen),
              !session.locked || session.current == seen else { return false }
        command(seen)
        return true
    }

    private var videoOnScreen: String? {
        showing.flatMap { session.playlist.contains($0) ? $0 : nil } ?? session.current
    }

    private func onTheAimedVideo(_ command: () -> Void) -> Bool {
        guard let aimed = voiceAim, session.playlist.contains(aimed) else { return false }
        if session.current != aimed {
            guard !session.locked else { return false }
            session.playFile(aimed)
        }
        command()
        sync()
        return true
    }

    private func rebuildIfStale() -> Bool {
        switch session.resumption(currentFits: session.current.map(playsInGeometry) ?? true, looping: loopMode) {
        case .startFromTop: rebuild(startAtTop: true)
        case .rebuildAroundCurrent: rebuild(startAtTop: false)
        case .keepLooping: return false
        case .keep:
            let fitting = session.playlist.filter(playsInGeometry)
            guard fitting.count != session.playlist.count else { return false }
            session.replacePlaylist(fitting)
            sync()
        }
        return true
    }

    private func playsInGeometry(_ path: String) -> Bool {
        guard let video = videosByPath[path] else { return true }
        return PlaylistBuilder.playsInGeometry(video, options: settings.filters,
                                               recorded: groupIndex.geometriesByPath[path])
    }

    func toggleGeometry(_ geometry: VideoGeometry) {
        var lit = settings.filters.geometries
        if lit.remove(geometry) == nil { lit.insert(geometry) }
        light(lit)
    }

    private func light(_ geometries: Set<VideoGeometry>) {
        var ending: String?
        if settings.filters.geometries != geometries {
            ending = LoopCycle.message(leaving: loopMode, for: .all)
            var filters = settings.filters
            filters.geometries = geometries
            update(filters: filters)
        }
        let words = [VideoGeometry.wordsForWhatPlays(geometries), ending].compactMap { $0 }
        if !words.isEmpty { flash(words.joined(separator: " — "), favorite: false) }
    }

    func toggleLock() {
        guard session.locked else {
            videoOnScreen.map(lock)
            return
        }
        session.step(1)
        flash("Unlocked", favorite: false)
        persistState()
        sync()
    }

    private func lock(_ path: String) {
        session.playFile(path)
        session.setLocked(true)
        if favorites.insert(path: path) { journal("favorite", path) }
        journal("lock", path)
        flash("Locked", favorite: true)
        persistState()
        sync()
    }

    private func sendToTrash(_ path: String) {
        tracker.noteDiscard()
        if favorites.contains(path: path) {
            _ = favorites.remove(path: path)
            journal("unfavorite", path)
            if path == session.current { session.step(1) }
            flash("Unfavorited", favorite: true)
        } else {
            settleTrash()
            trash.send(path)
            if session.playlist.count <= 1 {
                trashedEmpty = true
                session = Session(playlist: [])
            } else {
                _ = session.discard(path)
            }
            keepsThePrevious = path != showing
            flash("Sent to Trash", favorite: false)
            undoTimer = Task { [weak self] in
                try? await Task.sleep(for: .seconds(Trash.undoLasts))
                guard !Task.isCancelled else { return }
                self?.settleTrash()
            }
        }
        persistState()
        sync()
    }

    private func undoTrash() {
        guard let path = trash.undo() else { return }
        undoTimer?.cancel()
        tracker.noteUndo()
        trashedEmpty = false
        if loopMode.isGroup, let current = session.current,
           groupIndex.group(loopMode, of: path)?.contains(current) != true { setLoop(.all) }
        session.putBack(path)
        flash("Back from Trash", favorite: false)
        persistState()
        sync()
    }

    private func settleTrash() {
        guard client != nil, let path = trash.settle() else { return }
        undoTimer?.cancel()
        journal("trash", path)
        dropFromCache(path)
        persistState()
        Task { await moveToTrashInPCloud(path) }
    }

    private func moveToTrashInPCloud(_ path: String) async {
        guard let client else { return }
        let release = Platform.holdForBackgroundWork()
        defer { release() }
        let library = settings.libraryPath
        for (index, move) in LibraryPaths.trashMoves(forVideo: path).enumerated() {
            do {
                for folder in LibraryPaths.foldersToMake(beforeWriting: move.to) {
                    try await client.createFolderIfNotExists(path: library + "/" + folder)
                }
                try await client.renameFile(path: library + "/" + move.from, toPath: library + "/" + move.to)
            } catch where index > 0 {
                MetadataFetcher.log.notice("a trashed video's record stayed where it was: \(error.localizedDescription)")
            } catch {
                flash("Couldn't move it to Trash in pCloud", favorite: false)
                return
            }
        }
    }

    private func holdsTheLibrary(_ path: String) async -> Bool {
        guard !path.isEmpty, let client,
              let folder = try? await client.folderSkeleton(path: path, recursive: false) else { return false }
        return LibraryPaths.isLibrary(folder)
    }

    func update(filters: Filters) {
        let orderChanged = filters.latest != settings.filters.latest
        settings.filters = filters
        let ending = LoopCycle.message(leaving: loopMode, for: .all)
        if ending != nil { loopMode = .all }
        rebuild(startAtTop: orderChanged)
        if let ending {
            putTheArrivalsNext()
            flash(ending, favorite: false)
        }
    }

    func setLoop(_ mode: LoopMode) {
        switch mode {
        case .all, .single:
            let ending = LoopCycle.message(leaving: loopMode, for: mode)
            loopMode = mode
            settings.loopVideo = mode == .single
            if let ending {
                rebuild(startAtTop: false)
                putTheArrivalsNext()
                flash(ending, favorite: false)
            } else {
                sync()
            }
        case .seed, .action:
            guard let current = session.current, let videos = groupIndex.group(mode, of: current) else { return }
            settings.loopVideo = false
            if groupIndex.canLoop(mode, from: current) {
                session.setLocked(false)
                session.replacePlaylist(videos)
                loopMode = mode
                flash("\(mode == .seed ? "Seed" : "Action") loop — \(videos.count) videos", favorite: false)
            } else {
                session.setLocked(true)
                loopMode = .all
                flash("Locked — no group", favorite: true)
            }
            sync()
        }
    }

    func sayWhyGrayed(_ group: LoopMode) {
        flash(LoopCycle.noneForThisOne(group), favorite: false)
    }

    var nameShown: String? {
        showing.flatMap { VideoNamesAndGroups.nameShown(for: $0, from: namesAndGroups) }
    }

    var labelNames: [String] { groupIndex.labelNames }

    func canLoop(_ mode: LoopMode) -> Bool {
        session.current.map { groupIndex.canLoop(mode, from: $0) } ?? false
    }

    func cycleLoop() {
        guard let current = session.current else { return }
        let running = loopMode
        let next = LoopCycle.next(after: running) { groupIndex.canLoop($0, from: current) }
        setLoop(next)
        if let words = LoopCycle.message(stepping: running, to: next) { flash(words, favorite: false) }
    }

    private func sync() {
        guard let prefetcher else { return }
        planGeneration += 1
        let generation = planGeneration
        let plan = PrefetchPlanner.plan(playlist: session.playlist, index: session.index,
                                        ahead: settings.prefetchAhead, back: settings.prefetchBehind)
            .compactMap { videosByPath[$0] }.filter { !$0.streams }
        Task { await prefetcher.replan(plan, generation: generation) }
        guard let current = session.current else {
            engine.clear()
            seeWhatIsOnScreen()
            return
        }
        if !paused, onScreen, !engine.playing { engine.resume() }
        let keepingThePrevious = keepsThePrevious
        keepsThePrevious = true
        if let video = engine.loaded(current) ?? (cached.contains(current) ? downloaded(current) : nil) {
            show(video, keepingThePrevious: keepingThePrevious)
            return
        }
        engine.waitForADownload(keepingThePrevious: keepingThePrevious)
        seeWhatIsOnScreen()
        if let video = videosByPath[current], video.streams { stream(video, from: prefetcher) }
    }

    private func show(_ video: PlayableVideo, keepingThePrevious: Bool = true) {
        engine.show(video, then: session.staged.flatMap { cached.contains($0) ? downloaded($0) : nil },
                    repeats: LibraryPaths.isGenauFlick(video.path) || holdingTheVideo,
                    keepingThePrevious: keepingThePrevious)
        seeWhatIsOnScreen()
        Task { await cache.markUsed(video.path) }
        persistSoon()
    }

    private func stream(_ video: Video, from prefetcher: Prefetcher) {
        guard streamAsking != video.path, streamRetrying != video.path else { return }
        streamAsking = video.path
        Task {
            var url: URL?
            var refusal: Error?
            do { url = try await prefetcher.streamURL(for: video) } catch { refusal = error }
            if streamAsking == video.path { streamAsking = nil }
            guard session.current == video.path else { return }
            guard let url else {
                if (refusal as? PCloudError)?.isLoginRequired == true {
                    loginRanOut()
                } else {
                    streamRefused(video.path)
                }
                return
            }
            streamRefusals[video.path] = nil
            fetchFailures.fetched()
            show(PlayableVideo(path: video.path, url: url))
        }
        persistSoon()
    }

    private func downloaded(_ path: String) -> PlayableVideo {
        PlayableVideo(path: path, url: cache.fileURL(for: path))
    }

    private func seeWhatIsOnScreen() {
        showing = engine.onScreen
        waitingFor = session.current == showing ? nil : session.current
    }

    private func streamRefused(_ path: String) {
        let attempts = (streamRefusals[path] ?? 0) + 1
        streamRefusals[path] = attempts
        if fetchFailures.failed(attempts: attempts) == .skip {
            streamRefusals[path] = nil
            flash("Skipping — scene won't stream", favorite: false)
            session.step(1)
            sync()
            return
        }
        if !holding { flash("Scene won't stream — retrying", favorite: false) }
        streamRetry?.cancel()
        streamRetrying = path
        streamRetry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled, let self else { return }
            self.streamRetrying = nil
            if self.session.current == path { self.sync() }
        }
    }

    private func buffering(_ stalled: Bool) {
        bufferingTask?.cancel()
        guard stalled else { buffering = false; return }
        bufferingTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.buffering = true
        }
    }

    private func finished() {
        session.advance()
        sync()
    }

    private func itemFailed(_ path: String) {
        dropFromCache(path)
        if path == session.current {
            flash("Skipping unplayable video", favorite: false)
            session.step(1)
        }
        sync()
    }

    private func dropFromCache(_ path: String) {
        cached.remove(path)
        Task { await cache.remove([path]) }
    }

    private func progressed(_ seconds: Double, of duration: Double) {
        fastPlay?.text = FastPlay.readout(at: seconds, of: duration)
        guard waitingFor == nil, let path = showing, !LibraryPaths.isGenauFlick(path) else { return }
        for (event, eventPath) in tracker.sample(path: path, fraction: seconds / duration, now: Date()) {
            journal(event.rawValue, eventPath)
        }
    }

    private func tickTheFlickClockSteadily() {
        flickTicker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                self?.tickTheFlickClock()
            }
        }
    }

    private func tickTheFlickClock() {
        guard waitingFor == nil, let path = showing, LibraryPaths.isGenauFlick(path),
              engine.isPlaying else { return }
        let now = Date()
        let done = flickClock.tick(now: now, showing: path, holding: holdingTheVideo)
        for (event, eventPath) in tracker.sample(path: path, fraction: flickClock.shareShown, now: now) {
            journal(event.rawValue, eventPath)
        }
        if done { finished() }
    }

    private var holdingTheVideo: Bool { session.locked || settings.loopVideo }

    func becameActive() {
        if !paused { engine.resume() }
        if !onScreen, phase == .ready { Task { await index() } }
        onScreen = true
        if listening { listenOrSayWhyNot() }
    }

    func steppedAside() {
        letGoOfThePress()
        engine.pause()
        onScreen = false
        stopHearing()
        settleTrash()
        flushState()
        Task { await syncWithCloud() }
    }

    private func flash(_ text: String, favorite: Bool, for showing: Duration = .seconds(1.2)) {
        message = Message(text: text, favorite: favorite)
        messageTask?.cancel()
        messageTask = Task { [weak self] in
            try? await Task.sleep(for: showing)
            guard !Task.isCancelled else { return }
            self?.message = nil
        }
    }

    private var journalURL: URL { stateDirectory.appendingPathComponent("warm-gun-journal.jsonl") }

    private static let journalUploadedKey = "warm-gun.journal-uploaded-bytes"

    private var journalBytes: Int {
        (try? FileManager.default.attributesOfItem(atPath: journalURL.path)[.size] as? Int) ?? 0
    }

    private var journalDirty: Bool {
        journalBytes != UserDefaults.standard.integer(forKey: Self.journalUploadedKey)
    }

    private func journal(_ event: String, _ path: String) {
        let line = Journal.line(JournalEvent(t: Int(Date().timeIntervalSince1970), event: event, path: path)) + "\n"
        if let handle = try? FileHandle(forWritingTo: journalURL) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: journalURL)
        }
    }

    func syncWithCloud() async {
        await cloudSyncs.run { await performCloudSync() }
    }

    private func performCloudSync() async {
        guard let client, !settings.syncFolder.isEmpty else { return }
        let release = Platform.holdForBackgroundWork()
        defer { release() }
        do {
            try await client.createFolderIfNotExists(path: settings.syncFolder)
            if journalDirty, let data = try? Data(contentsOf: journalURL) {
                try await client.upload(data: data, folderPath: settings.syncFolder, filename: Platform.journalFileName)
                UserDefaults.standard.set(data.count, forKey: Self.journalUploadedKey)
            }
        } catch {
            flash("Couldn't send the journal to pCloud", favorite: false)
        }
    }

    private var catalogURL: URL { stateDirectory.appendingPathComponent("catalog.json") }
    private var sidecarsURL: URL { stateDirectory.appendingPathComponent("sidecars.json") }
    private var stateURL: URL { stateDirectory.appendingPathComponent("state.json") }

    private func persistCatalog() {
        if let catalog, let data = try? JSONEncoder().encode(catalog) {
            try? data.write(to: catalogURL, options: .atomic)
        }
    }

    private func persistState() {
        guard stateLoaded else { return }
        let state = SavedState(favorites: favorites, trash: trash, session: session, looping: loopMode)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: stateURL, options: .atomic)
        }
    }

    private func loadPersistedState() {
        if let data = try? Data(contentsOf: catalogURL), let saved = try? JSONDecoder().decode(Catalog.self, from: data) {
            catalog = saved
            videosByPath = Dictionary(uniqueKeysWithValues: saved.videos.map { ($0.path, $0) })
        }
        restoreSession()
        foldSavedCorpusIntoRestoredFavorites()
        followTheLoopsGroup()
        stateLoaded = true
    }

    private func foldSavedCorpusIntoRestoredFavorites() {
        if let data = try? Data(contentsOf: sidecarsURL),
           let corpus = try? JSONDecoder().decode(SidecarCorpus.self, from: data) {
            adopt(corpus)
        }
    }

    private func restoreSession() {
        guard let data = try? Data(contentsOf: stateURL),
              let state = try? JSONDecoder().decode(SavedState.self, from: data) else { return }
        favorites = state.favorites
        trash = state.trash
        session = state.session(keeping: Set(videosByPath.keys))
        loopMode = state.loopMode(orElse: loopMode)
    }

    private func persistSoon() {
        guard persistTask == nil else { return }
        persistTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled else { return }
            self?.persistTask = nil
            self?.persistState()
        }
    }

    func flushState() {
        persistTask?.cancel()
        persistTask = nil
        persistState()
    }
}
