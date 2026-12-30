import SwiftUI
import WarmGunKit

struct PlayerView: View {
    @EnvironmentObject private var model: AppModel
    private static let labelsClearTheTrashButton: CGFloat = 76

    @State private var showingControls = false
    @State private var hideTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { geometry in
            let landscape = geometry.size.width > geometry.size.height
            ZStack {
                Color.black.ignoresSafeArea()
                VideoSurface(stack: model.videoStack)
                    .ignoresSafeArea()
                TapLayer(safe: SafeEdges(geometry.safeAreaInsets), controlsShown: showingControls) { action in
                    model.tap(action)
                    if showingControls { keepControlsAlive() }
                } onPress: { action, phase in
                    model.press(action, phase)
                    if showingControls { keepControlsAlive() }
                } onCenterTap: {
                    showingControls ? hideControls() : revealControls()
                } onCenterDoubleTap: {
                    model.togglePause()
                }
                .ignoresSafeArea()
                if model.phase == .ready && model.catalog != nil && model.session.playlist.isEmpty {
                    Text(model.trashedEmpty ? "Nothing left — the rest went to Trash" : "Nothing matches these filters")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.85))
                }
                if model.phase == .indexing {
                    Text("Indexing the library…")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                        .offset(y: LoadingWheel.width)
                }
                VStack {
                    if let message = model.message {
                        Text(message.text)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(message.favorite ? Color.green : Color.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(.black.opacity(0.55), in: Capsule())
                            .transition(.opacity)
                            .id(message.id)
                    }
                    HStack(spacing: 8) {
                        if model.holding && (model.waitingFor != nil || model.streamRetrying != nil) {
                            pill { Image(systemName: "wifi.exclamationmark"); Text("pCloud can't be reached — retrying") }
                        }
                        if let fastPlay = model.fastPlay {
                            pill { Image(systemName: fastPlay.backward ? "backward.fill" : "forward.fill"); Text(fastPlay.text) }
                        }
                        if model.paused && !showingControls && model.fastPlay == nil {
                            pill { Image(systemName: "pause.fill"); Text("paused") }
                        }
                    }
                    Spacer()
                }
                .padding(.top, Self.labelsClearTheTrashButton)
                if showingControls {
                    ControlsOverlay(landscape: landscape,
                                    onAnyInteraction: keepControlsAlive)
                        .transition(.opacity)
                }
                if showingTrash {
                    IconButton(canUndoTrash ? "arrow.uturn.backward" : "trash.fill") {
                        model.tap(.trash)
                        if showingControls { keepControlsAlive() }
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(ControlsOverlay.margin)
                    .transition(.opacity)
                }
                if model.phase == .indexing || model.waitingFor != nil || model.buffering {
                    LoadingWheel()
                        .transition(.asymmetric(insertion: .opacity.animation(.linear(duration: 0.2).delay(0.4)),
                                                removal: .identity))
                }
                KeyboardShortcuts()
            }
            .onContinuousHover { phase in
                guard case .active = phase else { return }
                showingControls ? keepControlsAlive() : revealControls()
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.message)
        .animation(.easeOut(duration: 0.15), value: showingControls)
        .animation(.easeOut(duration: 0.15), value: showingTrash)
        .claimingTheWholeScreen()
    }

    private var canUndoTrash: Bool { model.trash.justSent != nil }
    private var showingTrash: Bool { showingControls || canUndoTrash }

    private func revealControls() {
        showingControls = true
        keepControlsAlive()
    }

    private func hideControls() {
        hideTask?.cancel()
        showingControls = false
    }

    private func keepControlsAlive() {
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            showingControls = false
        }
    }

    @ViewBuilder
    private func pill(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 5) { content() }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.black.opacity(0.45), in: Capsule())
    }
}

private struct LoadingWheel: View {
    static let width = 72.0
    private static let thickness = 5.0
    private static let secondsPerTurn = 1.0

    var body: some View {
        TimelineView(.animation) { timeline in
            let turns = timeline.date.timeIntervalSinceReferenceDate / Self.secondsPerTurn
            Path { ring in
                let whole = CGRect(x: 0, y: 0, width: Self.width, height: Self.width)
                ring.addEllipse(in: whole)
                ring.addEllipse(in: whole.insetBy(dx: Self.thickness, dy: Self.thickness))
            }
                .fill(AngularGradient(colors: [.white.opacity(0), .white], center: .center),
                      style: FillStyle(eoFill: true))
                .shadow(color: .black, radius: 3)
                .rotationEffect(.degrees(turns.truncatingRemainder(dividingBy: 1) * 360))
        }
        .frame(width: Self.width, height: Self.width)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel("Loading wheel")
    }
}

