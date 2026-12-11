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
        let filed = files.map { LibraryPaths.filed($0.path) }
        let originals = Self.pairedOriginals(filed, at: LibraryPaths.originals)
        let enhanced = Self.pairedOriginals(filed, at: LibraryPaths.enhanced)
        videos = zip(files, filed)
            .filter { $0.1.map { Self.plays($0, originals: originals, enhanced: enhanced) } ?? false }
            .map(\.0).compactMap(Video.init(file:))
    }

    private static func plays(_ filed: LibraryPaths.Filed, originals: Set<String>, enhanced: Set<String>) -> Bool {
        guard filed.presentation == LibraryPaths.flat else { return false }
        let paired = matched(filed.original)
        if filed.stage == LibraryPaths.originals { return !filed.isEnhancedOnlyOnceSent || enhanced.contains(paired) }
        return filed.stage == LibraryPaths.enhanced && !originals.contains(paired)
    }

    private static func pairedOriginals(_ filed: [LibraryPaths.Filed?], at stage: String) -> Set<String> {
        Set(filed.compactMap { $0 }.filter { $0.stage == stage }.map { matched($0.original) })
    }

    private static func matched(_ filed: LibraryPaths.Filed) -> String {
        LibraryPaths.dropExtension(filed.path)!.lowercased()
    }
}
