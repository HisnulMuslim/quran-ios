//
//  VQTranslationCatalog.swift
//  VideoQuran
//
//  Port of ReelsTranslationCatalog: a single active translation chosen from a curated
//  list (`translations_reels.json`), with offline English bundled in the app.
//

import Foundation
import QuranText
import TranslationPersistence
import TranslationService
import Utilities
import VLogging

struct VQTranslationItem: Identifiable, Hashable, Decodable {
    let id: Int
    let displayName: String
    let translator: String?
    let languageCode: String
    let languageNative: String?
    let languageEnglish: String?
    let fileUrl: String
    let fileName: String
    let currentVersion: Int?
    let bundled: Bool?

    var isBundled: Bool { bundled ?? (fileName == VQTranslationCatalog.bundledEnglishFileName) }
    var languageTitle: String { languageNative ?? languageEnglish ?? languageCode.uppercased() }
}

@MainActor
final class VQTranslationCatalog: ObservableObject {
    static let shared = VQTranslationCatalog()

    nonisolated static let bundledEnglishId = 2
    nonisolated static let bundledEnglishFileName = "quran.ensi.db"

    @Published private(set) var items: [VQTranslationItem] = VQTranslationCatalog.defaultItems
    @Published private(set) var installedIds: Set<Int> = []
    @Published private(set) var downloadProgress: [Int: Double] = [:]
    /// Installed translations whose catalog `current_version` is newer (Android hasTranslationUpdate).
    @Published private(set) var outdatedIds: Set<Int> = []
    @Published private(set) var isUpdatingAll = false

    private let persistence = GRDBActiveTranslationsPersistence(directory: VQConstants.databasesURL)
    private var localRetriever: LocalTranslationsRetriever { LocalTranslationsRetriever(databasesURL: VQConstants.databasesURL) }
    private let cacheURL = VQConstants.databasesURL.appendingPathComponent("translations_reels.json")

    private init() {
        if let data = try? Data(contentsOf: cacheURL), let parsed = Self.parse(data), !parsed.isEmpty {
            items = parsed
        }
    }

    // MARK: - Install state

    func refreshInstalled() async {
        let local = (try? await localRetriever.getLocalTranslations()) ?? []
        installedIds = Set(local.filter(\.isDownloaded).map(\.id))
        let catalogVersions = Dictionary(items.map { ($0.id, $0.currentVersion ?? 0) }, uniquingKeysWith: { first, _ in first })
        outdatedIds = Set(local.compactMap { translation in
            guard let installed = translation.installedVersion, installed > 0,
                  let current = catalogVersions[translation.id], current > installed else { return nil }
            return translation.id
        })
    }

    func hasUpdate(_ item: VQTranslationItem) -> Bool { outdatedIds.contains(item.id) }

    /// Re-downloads an installed translation at the catalog's newer version.
    func update(_ item: VQTranslationItem) async throws {
        let local = (try? await localRetriever.getLocalTranslations()) ?? []
        guard var stored = local.first(where: { $0.id == item.id }) else { return }
        let newer = makeTranslation(item)
        // Record the new version first; unzipping the download then marks it installed.
        stored = Translation(
            id: stored.id, displayName: newer.displayName, translator: newer.translator, translatorForeign: nil,
            fileURL: newer.fileURL, fileName: newer.fileName, languageCode: newer.languageCode,
            version: newer.version, installedVersion: stored.installedVersion
        )
        try await persistence.update(stored)
        try await download(item)
    }

    /// Android "Update All": updates every outdated translation in turn.
    func updateAll() async -> Bool {
        guard !isUpdatingAll else { return true }
        isUpdatingAll = true
        defer { isUpdatingAll = false }
        var allSucceeded = true
        for item in items where outdatedIds.contains(item.id) {
            do { try await update(item) } catch { allSucceeded = false }
        }
        await refreshInstalled()
        return allSucceeded
    }

    func isInstalled(_ item: VQTranslationItem) -> Bool { installedIds.contains(item.id) }

    func item(withId id: Int?) -> VQTranslationItem? {
        guard let id else { return nil }
        return items.first { $0.id == id }
    }

    /// The `Translation` record to read text from, or `nil` for Arabic only.
    func activeTranslation(id: Int?) async -> Translation? {
        guard let id else { return nil }
        let local = (try? await localRetriever.getLocalTranslations()) ?? []
        return local.first { $0.id == id && $0.isDownloaded }
    }

    // MARK: - Bundled English