private struct IconButton: View {
    let systemName: String
    let large: Bool
    let lit: Bool
    let litColor: Color
    let action: () -> Void

    init(_ systemName: String, large: Bool = false, lit: Bool = false,
         litColor: Color = Color.accentColor.opacity(0.4), action: @escaping () -> Void) {
        (self.systemName, self.large, self.lit, self.litColor, self.action) = (systemName, large, lit, litColor, action)
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(large ? .title : .title3)
                .foregroundStyle(.white)
                .padding(large ? 18 : 13)
                .background(lit ? litColor : Color.black.opacity(0.45), in: Circle())
        }
        .buttonStyle(.plain)
    }
}

private struct ControlsOverlay: View {
    @EnvironmentObject private var model: AppModel
    static let margin: CGFloat = 18

    let landscape: Bool
    let onAnyInteraction: () -> Void

    var body: some View {
        ZStack {
            pinned(.topLeading) {
                cluster {
                    wordButton("Videos", on: filterBinding(\.videos))
                    wordButton(model.overlay.flickWords.many.capitalized, on: filterBinding(\.flicks))
                    wordButton("AI", on: filterBinding(\.ai))
                    wordButton("Non-AI", on: filterBinding(\.nonAI))
                    if filters.videos && filters.nonAI {
                        wordButton("Clips", on: typesBinding(VideoType.clips))
                        wordButton("Full", on: typesBinding([.fullLength]))
                    }
                }
            }
            pinned(.topTrailing) {
                if landscape {
                    Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                        GridRow {
                            wordButton("Shuffle", on: orderBinding(latest: false))
                            wordButton("Latest", on: orderBinding(latest: true))
                        }
                        GridRow { geometryButtons }
                        GridRow {
                            Color.clear.frame(width: 0, height: 0)
                            wordButton("Favorites", on: filterBinding(\.favoritesOnly))
                        }
                    }
                } else {
                    VStack(alignment: .trailing, spacing: 6) {
                        wordButton("Shuffle", on: orderBinding(latest: false))
                        wordButton("Latest", on: orderBinding(latest: true))
                        geometryButtons
                        wordButton("Favorites", on: filterBinding(\.favoritesOnly))
                    }
                }
            }
            pinned(.bottomLeading) {
                cluster {
                    loopButton("All", .all)
                    loopButton("1", .single)
                    loopButton("Action", .action, enabled: model.canLoop(.action))
                    loopButton("Seed", .seed, enabled: model.canLoop(.seed))
                }
            }
            pinned(.bottomTrailing) {
                if !model.labelNames.isEmpty {
                    let buttons = TrailingWrap(spacing: 5) {
                        ForEach(model.labelNames, id: \.self, content: actionButton)
                    }
                    ViewThatFits(in: .vertical) {
                        buttons
                        ScrollView { buttons }
                    }
                    .frame(maxWidth: landscape ? 320 : 200, maxHeight: landscape ? 150 : 280, alignment: .bottomTrailing)
                }
            }
            pinned(.leading) { IconButton("backward.frame.fill") { perform(.previous) } }
            pinned(.trailing) { IconButton("forward.frame.fill") { perform(.next) } }
            lowEdge {
                IconButton("lock.fill", lit: model.session.locked) { perform(.lock) }
            }
            IconButton(model.paused ? "play.fill" : "pause.fill", large: true) {
                onAnyInteraction()
                model.togglePause()
            }
            IconButton("mic.fill", lit: model.listening, litColor: .blue) {
                onAnyInteraction()
                model.toggleVoice()
            }
            .help("Voice")
            .offset(y: landscape ? -64 : -74)
            if let name = model.nameShown {
                Text(name)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                    .frame(maxWidth: landscape ? 360 : 230)
                    .offset(y: landscape ? 62 : 74)
            }
        }
        .padding(Self.margin)
    }

    private func perform(_ action: TapAction) {
        onAnyInteraction()
        model.tap(action)
    }

    @ViewBuilder
    private func cluster(@ViewBuilder _ content: () -> some View) -> some View {
        if landscape {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)],
                      alignment: .leading, spacing: 6) { content() }
                .frame(width: 220)
        } else {
            VStack(alignment: .leading, spacing: 6) { content() }
        }
    }

    private func pinned(_ alignment: Alignment, @ViewBuilder _ content: () -> some View) -> some View {
        content().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }

    /// SwiftUI's name for this alignment is a word the glossary retired.
    private func lowEdge(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 0) {
            Spacer()
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func actionButton(_ label: String) -> some View {
        let shown = !model.settings.filters.disabledActions.contains(label)
        return capsuleButton(label, selected: shown, opacity: shown ? 1 : 0.45, compact: true) {
            var filters = model.settings.filters
            if shown {
                filters.disabledActions.insert(label)
            } else {
                filters.disabledActions.remove(label)
            }
            model.update(filters: filters)
        }
    }

    private func wordButton(_ label: String, on binding: Binding<Bool>) -> some View {
        capsuleButton(label, selected: binding.wrappedValue) { binding.wrappedValue.toggle() }
    }

    private func loopButton(_ label: String, _ mode: LoopMode, enabled: Bool = true) -> some View {
        capsuleButton(label, selected: model.loopMode == mode, opacity: enabled ? 1 : 0.3) {
            enabled ? model.setLoop(mode) : model.sayWhyGrayed(mode)
        }
        .help(enabled ? "" : LoopCycle.noneForThisOne(mode))
    }

    private func capsuleButton(_ label: String, selected: Bool, opacity: Double = 1,
                               compact: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            onAnyInteraction()
            action()
        } label: {
            Text(label)
                .fontWeight(.bold)
                .hidden()
                .overlay { Text(label).fontWeight(selected ? .bold : .regular) }
                .frame(minWidth: compact ? 40 : 84, minHeight: 34)
        }
        .buttonStyle(.plain)
        .font(.subheadline)
        .padding(.horizontal, compact ? 2 : 8)
        .padding(.vertical, compact ? 3 : 5)
        .background(selected ? Color.accentColor.opacity(0.4) : Color.black.opacity(0.45), in: Capsule())
        .foregroundStyle(.white.opacity(opacity))
        .contentShape(Capsule())
    }

    private func typesBinding(_ types: Set<VideoType>) -> Binding<Bool> {
        Binding(get: { model.settings.filters.includes(types) },
                set: { value in update { $0.setIncluded(types, value) } })
    }

    private var filters: Filters { model.settings.filters }

    private func update(_ change: (inout Filters) -> Void) {
        var filters = model.settings.filters
        change(&filters)
        model.update(filters: filters)
    }

    private func filterBinding(_ key: WritableKeyPath<Filters, Bool>) -> Binding<Bool> {
        Binding(get: { model.settings.filters[keyPath: key] },
                set: { value in update { $0[keyPath: key] = value } })
    }

    @ViewBuilder
    private var geometryButtons: some View {
        capsuleButton("Portrait", selected: filters.geometries.contains(.portrait)) { model.toggleGeometry(.portrait) }
        capsuleButton("Landscape", selected: filters.geometries.contains(.landscape)) { model.toggleGeometry(.landscape) }
    }

    private func orderBinding(latest: Bool) -> Binding<Bool> {
        Binding(get: { model.settings.filters.latest == latest },
                set: { _ in update { $0.latest = latest } })
    }
}

