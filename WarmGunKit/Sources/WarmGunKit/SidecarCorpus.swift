import Foundation

public struct SidecarCorpus: Codable, Equatable, Sendable {
    public private(set) var records: [String: Data]
    private var written: [String: Date]
    private var galleryWritten: Date?
    private var galleryRead: Set<String> = []
    private var namesFile: Data?
    private var namesWritten: Date?

    public init() {
        records = [:]
        written = [:]
    }

    private enum CodingKeys: String, CodingKey {
        case records, written, galleryWritten, galleryRead, namesFile, namesWritten
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        records = try c.decode([String: Data].self, forKey: .records)
        written = try c.decodeIfPresent([String: Date].self, forKey: .written) ?? [:]
        galleryWritten = try c.decodeIfPresent(Date.self, forKey: .galleryWritten)
        galleryRead = try c.decodeIfPresent(Set<String>.self, forKey: .galleryRead) ?? []
        namesFile = try c.decodeIfPresent(Data.self, forKey: .namesFile)
        namesWritten = try c.decodeIfPresent(Date.self, forKey: .namesWritten)
    }

    public var sidecars: [String: Sidecar] {
        let decoder = JSONDecoder()
        return records.compactMapValues { try? decoder.decode(Sidecar.self, from: $0) }
    }

    public mutating func keep(_ record: Data, for video: String, written when: Date) {
        records[video] = record
        written[video] = when
    }

    public mutating func keepGallery(_ file: Data, read gallery: GalleryRecords, written when: Date) {
        for video in gallery.videos {
            records[video] = nil
            written[video] = nil
        }
        for (video, record) in gallery.records(in: file) {
            keep(record, for: video, written: when)
        }
        galleryWritten = when
        galleryRead = gallery.videos
    }

    public func galleryIsStale(_ listed: LibraryFile, reading gallery: GalleryRecords) -> Bool {
        !gallery.videos.isSubset(of: galleryRead) || isStale(listed, keptAsWritten: galleryWritten)
    }

    public var namesAndGroups: VideoNamesAndGroups? { namesFile.flatMap(VideoNamesAndGroups.init(file:)) }

    public mutating func keepNamesAndGroups(_ file: Data, written when: Date) {
        namesFile = file
        namesWritten = when
    }

    public func namesAndGroupsAreStale(_ listed: LibraryFile) -> Bool {
        isStale(listed, keptAsWritten: namesWritten)
    }

    public func stale(in branch: SurveyedBranch) -> [LibraryFile] {
        branch.files.filter { file in
            guard let video = branch.index.videosByListedSidecar[file.path] else { return false }
            return isStale(file, keptAsWritten: written[video])
        }
    }

    private func isStale(_ listed: LibraryFile, keptAsWritten when: Date?) -> Bool {
        when.map { listed.modified > $0 } ?? true
    }
}
