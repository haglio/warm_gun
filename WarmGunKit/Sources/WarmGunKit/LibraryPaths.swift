import Foundation

public enum VideoGeometry: String, Codable, CaseIterable, Sendable {
    case portrait
    case landscape

    public var label: String { rawValue.capitalized }

    public static func wordsForWhatPlays(_ lit: Set<VideoGeometry>) -> String? {
        let labels = allCases.filter(lit.contains).map(\.label)
        return labels.isEmpty ? nil : labels.joined(separator: " and ")
    }
}

public enum LibraryPaths {
    public static let itemsFolder = "items"
    public static let metadataFolder = "metadata"
    static let originals = "originals", enhanced = "enhanced", trash = "trash"
    static let videos = "videos", images = "images", flat = "2D"
    static let ai = "AI", nonAI = "non_AI", origenerator = "origenerator", externalSite = "external_site"
    static let clipsCategory = "clips"
    public static let flickSource = "genau"
    public static let upscaleSuffix = "_topaz"
    static let processingSuffixes = [upscaleSuffix + "_cfr", upscaleSuffix, "_gcg5", "_prob4", "_ghq5",
                                     "_iris3", "_iris2", "_apf2", "_apo8", "_enh"]
    private static let foldersAPlaceHolds = 7

    public struct Filed: Equatable, Sendable {
        public let stage: String
        public let itemType: String
        public let presentation: String
        public let geometryFolder: String
        public let intelligence: String
        public let category: String
        public let subcategory: String
        public let inside: [String]

        public var name: String { inside[inside.count - 1] }

        public var stem: String {
            let dot = name.lastIndex(of: ".")!
            return String(name[..<dot])
        }

        public var isAI: Bool { intelligence == LibraryPaths.ai }

        public var isFlick: Bool { itemType != LibraryPaths.videos && itemType != LibraryPaths.images }

        var isEnhancedOnlyOnceSent: Bool { isFlick && category == LibraryPaths.origenerator }

        public var source: String {
            if isFlick { return LibraryPaths.flickSource }
            guard isAI else { return LibraryPaths.nonAI }
            return category == LibraryPaths.externalSite ? subcategory : LibraryPaths.origenerator
        }

        public var geometry: VideoGeometry? { VideoGeometry(rawValue: geometryFolder) }

        public var path: String { under(LibraryPaths.itemsFolder) }

        var folder: String {
            LibraryPaths.listedFolder(stage: stage, itemType: itemType, presentation: presentation)
        }

        public var recordPath: String {
            LibraryPaths.metadataFolder + LibraryPaths.dropExtension(under(""))! + ".json"
        }

        var enhancedTwin: Filed {
            at(stage: LibraryPaths.enhanced, name: stem + LibraryPaths.upscaleSuffix + ".mp4")
        }

        var original: Filed {
            let ext = String(name[name.index(after: name.lastIndex(of: ".")!)...])
            return at(stage: LibraryPaths.originals, name: LibraryPaths.strippingProcessingSuffixes(stem) + "." + ext)
        }

        func at(stage: String, name: String? = nil) -> Filed {
            Filed(stage: stage, itemType: itemType, presentation: presentation, geometryFolder: geometryFolder,
                  intelligence: intelligence, category: category, subcategory: subcategory,
                  inside: inside.dropLast() + [name ?? self.name])
        }

        private func under(_ tree: String) -> String {
            ([tree, stage, itemType, presentation, geometryFolder, intelligence, category, subcategory] + inside)
                .joined(separator: "/")
        }
    }

    static func strippingProcessingSuffixes(_ stem: String) -> String {
        guard let suffix = processingSuffixes.first(where: stem.hasSuffix) else { return stem }
        return strippingProcessingSuffixes(String(stem.dropLast(suffix.count)))
    }

