//
//  DesignStore.swift
//  gmogma
//
//  Keeps every design on disk and hands them to the browser and the editor.
//

import Foundation
import Observation

struct VersionRecord: Identifiable, Codable, Hashable {
    let id: UUID
    let createdAt: Date
    let label: String
    let preview: Data?
}

@Observable
final class DesignStore {
    private(set) var files: [DesignFile] = []

    @ObservationIgnored private let persistenceEnabled: Bool
    @ObservationIgnored private let storageURL: URL?
    @ObservationIgnored private let encoder: JSONEncoder
    @ObservationIgnored private let decoder: JSONDecoder
    @ObservationIgnored private var pendingSave: DispatchWorkItem?

    init(persistenceEnabled: Bool = true) {
        self.persistenceEnabled = persistenceEnabled

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder

        var directory: URL?
        if persistenceEnabled {
            let manager = FileManager.default
            if let base = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
                let folder = base.appendingPathComponent("gmogma", isDirectory: true)
                try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
                directory = folder
            }
        }
        self.storageURL = directory?.appendingPathComponent("designs.json")

        loadFromDisk()

        if files.isEmpty {
            files = DesignStore.starterDesigns()
            scheduleSave()
        }
    }

    // MARK: - Reading

    func file(id: UUID) -> DesignFile? {
        files.first { $0.id == id }
    }

    // MARK: - Writing

    @discardableResult
    func createDesign(
        kind: DocumentKind = .design,
        canvasWidth: Double = 390,
        canvasHeight: Double = 844,
        background: RGBAColor = RGBAColor(hex: 0xFFFFFF)
    ) -> DesignFile {
        let baseName = kind.newDocumentName
        let existingNames = Set(files.map { $0.name })
        var name = baseName
        var counter = 2
        while existingNames.contains(name) {
            name = "\(baseName) \(counter)"
            counter += 1
        }
        var design = DesignFile(name: name, kind: kind)
        if kind == .board {
            design.canvasWidth = 1000
            design.canvasHeight = 1400
        } else {
            design.canvasWidth = canvasWidth
            design.canvasHeight = canvasHeight
            design.backgroundColor = background
        }
        files.insert(design, at: 0)
        scheduleSave()
        return design
    }

    func update(_ design: DesignFile) {
        guard let index = files.firstIndex(where: { $0.id == design.id }) else { return }
        var updated = design
        updated.updatedAt = Date()
        files[index] = updated
        scheduleSave()
    }

    func rename(_ id: UUID, to name: String) {
        guard let index = files.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        files[index].name = trimmed.isEmpty ? "Untitled design" : trimmed
        files[index].updatedAt = Date()
        scheduleSave()
    }

    func duplicate(_ id: UUID) {
        guard let source = file(id: id) else { return }
        var copy = source
        copy.id = UUID()
        copy.name = source.name + " copy"
        copy.createdAt = Date()
        copy.updatedAt = Date()
        copy.isStarred = false
        copy.isTrashed = false
        copy.layers = source.layers.map { layer in
            var duplicated = layer
            duplicated.id = UUID()
            return duplicated
        }
        files.insert(copy, at: 0)
        scheduleSave()
    }

    func toggleStar(_ id: UUID) {
        guard let index = files.firstIndex(where: { $0.id == id }) else { return }
        files[index].isStarred.toggle()
        files[index].updatedAt = Date()
        scheduleSave()
    }

    func moveToTrash(_ id: UUID) {
        guard let index = files.firstIndex(where: { $0.id == id }) else { return }
        files[index].isTrashed = true
        files[index].isStarred = false
        files[index].updatedAt = Date()
        scheduleSave()
    }

    func restore(_ id: UUID) {
        guard let index = files.firstIndex(where: { $0.id == id }) else { return }
        files[index].isTrashed = false
        files[index].updatedAt = Date()
        scheduleSave()
    }

    func deleteForever(_ id: UUID) {
        files.removeAll { $0.id == id }
        scheduleSave()
    }

    /// Deletes every trashed design for good, along with the versions saved for it.
    @discardableResult
    func emptyTrash() -> Int {
        let trashed = files.filter { $0.isTrashed }
        guard !trashed.isEmpty else { return 0 }
        for design in trashed {
            removeVersions(for: design.id)
        }
        files.removeAll { $0.isTrashed }
        scheduleSave()
        return trashed.count
    }

    private func removeVersions(for fileID: UUID) {
        guard persistenceEnabled,
              let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { return }
        let folder = base
            .appendingPathComponent("gmogma", isDirectory: true)
            .appendingPathComponent("versions", isDirectory: true)
            .appendingPathComponent(fileID.uuidString, isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
    }

    // MARK: - Storage

    /// Bytes used by the saved files, their versions and their comments.
    func storageUsage() -> Int {
        let manager = FileManager.default
        var total = 0

        if let storageURL,
           let attributes = try? manager.attributesOfItem(atPath: storageURL.path),
           let size = attributes[.size] as? Int {
            total += size
        }

        if let root = versionsRoot,
           let enumerator = manager.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let url as URL in enumerator {
                if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                    total += size
                }
            }
        }

        return total
    }

    // MARK: - Versions

    private var versionsRoot: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let folder = base
            .appendingPathComponent("gmogma", isDirectory: true)
            .appendingPathComponent("versions", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func versionsFolder(for fileID: UUID) -> URL? {
        guard let root = versionsRoot else { return nil }
        let folder = root.appendingPathComponent(fileID.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    func versions(for fileID: UUID) -> [VersionRecord] {
        guard let folder = versionsFolder(for: fileID),
              let data = try? Data(contentsOf: folder.appendingPathComponent("index.json")),
              let records = try? decoder.decode([VersionRecord].self, from: data)
        else { return [] }
        return records.sorted { $0.createdAt > $1.createdAt }
    }

    func snapshot(for fileID: UUID, versionID: UUID) -> DesignFile? {
        guard let folder = versionsFolder(for: fileID),
              let data = try? Data(contentsOf: folder.appendingPathComponent("\(versionID.uuidString).json")),
              let file = try? decoder.decode(DesignFile.self, from: data)
        else { return nil }
        return file
    }

    @discardableResult
    func recordVersion(_ design: DesignFile, label: String, preview: Data?) -> VersionRecord? {
        guard persistenceEnabled, let folder = versionsFolder(for: design.id) else { return nil }

        guard let snapshotData = try? encoder.encode(design) else { return nil }

        let record = VersionRecord(id: UUID(), createdAt: Date(), label: label, preview: preview)
        let snapshotURL = folder.appendingPathComponent("\(record.id.uuidString).json")
        guard (try? snapshotData.write(to: snapshotURL, options: .atomic)) != nil else { return nil }

        var records = versions(for: design.id)
        records.insert(record, at: 0)

        while records.count > 30 {
            let dropped = records.removeLast()
            try? FileManager.default.removeItem(
                at: folder.appendingPathComponent("\(dropped.id.uuidString).json")
            )
        }

        if let indexData = try? encoder.encode(records) {
            try? indexData.write(to: folder.appendingPathComponent("index.json"), options: .atomic)
        }

        return record
    }

    // MARK: - Persistence

    private func loadFromDisk() {
        guard let storageURL,
              let data = try? Data(contentsOf: storageURL),
              let decoded = try? decoder.decode([DesignFile].self, from: data)
        else { return }
        files = decoded
    }

    private func scheduleSave() {
        guard persistenceEnabled else { return }
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.writeToDisk()
        }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func writeToDisk() {
        guard let storageURL, let data = try? encoder.encode(files) else { return }
        try? data.write(to: storageURL, options: .atomic)
    }

    // MARK: - Starter content

    static func starterDesigns() -> [DesignFile] {
        let now = Date()

        var landing = DesignFile(name: "Market landing")
        landing.createdAt = now.addingTimeInterval(-172_800)
        landing.updatedAt = now.addingTimeInterval(-240)
        landing.layers = [
            DesignLayer(kind: .rectangle, name: "Hero", x: 0, y: 0, width: 390, height: 360, fill: RGBAColor(hex: 0x17171A)),
            DesignLayer(kind: .ellipse, name: "Accent", x: 258, y: 52, width: 104, height: 104, fill: .iris),
            DesignLayer(kind: .ellipse, name: "Coral dot", x: 40, y: 262, width: 54, height: 54, fill: RGBAColor(hex: 0xFF9C8A)),
            DesignLayer(kind: .rectangle, name: "Headline", x: 32, y: 146, width: 246, height: 24, fill: .white, cornerRadius: 12),
            DesignLayer(kind: .rectangle, name: "Sub headline", x: 32, y: 182, width: 182, height: 24, fill: RGBAColor(hex: 0xFFFFFF, alpha: 0.55), cornerRadius: 12),
            DesignLayer(kind: .rectangle, name: "Button", x: 32, y: 244, width: 150, height: 44, fill: .iris, cornerRadius: 22),
            DesignLayer(kind: .rectangle, name: "Card", x: 24, y: 400, width: 164, height: 184, fill: RGBAColor(hex: 0xF1F1F4), cornerRadius: 18),
            DesignLayer(kind: .rectangle, name: "Card", x: 202, y: 400, width: 164, height: 184, fill: RGBAColor(hex: 0xE7E7EC), cornerRadius: 18),
            DesignLayer(kind: .rectangle, name: "Photo", x: 44, y: 420, width: 124, height: 96, fill: RGBAColor(hex: 0xD7D7E2), cornerRadius: 12),
            DesignLayer(kind: .rectangle, name: "Photo", x: 222, y: 420, width: 124, height: 96, fill: RGBAColor(hex: 0xD0D0DC), cornerRadius: 12),
            DesignLayer(kind: .rectangle, name: "Caption", x: 44, y: 532, width: 110, height: 12, fill: RGBAColor(hex: 0xC9C9D4), cornerRadius: 6),
            DesignLayer(kind: .rectangle, name: "Caption", x: 222, y: 532, width: 110, height: 12, fill: RGBAColor(hex: 0xC4C4D0), cornerRadius: 6),
            DesignLayer(kind: .rectangle, name: "Footer", x: 24, y: 700, width: 342, height: 80, fill: RGBAColor(hex: 0xF6F6F8), cornerRadius: 20),
            DesignLayer(kind: .rectangle, name: "Save", x: 262, y: 724, width: 80, height: 32, fill: .iris, cornerRadius: 16)
        ]

        var dashboard = DesignFile(name: "Team dashboard")
        dashboard.createdAt = now.addingTimeInterval(-345_600)
        dashboard.updatedAt = now.addingTimeInterval(-7_200)
        dashboard.layers = [
            DesignLayer(kind: .rectangle, name: "Background", x: 0, y: 0, width: 390, height: 844, fill: RGBAColor(hex: 0xF7F7F9)),
            DesignLayer(kind: .rectangle, name: "Header", x: 0, y: 0, width: 390, height: 150, fill: RGBAColor(hex: 0x17171A)),
            DesignLayer(kind: .rectangle, name: "Title", x: 28, y: 64, width: 170, height: 20, fill: .white, cornerRadius: 10),
            DesignLayer(kind: .rectangle, name: "Subtitle", x: 28, y: 96, width: 120, height: 12, fill: RGBAColor(hex: 0xFFFFFF, alpha: 0.5), cornerRadius: 6),
            DesignLayer(kind: .ellipse, name: "Avatar", x: 318, y: 56, width: 44, height: 44, fill: .iris),
            DesignLayer(kind: .rectangle, name: "Stat", x: 24, y: 182, width: 164, height: 116, fill: .white, cornerRadius: 18),
            DesignLayer(kind: .rectangle, name: "Stat", x: 202, y: 182, width: 164, height: 116, fill: .white, cornerRadius: 18),
            DesignLayer(kind: .rectangle, name: "Stat", x: 24, y: 314, width: 164, height: 116, fill: .white, cornerRadius: 18),
            DesignLayer(kind: .rectangle, name: "Stat", x: 202, y: 314, width: 164, height: 116, fill: .white, cornerRadius: 18),
            DesignLayer(kind: .rectangle, name: "Chart card", x: 24, y: 450, width: 342, height: 236, fill: .white, cornerRadius: 20),
            DesignLayer(kind: .rectangle, name: "Bar", x: 52, y: 570, width: 30, height: 80, fill: .iris, cornerRadius: 6),
            DesignLayer(kind: .rectangle, name: "Bar", x: 100, y: 530, width: 30, height: 120, fill: .iris, cornerRadius: 6),
            DesignLayer(kind: .rectangle, name: "Bar", x: 148, y: 594, width: 30, height: 56, fill: .amber, cornerRadius: 6),
            DesignLayer(kind: .rectangle, name: "Bar", x: 196, y: 510, width: 30, height: 140, fill: .iris, cornerRadius: 6),
            DesignLayer(kind: .rectangle, name: "Bar", x: 244, y: 554, width: 30, height: 96, fill: .iris, cornerRadius: 6),
            DesignLayer(kind: .rectangle, name: "Bar", x: 292, y: 490, width: 30, height: 160, fill: .iris, cornerRadius: 6),
            DesignLayer(kind: .rectangle, name: "Axis", x: 52, y: 656, width: 270, height: 6, fill: RGBAColor(hex: 0xE6E6EC), cornerRadius: 3),
            DesignLayer(kind: .rectangle, name: "Toolbar", x: 24, y: 712, width: 342, height: 64, fill: RGBAColor(hex: 0x17171A), cornerRadius: 20),
            DesignLayer(kind: .ellipse, name: "Action", x: 44, y: 730, width: 28, height: 28, fill: .iris)
        ]

        return [landing, dashboard]
    }
}
