//
//  VQSavedStore.swift
//  VideoQuran
//
//  Port of ReelsBookmarksStore: saved ayahs (single or range) with tags and a personal note.
//  Built-in tags match Android: Read Later, Memorize, Study, Make Video.
//

import Foundation
import QuranKit
import SwiftUI

struct VQTag: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var colorHex: UInt32
    let builtIn: Bool

    var color: Color { hex(colorHex) }
}

struct VQSavedAyah: Identifiable, Hashable, Codable {
    let sura: Int
    let startAyah: Int
    let endAyah: Int
    var tagIds: [String]
    var note: String
    var savedAt: Date

    var id: String { "\(sura):\(startAyah)-\(endAyah)" }
    var reference: String { startAyah == endAyah ? "\(sura):\(startAyah)" : "\(sura):\(startAyah)–\(endAyah)" }
    var verses: [AyahNumber] { VQQuranRepository.shared.verses(sura: sura, from: startAyah, to: endAyah) }
}

@MainActor
final class VQSavedStore: ObservableObject {
    static let shared = VQSavedStore()

    static let readLaterId = "read_later"
    static let builtInTags: [VQTag] = [
        VQTag(id: readLaterId, name: "Read Later", colorHex: 0x1C9C7B, builtIn: true),
        VQTag(id: "memorize", name: "Memorize", colorHex: 0x5B8DEF, builtIn: true),
        VQTag(id: "study", name: "Study", colorHex: 0xE0A43A, builtIn: true),
        VQTag(id: "make_video", name: "Make Video", colorHex: 0xD9637A, builtIn: true),
    ]
    static let palette: [UInt32] = [0x1C9C7B, 0x5B8DEF, 0xE0A43A, 0xD9637A, 0x9B6DD6, 0x3FA7B5, 0x8C9A4B, 0xC0784A]

    @Published private(set) var items: [VQSavedAyah] = []
    @Published private(set) var tags: [VQTag] = VQSavedStore.builtInTags

    private let fileURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("saved_tags.json")

    private struct Snapshot: Codable {
        var items: [VQSavedAyah]
        var tags: [VQTag]
    }

    private init() {
        if let data = try? Data(contentsOf: fileURL), let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) {
            items = snapshot.items
            let custom = snapshot.tags.filter { !$0.builtIn }
            let builtIns = Self.builtInTags.map { builtIn in snapshot.tags.first { $0.id == builtIn.id } ?? builtIn }
            tags = builtIns + custom
        }
    }

    // MARK: - Queries

    /// The saved entry covering `verse`, if any.
    func entry(containing verse: AyahNumber) -> VQSavedAyah? {
        items.first { $0.sura == verse.sura.suraNumber && ($0.startAyah ... $0.endAyah).contains(verse.ayah) }
    }

    func entry(for verses: [AyahNumber]) -> VQSavedAyah? {
        guard let first = verses.first, let last = verses.last else { return nil }
        return items.first { $0.sura == first.sura.suraNumber && $0.startAyah == first.ayah && $0.endAyah == last.ayah }
    }

    func isSaved(_ verses: [AyahNumber]) -> Bool { entry(for: verses) != nil }

    func count(for tagId: String?) -> Int {
        guard let tagId else { return items.count }
        return items.filter { $0.tagIds.contains(tagId) }.count
    }

    func tag(_ id: String) -> VQTag? { tags.first { $0.id == id } }

    // MARK: - Mutations

    /// Saves (or updates) a selection. With no tags it lands in Read Later, like Android.
    @discardableResult
    func save(_ verses: [AyahNumber], tagIds: [String], note: String) -> VQSavedAyah? {
        guard let first = verses.first, let last = verses.last else { return nil }
        let resolvedTags = tagIds.isEmpty ? [Self.readLaterId] : tagIds
        let entry = VQSavedAyah(
            sura: first.sura.suraNumber, startAyah: first.ayah, endAyah: last.ayah,
            tagIds: resolvedTags, note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            savedAt: self.entry(for: verses)?.savedAt ?? Date()
        )
        items.removeAll { $0.id == entry.id }
        items.insert(entry, at: 0)
        persist()
        return entry
    }

    func remove(_ entry: VQSavedAyah) {
        items.removeAll { $0.id == entry.id }
        persist()
    }

    func toggleQuickSave(_ verses: [AyahNumber]) {
        if let existing = entry(for: verses) {
            remove(existing)
        } else {
            save(verses, tagIds: [], note: "")
        }
    }

    /// Returns `false` when a tag with this name already exists.
    @discardableResult
    func addTag(named rawName: String) -> VQTag? {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !tags.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else { return nil }
        let tag = VQTag(id: UUID().uuidString, name: name, colorHex: Self.palette[tags.count % Self.palette.count], builtIn: false)
        tags.append(tag)
        persist()
        return tag
    }

    func rename(_ tag: VQTag, to rawName: String) -> Bool {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty,
              !tags.contains(where: { $0.id != tag.id && $0.name.caseInsensitiveCompare(name) == .orderedSame }),
              let index = tags.firstIndex(where: { $0.id == tag.id }) else { return false }
        tags[index].name = name
        persist()
        return true
    }

    func recolor(_ tag: VQTag, to colorHex: UInt32) {
        guard let index = tags.firstIndex(where: { $0.id == tag.id }) else { return }
        tags[index].colorHex = colorHex
        persist()
    }

    /// Deletes a custom tag; verses left with no tag stay under Read Later.
    func delete(_ tag: VQTag) {
        guard !tag.builtIn else { return }
        tags.removeAll { $0.id == tag.id }
        items = items.map { item in
            var item = item
            item.tagIds.removeAll { $0 == tag.id }
            if item.tagIds.isEmpty { item.tagIds = [Self.readLaterId] }
            return item
        }
        persist()
    }

    private func persist() {
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(Snapshot(items: items, tags: tags)) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