/// Buttons SwiftUI never draws, so each key equivalent has somewhere to land whatever is on screen.
private struct KeyboardShortcuts: View {
    @EnvironmentObject private var model: AppModel
    @State private var heldKeys: HeldKeys?

    var body: some View {
        Group {
            if !Platform.holdsKeys {
                gesture(.previous)
                gesture(.next)
            }
            gesture(.trash)
            gesture(.lock)
            Button("Loop") { model.cycleLoop() }
                .keyboardShortcut("e", modifiers: [])
            Button("Pause") { model.togglePause() }
                .keyboardShortcut(.space, modifiers: [])
            Button("Pause") { model.togglePause() }
                .keyboardShortcut(.escape, modifiers: [])
            Button("Portrait") { model.toggleGeometry(.portrait) }
                .keyboardShortcut("p", modifiers: [])
            Button("Landscape") { model.toggleGeometry(.landscape) }
                .keyboardShortcut("l", modifiers: [])
        }
        .unseen()
        .onAppear {
            heldKeys = Platform.watchHeldKeys(model.press)
        }
        .onDisappear { heldKeys = nil }
    }

    @ViewBuilder
    private func gesture(_ action: TapAction) -> some View {
        if let keys = TapKeys.of(action) {
            Button(String(describing: action)) { model.tap(action) }
                .keyboardShortcut(Self.key(keys.arrow), modifiers: [])
            Button(String(describing: action)) { model.tap(action) }
                .keyboardShortcut(KeyEquivalent(keys.letter), modifiers: [])
        }
    }