    func installBundledEnglishIfNeeded() async throws {
        guard let english = items.first(where: { $0.id == Self.bundledEnglishId }) ?? Self.defaultItems.first else { return }
        let translation = makeTranslation(english)
        let destination = translation.localPath.url
        if !FileManager.default.fileExists(atPath: destination.path),
           let bundled = Bundle.main.url(forResource: "quran.ensi", withExtension: "db") {
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: bundled, to: destination)
        }
        let existing = try await persistence.retrieveAll()
        if !existing.contains(where: { $0.id == translation.id }) {
            try await persistence.insert(translation)
        }
        await refreshInstalled()
        syncSelectedTranslation(VQSettings.shared.activeTranslationId)
    }

    // MARK: - Activation & download

    /// Makes `item` the single active translation, downloading it first when needed.
    func activate(_ item: VQTranslationItem?) async throws {
        if let item, !isInstalled(item) {
            try await download(item)
        }
        VQSettings.shared.activeTranslationId = item?.id
        // Picking a translation should make it visible, even after an earlier "Arabic Only" choice.
        if item != nil, VQSettings.shared.displayMode == .arabic { VQSettings.shared.displayMode = .both }
        syncSelectedTranslation(item?.id)
    }

    func download(_ item: VQTranslationItem) async throws {
        guard downloadProgress[item.id] == nil else { return }
        downloadProgress[item.id] = 0
        defer { downloadProgress[item.id] = nil }

        let translation = makeTranslation(item)
        let existing = try await persistence.retrieveAll()
        if !existing.contains(where: { $0.id == translation.id }) {
            try await persistence.insert(translation)
        }

        let downloader = TranslationsDownloader(downloader: VQContainer.shared.downloadManager)
        let response = try await downloader.download(translation)
        for try await progress in response.progress where progress.total > 0 {
            downloadProgress[item.id] = progress.progress
        }

        // Unzips the downloaded archive and records the installed version.
        let local = try await localRetriever.getLocalTranslations()
        guard local.contains(where: { $0.id == item.id && $0.isDownloaded }) else {
            throw URLError(.cannotDecodeContentData)
        }
        await refreshInstalled()
    }

    private func syncSelectedTranslation(_ id: Int?) {
        SelectedTranslationsPreferences.shared.selectedTranslationIds = id.map { [$0] } ?? []
    }

    private func makeTranslation(_ item: VQTranslationItem) -> Translation {
        Translation(
            id: item.id,
            displayName: item.displayName,
            translator: item.translator,
            translatorForeign: nil,
            fileURL: URL(validURL: item.fileUrl),
            fileName: item.fileName,
            languageCode: item.languageCode,
            version: item.currentVersion ?? 1
        )
    }

    // MARK: - Remote catalog

    func refreshRemoteCatalog() async {
        let url = VQConstants.apiBase.appendingPathComponent("translations_reels.json")
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let parsed = Self.parse(data), !parsed.isEmpty else { return }
            items = parsed
            try? data.write(to: cacheURL, options: .atomic)
            await refreshInstalled()
        } catch {
            logger.warning("VideoQuran: translation catalog refresh failed: \(error)")
        }
    }

    private struct CatalogResponse: Decodable { let data: [VQTranslationItem] }

    nonisolated static func parse(_ data: Data) -> [VQTranslationItem]? {
        guard let response = try? JSONDecoder().decode(CatalogResponse.self, from: data) else { return nil }
        return response.data.filter { $0.fileUrl.hasPrefix("https://") && isSafeFileName($0.fileName) }
    }

    nonisolated static func isSafeFileName(_ name: String) -> Bool {
        !name.isEmpty && !name.contains("/") && !name.contains("..") && name.hasSuffix(".db")
    }

    // MARK: - Defaults (mirrors ReelsTranslationCatalog.defaultCatalog)

    nonisolated static let defaultItems: [VQTranslationItem] = [
        item(2, "English (Sahih International)", "Sahih International", "en", "English", "quran.ensi.db", bundled: true),
        item(3, "اردو (مولانا محمد جوناگڑھی)", "مولانا محمد جوناگڑھی", "ur", "اردو", "quran.ur.junagarhi.db"),
        item(4, "മലയാളം (അബ്ദുൽ ഹമീദ് & കുഞ്ഞി മുഹമ്മദ്)", "ചെറിയമുണ്ടം അബ്ദുൽ ഹമീദ് & കുഞ്ഞി മുഹമ്മദ്", "ml", "മലയാളം", "quran.ml.kunhi.db"),
        item(5, "தமிழ் (உமர் ஷரீஃப்)", "உமர் ஷரீஃப்", "ta", "தமிழ்", "quran.ta.omar.db"),
        item(6, "हिन्दी (मौलाना अज़ीज़ुल हक़ अल-उमरी)", "मौलाना अज़ीज़ुल हक़ अल-उमरी", "hi", "हिन्दी", "quran.hi.omari.db"),
        item(1, "ಕನ್ನಡ (ಹಂಝಾ ಪುತ್ತೂರು - ಕಿಂಗ್ ಫಹದ್ ಕಾಂಪ್ಲೆಕ್ಸ್)", "ಹಂಝಾ ಪುತ್ತೂರು", "kn", "ಕನ್ನಡ", "quran.kannada.hamzah.db"),
        item(7, "বাংলা (তাইসিরুল কুরআন)", "তাইসিরুল কুরআন", "bn", "বাংলা", "quran.bn.taisirul.db"),
        item(8, "Bahasa Indonesia (King Fahd Complex)", "King Fahd Complex (Madinah)", "id", "Bahasa Indonesia", "quran.id.kingfahd.db"),
        item(9, "Türkçe (Rowwad Translation)", "Rowwad Translation Center", "tr", "Türkçe", "quran.tr.rwwad.db"),
    ]

    private nonisolated static func item(
        _ id: Int, _ name: String, _ translator: String, _ code: String, _ native: String, _ file: String, bundled: Bool = false
    ) -> VQTranslationItem {
        VQTranslationItem(
            id: id, displayName: name, translator: translator, languageCode: code,
            languageNative: native, languageEnglish: nil,
            fileUrl: "https://quran-files.hisnulmuslimdua.com/data/databases/\(file).zip",
            fileName: file, currentVersion: nil, bundled: bundled
        )
    }
}
