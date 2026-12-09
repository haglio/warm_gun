import Foundation

public enum VideoType: String, Codable, CaseIterable, Sendable {
    case genauFlick = "genau_flick"
    case excerpt
    case short
    case fullLength = "full_length"

    public static let clips: Set<VideoType> = [.short, .excerpt]
    public static let lengths: Set<VideoType> = [.short, .excerpt, .fullLength]

    public static func classify(_ video: Video, recorded: String? = nil,
                                overlay: ContentOverlay = .empty) -> VideoType {
        if let recorded, let type = VideoType(named: recorded) { return type }
        if let lane = overlay.lane(for: video.path) { return lane.type }
        if video.source.localizedCaseInsensitiveContains("genau") { return .genauFlick }
        return .fullLength
    }

    static let retiredNames: [String: VideoType] = [
        "genau": .genauFlick, "genau_clip": .genauFlick, "acts": .excerpt, "fullLength": .fullLength,
    ]

    init?(named name: String) {
        guard let type = VideoType(rawValue: name) ?? Self.retiredNames[name] else { return nil }
        self = type
    }
}

public struct Filters: Codable, Equatable, Sendable {
    public var shape: VideoShape
    public var videos: Bool
    public var flicks: Bool
    public var ai: Bool
    public var nonAI: Bool
    public var favoritesOnly: Bool
    public var types: Set<VideoType>
    public var latest: Bool
    public var disabledActions: Set<String>
    public var maxBytes: Int64

    public init(shape: VideoShape = .portrait, videos: Bool = true, flicks: Bool = false, ai: Bool = true, nonAI: Bool = true, favoritesOnly: Bool = false,
                types: Set<VideoType> = VideoType.lengths,
                latest: Bool = false, disabledActions: Set<String> = [], maxBytes: Int64 = 25_000_000) {
        self.shape = shape
        self.videos = videos
        self.flicks = flicks
        self.ai = ai
        self.nonAI = nonAI
        self.favoritesOnly = favoritesOnly
        self.types = types
        self.latest = latest
        self.disabledActions = disabledActions
        self.maxBytes = maxBytes
    }

    private enum CodingKeys: String, CodingKey {
        case shape = "orientation"
        case videos, flicks, ai, nonAI, favoritesOnly, types, shortsOnly, latest, maxBytes
        case disabledActions = "disabledActs"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Filters()
        shape = try c.decodeIfPresent(VideoShape.self, forKey: .shape) ?? defaults.shape
        ai = try c.decodeIfPresent(Bool.self, forKey: .ai) ?? defaults.ai
        nonAI = try c.decodeIfPresent(Bool.self, forKey: .nonAI) ?? defaults.nonAI
        favoritesOnly = try c.decodeIfPresent(Bool.self, forKey: .favoritesOnly) ?? defaults.favoritesOnly
        if let saved = try c.decodeIfPresent([String].self, forKey: .types) {
            types = Set(saved.compactMap(VideoType.init(named:)))
        } else if try c.decodeIfPresent(Bool.self, forKey: .shortsOnly) == true {
            types = [.short]
        } else {
            types = defaults.types
        }
        flicks = try c.decodeIfPresent(Bool.self, forKey: .flicks) ?? (types == [.genauFlick])
        videos = try c.decodeIfPresent(Bool.self, forKey: .videos) ?? !flicks
        types.remove(.genauFlick)
        if types.isEmpty && flicks { types = defaults.types }
        latest = try c.decodeIfPresent(Bool.self, forKey: .latest) ?? defaults.latest
        disabledActions = try c.decodeIfPresent(Set<String>.self, forKey: .disabledActions) ?? []
        maxBytes = try c.decodeIfPresent(Int64.self, forKey: .maxBytes) ?? defaults.maxBytes
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(shape, forKey: .shape)
        try c.encode(videos, forKey: .videos)
        try c.encode(flicks, forKey: .flicks)
        try c.encode(ai, forKey: .ai)
        try c.encode(nonAI, forKey: .nonAI)
        try c.encode(favoritesOnly, forKey: .favoritesOnly)
        try c.encode(types, forKey: .types)
        try c.encode(latest, forKey: .latest)
        try c.encode(disabledActions, forKey: .disabledActions)
        try c.encode(maxBytes, forKey: .maxBytes)
    }

    public func includes(_ wanted: Set<VideoType>) -> Bool {
        types.isSuperset(of: wanted)
    }

    public mutating func setIncluded(_ wanted: Set<VideoType>, _ included: Bool) {
        if included {
            types.formUnion(wanted)
        } else {
            types.subtract(wanted)
        }
    }
}

public enum PlaylistBuilder {
    public static func build(catalog: Catalog, options: Filters, favoriteKeys: Set<String>,
                             trash: Set<String>, weights: WatchWeights,
                             overlay: ContentOverlay = .empty,
                             labels: [String: [String]] = [:],
                             recordedTypes: [String: String] = [:],
                             rng: inout some RandomNumberGenerator) -> [String] {
        let videos = catalog.videos.filter {
            survivesFilters($0, options, favoriteKeys, trash, recordedTypes[$0.path],
                            overlay, labels[$0.path] ?? [])
        }
        if options.latest {
            return videos
                .sorted { $0.modified == $1.modified ? $0.path < $1.path : $0.modified > $1.modified }
                .map(\.path)
        }
        let survivors = videos.map(\.path).filter {
            Weighting.passesInclusion(weight: weights.weight(for: $0), rng: &rng)
        }
        return Weighting.weightedShuffle(survivors, weight: weights.weight(for:), rng: &rng)
    }

    public static func playsInShape(_ video: Video, options: Filters, recorded: String? = nil,
                                          overlay: ContentOverlay = .empty) -> Bool {
        let type = VideoType.classify(video, recorded: recorded, overlay: overlay)
        return fitsShape(video, type, options, overlay)
    }

    private static func fitsShape(_ video: Video, _ type: VideoType, _ options: Filters,
                                        _ overlay: ContentOverlay) -> Bool {
        type == .genauFlick || (overlay.lane(for: video.path)?.shape ?? video.shape) == options.shape
    }

    private static func survivesFilters(_ video: Video, _ options: Filters,
                                        _ favoriteKeys: Set<String>, _ trash: Set<String>,
                                        _ recorded: String?,
                                        _ overlay: ContentOverlay, _ labels: [String]) -> Bool {
        let type = VideoType.classify(video, recorded: recorded, overlay: overlay)
        let gated = video.path.hasPrefix(LibraryPaths.sortedPrefix)
        if labels.contains(where: options.disabledActions.contains) {
            return false
        }
        let ai = LibraryPaths.isAI(video.path)
        return (type == .genauFlick ? options.flicks : options.videos)
            && (ai ? options.ai : options.nonAI)
            && fitsShape(video, type, options, overlay)
            && !trash.contains(video.path)
            && (!gated || video.size <= options.maxBytes)
            && (!options.favoritesOnly || LibraryPaths.favoriteKey(forVideo: video.path).map(favoriteKeys.contains) == true)
            && (type == .genauFlick || ai || options.types.contains(type))
    }
}