    private static func key(_ arrow: TapKeys.Arrow) -> KeyEquivalent {
        switch arrow {
        case .left: .leftArrow
        case .right: .rightArrow
        case .up: .upArrow
        case .down: .downArrow
        }
    }
}

private struct TapLayer: View {
    private struct Pressing: Equatable {
        let action: TapAction
        let began: Date
    }

    @EnvironmentObject private var model: AppModel
    let safe: SafeEdges
    let controlsShown: Bool
    let onAction: (TapAction) -> Void
    let onPress: (TapAction, PressPhase) -> Void
    let onCenterTap: () -> Void
    let onCenterDoubleTap: () -> Void
    @State private var pendingCenter: Task<Void, Never>?
    @State private var touch = TouchTrack()
    @GestureState private var pressing: Pressing?

    var body: some View {
        GeometryReader { geometry in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture(count: 2)
                        .onEnded { tap in
                            guard touch.countsAsATap,
                                  action(at: tap.location, in: geometry.size) == .center else { return }
                            pendingCenter?.cancel()
                            pendingCenter = nil
                            onCenterDoubleTap()
                        }
                )
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .updating($pressing) { drag, pressing, _ in
                            guard pressing == nil else { return }
                            pressing = holdable(at: drag.startLocation, in: geometry.size)
                                .map { Pressing(action: $0, began: drag.time) }
                        }
                        .onChanged { drag in
                            pressOnArrival(drag, in: geometry.size)
                            guard let moved = touch.drag(by: ScreenSize(drag.translation),
                                                         zoomedIn: model.zoomedIn,
                                                         playingFast: model.fastPlay != nil) else { return }
                            dropThePress()
                            model.drag(by: moved)
                        }
                        .onEnded { drag in
                            pressOnArrival(drag, in: geometry.size)
                            let phase = touch.lift(after: ScreenSize(drag.translation), at: drag.time)
                            if let action = touch.action { onPress(action, phase) }
                        }
                )
                .simultaneousGesture(
                    MagnifyGesture()
                        .onChanged { pinch in
                            dropThePress()
                            let spot = ScreenPoint(pinch.startLocation)
                            model.pinch(by: touch.pinch(at: spot, to: pinch.magnification), at: spot)
                        }
                        .onEnded { _ in touch.endPinch() }
                )
                .onChange(of: pressing) { ended, _ in
                    if let ended { dropIfTakenAway(ended) }
                }
                .simultaneousGesture(
                    SpatialTapGesture()
                        .onEnded { tap in
                            guard touch.countsAsATap,
                                  let action = action(at: tap.location, in: geometry.size),
                                  !HeldPress.holdable.contains(action) else { return }
                            if action == .center {
                                pendingCenter?.cancel()
                                pendingCenter = Task {
                                    try? await Task.sleep(for: .milliseconds(280))
                                    guard !Task.isCancelled else { return }
                                    onCenterTap()
                                }
                            } else {
                                onAction(action)
                            }
                        }
                )
        }
    }

    private func pressOnArrival(_ drag: DragGesture.Value, in size: CGSize) {
        guard touch.arrives(at: ScreenPoint(drag.startLocation), on: holdable(at: drag.startLocation, in: size),
                            when: drag.time), let action = touch.action else { return }
        onPress(action, .pressed)
    }

    private func dropIfTakenAway(_ press: Pressing) {
        DispatchQueue.main.async {
            if touch.takenAway(since: press.began) { onPress(press.action, .dropped) }
        }
    }

    private func dropThePress() {
        if let pressing { onPress(pressing.action, .dropped) }
    }

    private func holdable(at point: CGPoint, in size: CGSize) -> TapAction? {
        action(at: point, in: size).flatMap { HeldPress.holdable.contains($0) ? $0 : nil }
    }

    private func action(at point: CGPoint, in size: CGSize) -> TapAction? {
        TapZones(screen: ScreenSize(size), safe: safe, controlsShown: controlsShown,
                 pointerShowsControls: Platform.pointerShowsControls).action(at: ScreenPoint(point))
    }
}

private extension SafeEdges {
    init(_ insets: EdgeInsets) { self.init(top: insets.top, left: insets.leading, right: insets.trailing) }
}

private struct TrailingWrap: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(of: subviews, within: proposal.width ?? .infinity)
        let widest = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(of: subviews, within: bounds.width) {
            var x = bounds.maxX - row.width
            for index in row.items {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var items: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(of subviews: Subviews, within width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            if !row.items.isEmpty, row.width + spacing + size.width > width {
                rows.append(row)
                row = Row()
            }
            row.width += (row.items.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.items.append(index)
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}

extension View {
    func unseen() -> some View {
        opacity(0)
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
