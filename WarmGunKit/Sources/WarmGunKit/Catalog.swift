import Foundation

public struct LibraryFile: Equatable, Sendable {
    public let path: String
    public let fileID: Int64
    public let size: Int64
    public let modified: Date
    public let duration: Double?
    public let videoCodec: String?
    public let width: Int?
    public let height: Int?

    public init(path: String, fileID: Int64, size: Int64, modified: Date,
                duration: Double?, videoCodec: String?, width: Int?, height: Int?) {
        self.path = path
        self.fileID = fileID
        self.size = size
        self.modified = modified
        self.duration = duration
        self.videoCodec = videoCodec
        self.width = width
        self.height = height
    }
}

public extension LibraryFile {
    func prefixed(_ prefix: String) -> LibraryFile {
        LibraryFile(path: prefix + path, fileID: fileID, size: size, modified: modified,
                    duration: duration, videoCodec: videoCodec, width: width, height: height)
    }
}

public struct Video: Codable, Hashable, Identifiable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case path, fileID, size, modified, duration, videoCodec, width, height, source, stem
        case shape = "orientation"
    }

    public var id: String { path }
    public let path: String
    public let fileID: Int64
    public let size: Int64
    public let modified: Date
    public let duration: Double?
    public let videoCodec: String?
    public let width: Int?
    public let height: Int?
    public let source: String
    public let shape: VideoShape
    public let stem: String

    public var streams: Bool { size > Self.streamThresholdBytes }

    private static let streamThresholdBytes: Int64 = 25_000_000

    init?(file: LibraryFile) {
        guard LibraryPaths.isVideo(file.path), let filed = LibraryPaths.filed(file.path),
              let shape = filed.shape else { return nil }
        source = filed.source
        self.shape = shape
        stem = filed.stem
        path = file.path
        fileID = file.fileID
        size = file.size
        modified = file.modified
        duration = file.duration
        videoCodec = file.videoCodec
        width = file.width
        height = file.height
    }
}

public struct Catalog: Codable, Equatable, Sendable {
    public let videos: [Video]

    private enum CodingKeys: String, CodingKey {
        case videos = "clips"
    }

    public init(videos: [Video]) {
        self.videos = videos
    }

    public init(files: [LibraryFile]) {
        let enhancedFlicks = Set(files.compactMap { LibraryPaths.filed($0.path) }
            .filter { $0.isFlick && $0.stage == LibraryPaths.enhanced }.map(\.path))
        videos = files.filter { Self.plays($0.path, enhancedFlicks: enhancedFlicks) }.compactMap(Video.init(file:))
    }

    private static func plays(_ path: String, enhancedFlicks: Set<String>) -> Bool {
        guard let filed = LibraryPaths.filed(path), filed.presentation == LibraryPaths.flat else { return false }
        guard filed.isFlick else { return filed.stage == LibraryPaths.originals }
        if filed.stage == LibraryPaths.enhanced { return true }
        return filed.stage == LibraryPaths.originals && !filed.isAI
            && !enhancedFlicks.contains(filed.at(stage: LibraryPaths.enhanced,
                                                 name: filed.stem + LibraryPaths.upscaleSuffix + ".mp4").path)
    }
}