    public static func filed(_ path: String) -> Filed? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count > foldersAPlaceHolds + 1, parts[0] == itemsFolder,
              !parts.contains(where: \.isEmpty), dropExtension(parts[parts.count - 1]) != nil else { return nil }
        let place = parts[1...foldersAPlaceHolds]
        return Filed(stage: place[1], itemType: place[2], presentation: place[3], geometryFolder: place[4],
                     intelligence: place[5], category: place[6], subcategory: place[7],
                     inside: Array(parts[(foldersAPlaceHolds + 1)...]))
    }

    public static let videoExtensions: Set<String> = ["mp4", "mkv", "mov", "avi", "webm", "m4v"]

    public static func isVideo(_ path: String) -> Bool {
        guard let dot = path.lastIndex(of: "."), !path[dot...].contains("/") else { return false }
        return videoExtensions.contains(path[path.index(after: dot)...].lowercased())
    }

    public static func isAI(_ videoPath: String) -> Bool {
        filed(videoPath)?.isAI == true
    }

    public static func isGenauFlick(_ videoPath: String) -> Bool {
        filed(videoPath)?.isFlick == true
    }

    public static func isAIVideo(_ videoPath: String) -> Bool {
        guard let filed = filed(videoPath) else { return false }
        return filed.isAI && !filed.isFlick
    }

    public static func enhancedPath(forOriginal path: String) -> String? {
        guard let filed = filed(path), filed.stage == originals, !filed.isFlick else { return nil }
        return filed.enhancedTwin.path
    }

    public static func trashPath(for path: String) -> String? {
        filed(path)?.at(stage: trash).path
    }

    public struct Move: Equatable, Sendable {
        public let from: String
        public let to: String
    }

    public static func trashMoves(forVideo path: String) -> [Move] {
        guard isAIVideo(path), let enhanced = enhancedPath(forOriginal: path).flatMap(filed) else { return [] }
        let trashed = enhanced.at(stage: trash)
        return [Move(from: enhanced.path, to: trashed.path), Move(from: enhanced.recordPath, to: trashed.recordPath)]
    }

    public static func foldersToMake(beforeWriting path: String) -> [String] {
        let folders = path.split(separator: "/").dropLast().map(String.init)
        return (2...max(2, folders.count)).compactMap { count in
            count <= folders.count ? folders.prefix(count).joined(separator: "/") : nil
        }
    }

    public static func isLibrary(_ entry: PCloudEntry) -> Bool {
        let names = Set((entry.contents ?? []).filter(\.isfolder).map(\.name))
        return names.contains(itemsFolder) && names.contains(metadataFolder)
    }

    public static func discoverLibrary(root: PCloudEntry, at basePath: String = "") -> String? {
        var candidates: [String] = []
        let base = basePath == "/" ? "" : basePath
        collectLibraryCandidates(root, at: base, into: &candidates)
        func parked(_ path: String) -> Bool {
            path.split(separator: "/").contains { $0.hasPrefix("_") }
        }
        func depth(_ path: String) -> Int {
            path.split(separator: "/").count
        }
        return candidates.min { a, b in
            (parked(a) ? 1 : 0, depth(a), a) < (parked(b) ? 1 : 0, depth(b), b)
        }
    }

    private static func collectLibraryCandidates(_ entry: PCloudEntry, at path: String,
                                                 into candidates: inout [String]) {
        guard entry.isfolder else { return }
        if isLibrary(entry) {
            candidates.append(path.isEmpty ? "/" : path)
        }
        for child in entry.contents ?? [] where child.isfolder {
            collectLibraryCandidates(child, at: path + "/" + child.name, into: &candidates)
        }
    }

    public static let enhancedFolder = itemsFolder + "/" + enhanced

    public static func flicksFolder(in stage: PCloudEntry) -> String? {
        let fitting = (stage.contents ?? []).filter { $0.isfolder && $0.name != videos && $0.name != images }
        return fitting.count == 1 ? fitting[0].name : nil
    }

    public static func listedFolders(flicksFolder: String?) -> [String] {
        let videosFolders = [originals, enhanced].map { listedFolder(stage: $0, itemType: videos, presentation: flat) }
        let flicksFolders = flicksFolder.map { folder in
            [enhanced, originals].map { listedFolder(stage: $0, itemType: folder, presentation: flat) }
        } ?? []
        return videosFolders + flicksFolders
    }

    private static func listedFolder(stage: String, itemType: String, presentation: String) -> String {
        [itemsFolder, stage, itemType, presentation].joined(separator: "/")
    }

    public static func rekeyedByFileName(_ entries: Set<String>, against current: Set<String>) -> Set<String> {
        var byFileName: [String: [String]] = [:]
        for entry in current {
            guard let name = filename(ofVideo: entry) else { continue }
            byFileName[name, default: []].append(entry)
        }
        return Set(entries.map { entry in
            guard entry.contains("/"), !entry.hasPrefix(itemsFolder + "/"),
                  let name = filename(ofVideo: entry),
                  let matches = byFileName[name], matches.count == 1 else { return entry }
            return matches[0]
        })
    }

    public struct MetadataBranch: Hashable, Sendable {
        public let listed: String

        public init(listed: String) {
            self.listed = listed
        }

        public func path(forLibrary libraryPath: String) -> String {
            libraryPath + "/" + LibraryPaths.metadataFolder + listed.dropFirst(LibraryPaths.itemsFolder.count)
        }

        public func sidecarPath(forVideo videoPath: String) -> String? {
            guard videoPath.hasPrefix(listed + "/") else { return nil }
            return LibraryPaths.dropExtension(String(videoPath.dropFirst(listed.count + 1)))
        }
    }

    static func dropExtension(_ path: String) -> String? {
        guard let dot = path.lastIndex(of: "."), !path[dot...].contains("/") else { return nil }
        let stem = String(path[..<dot])
        guard let last = stem.split(separator: "/", omittingEmptySubsequences: false).last,
              !last.isEmpty else { return nil }
        return stem
    }

    public static func filename(ofVideo path: String) -> String? {
        guard let last = path.split(separator: "/", omittingEmptySubsequences: false).last,
              !last.isEmpty else { return nil }
        return String(last)
    }

    public static func favoriteKey(forVideo path: String) -> String? {
        guard let filed = filed(path) else { return nil }
        return isAIVideo(path) ? filed.stem : dropExtension(path)
    }
}
