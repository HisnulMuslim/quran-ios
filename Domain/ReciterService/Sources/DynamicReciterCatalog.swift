//
//  DynamicReciterCatalog.swift
//

import Foundation
import NetworkSupport
import QuranAudio
import VLogging

public final class DynamicReciterCatalog: @unchecked Sendable {
    // MARK: Lifecycle

    public init(cacheDirectoryURL: URL? = nil) {
        let baseDirectory = cacheDirectoryURL
            ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        cacheFileURL = baseDirectory.appendingPathComponent("dynamic_qaris_catalog_v1.json", isDirectory: false)
    }

    // MARK: Public

    public static let shared = DynamicReciterCatalog()

    public static let defaultCacheTtlHours = 24
    public static let minCacheTtlHours = 1
    public static let maxCacheTtlHours = 168

    public static var paths: [String] {
        #if DEBUG
            return ["/data/api-test/qaris.json", "/data/api/qaris.json"]
        #else
            return ["/data/api/qaris.json"]
        #endif
    }

    public func effectiveCacheTtlHours() -> Int {
        lock.withLock {
            Self.clampTtlHours(loadSnapshotLocked()?.manifest.cacheTtlHours)
        }
    }

    public func shouldFetch(now: Date = Date()) -> Bool {
        lock.withLock {
            guard let snapshot = loadSnapshotLocked(),
                  let qaris = snapshot.manifest.qaris,
                  !qaris.isEmpty
            else {
                return true
            }
            let elapsed = now.timeIntervalSince1970 - snapshot.lastFetchedAtEpochSeconds
            if elapsed < 0 {
                return true
            }
            let ttlSeconds = TimeInterval(Self.clampTtlHours(snapshot.manifest.cacheTtlHours) * 3600)
            return elapsed >= ttlSeconds
        }
    }

    public func fetchAndCacheIfNeeded(
        baseURL: URL,
        session: NetworkSession = URLSession.shared,
        forceRefresh: Bool = false,
        now: Date = Date()
    ) async {
        guard forceRefresh || shouldFetch(now: now) else {
            return
        }

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        do {
            let data = try await networkManager.requestWithFallbackPaths(Self.paths)
            guard !data.isEmpty else {
                logger.info("DynamicReciterCatalog: Empty response for qaris catalog.")
                return
            }

            let manifest = try JSONDecoder().decode(RemoteQariManifest.self, from: data)
            guard manifest.qaris != nil else {
                logger.info("DynamicReciterCatalog: Manifest missing qaris array.")
                return
            }

            let snapshot = CachedSnapshot(
                lastFetchedAtEpochSeconds: now.timeIntervalSince1970,
                manifest: manifest
            )
            saveSnapshot(snapshot)
        } catch where NetworkError.isMissingHTTPResource(error) {
            logger.info("DynamicReciterCatalog: Remote qaris catalog not available yet (\(error)).")
        } catch {
            logger.error("DynamicReciterCatalog: Failed to refresh qaris catalog. \(error)")
        }
    }

    public func applyCachedCatalog(
        to baseReciters: [Reciter],
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> [Reciter] {
        let manifest = lock.withLock { loadSnapshotLocked()?.manifest }
        guard let manifest else {
            return baseReciters
        }
        return apply(manifest: manifest, to: baseReciters, preferredLanguages: preferredLanguages)
    }

    public func preferredDefaultReciterId(from reciters: [Reciter]) -> Int? {
        let candidateId = lock.withLock {
            let manifest = loadSnapshotLocked()?.manifest
            return manifest?.iosDefaultQariId ?? manifest?.defaultQariId
        }
        guard let candidateId else {
            return nil
        }
        return reciters.contains(where: { $0.id == candidateId }) ? candidateId : nil
    }

    // MARK: Internal

    struct RemoteQariManifest: Codable, Sendable {
        let version: Int?
        let cacheTtlHours: Int?
        let replaceBaseList: Bool?
        let defaultQariId: Int?
        let iosDefaultQariId: Int?
        let qaris: [RemoteQariItem]?
    }

    struct RemoteQariItem: Codable, Sendable {
        let id: Int
        let enabled: Bool?
        let targets: [String]?
        let title: String?
        let label: String?
        let name: String?
        let names: [String: String]?
        let urlPattern: String?
        let url: String?
        let path: String?
        let db: String?
        let hasGaplessAlternative: Bool?
        let databaseZipUrl: String?
        let category: String?
        let sortOrder: Int?
    }

    struct CachedSnapshot: Codable, Sendable {
        let lastFetchedAtEpochSeconds: TimeInterval
        let manifest: RemoteQariManifest
    }

    func apply(
        manifest: RemoteQariManifest,
        to baseReciters: [Reciter],
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> [Reciter] {
        guard let remoteItems = manifest.qaris, !remoteItems.isEmpty else {
            return baseReciters
        }

        let baseById = Dictionary(baseReciters.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let baseOrderById = Dictionary(baseReciters.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { first, _ in first })

        var appScopedById: [Int: (item: RemoteQariItem, specificity: Int, order: Int)] = [:]
        for (index, item) in remoteItems.enumerated() {
            guard let specificity = Self.targetSpecificity(targets: item.targets) else {
                continue
            }
            if let existing = appScopedById[item.id] {
                if specificity >= existing.specificity {
                    appScopedById[item.id] = (item, specificity, index)
                }
            } else {
                appScopedById[item.id] = (item, specificity, index)
            }
        }

        if appScopedById.isEmpty {
            return baseReciters
        }

        let disabledIds = Set(appScopedById.values.filter { $0.item.enabled == false }.map(\.item.id))
        var mergedById: [Int: (reciter: Reciter, sortOrder: Int)] = [:]

        if manifest.replaceBaseList != true {
            for reciter in baseReciters where !disabledIds.contains(reciter.id) {
                mergedById[reciter.id] = (reciter, baseOrderById[reciter.id] ?? reciter.id)
            }
        }

        for entry in appScopedById.values.sorted(by: { $0.order < $1.order }) {
            let item = entry.item
            if item.enabled == false {
                mergedById.removeValue(forKey: item.id)
                continue
            }

            let base = baseById[item.id]
            guard let reciter = buildReciter(
                from: item,
                base: base,
                preferredLanguages: preferredLanguages
            ) else {
                continue
            }
            let effectiveSortOrder = item.sortOrder ?? baseOrderById[item.id] ?? (10_000 + entry.order)
            mergedById[item.id] = (reciter, effectiveSortOrder)
        }

        let resolved = mergedById.values
            .sorted { lhs, rhs in
                if lhs.sortOrder != rhs.sortOrder {
                    return lhs.sortOrder < rhs.sortOrder
                }
                return lhs.reciter.id < rhs.reciter.id
            }
            .map(\.reciter)

        return resolved.isEmpty ? baseReciters : resolved
    }

    // MARK: Private

    private let lock = NSLock()
    private let cacheFileURL: URL
    private var inMemorySnapshot: CachedSnapshot?

    private static func clampTtlHours(_ hours: Int?) -> Int {
        let raw = hours ?? defaultCacheTtlHours
        return min(maxCacheTtlHours, max(minCacheTtlHours, raw))
    }

    /// Returns specificity priority if the entry applies to iOS (`2` for explicit `"ios"`, `1` for `"app"`/untargeted),
    /// or `nil` if scoped only to other platforms (e.g. `"video"`).
    private static func targetSpecificity(targets: [String]?) -> Int? {
        guard let targets, !targets.isEmpty else {
            return 1
        }
        let normalized = Set(targets.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        if normalized.contains("ios") {
            return 2
        }
        if normalized.contains("app") {
            return 1
        }
        return nil
    }

    private func loadSnapshotLocked() -> CachedSnapshot? {
        if let inMemorySnapshot {
            return inMemorySnapshot
        }
        guard FileManager.default.fileExists(atPath: cacheFileURL.path),
              let data = try? Data(contentsOf: cacheFileURL),
              let decoded = try? JSONDecoder().decode(CachedSnapshot.self, from: data)
        else {
            return nil
        }
        inMemorySnapshot = decoded
        return decoded
    }

    private func saveSnapshot(_ snapshot: CachedSnapshot) {
        lock.withLock {
            inMemorySnapshot = snapshot
            do {
                let directory = cacheFileURL.deletingLastPathComponent()
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let data = try JSONEncoder().encode(snapshot)
                try data.write(to: cacheFileURL, options: .atomic)
            } catch {
                logger.error("DynamicReciterCatalog: Failed to persist cache snapshot. \(error)")
            }
        }
    }

    private func buildReciter(
        from item: RemoteQariItem,
        base: Reciter?,
        preferredLanguages: [String]
    ) -> Reciter? {
        let rawDirectory = item.path?.trimmingCharacters(in: .whitespacesAndNewlines)
        let directory: String
        if let rawDirectory, !rawDirectory.isEmpty {
            guard Self.isSafeDirectory(rawDirectory) else {
                return nil
            }
            directory = rawDirectory
        } else if let base {
            directory = base.directory
        } else {
            return nil
        }

        let rawURLPattern = item.urlPattern?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? item.url?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedAudioURL: URL
        let resolvedPattern: String?

        if let rawURLPattern, !rawURLPattern.isEmpty {
            guard let parsed = Self.parseAudioURL(from: rawURLPattern) else {
                return nil
            }
            resolvedAudioURL = parsed.directoryURL
            resolvedPattern = parsed.pattern
        } else if let base {
            resolvedAudioURL = base.audioURL
            resolvedPattern = base.audioURLPattern
        } else {
            return nil
        }

        let resolvedAudioType: AudioType
        if let rawDb = item.db?.trimmingCharacters(in: .whitespacesAndNewlines) {
            resolvedAudioType = rawDb.isEmpty ? .gapped : .gapless(databaseName: rawDb)
        } else if let base {
            resolvedAudioType = base.audioType
        } else {
            resolvedAudioType = .gapped
        }

        let resolvedDatabaseZipURL: URL?
        if let rawZip = item.databaseZipUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawZip.isEmpty
        {
            resolvedDatabaseZipURL = Self.validatedHTTPSURL(rawZip)
        } else {
            resolvedDatabaseZipURL = base?.databaseZipURL
        }

        let resolvedCategory = Self.parseCategory(item.category) ?? base?.category ?? .arabic
        let resolvedHasGaplessAlternative = item.hasGaplessAlternative ?? base?.hasGaplessAlternative ?? false
        let nameKey = base?.nameKey ?? item.label?.trimmingCharacters(in: .whitespacesAndNewlines) ?? directory
        let customLocalizedName = Self.resolveCustomLocalizedName(
            item: item,
            base: base,
            preferredLanguages: preferredLanguages
        )

        return Reciter(
            id: item.id,
            nameKey: nameKey,
            directory: directory,
            audioURL: resolvedAudioURL,
            audioType: resolvedAudioType,
            hasGaplessAlternative: resolvedHasGaplessAlternative,
            category: resolvedCategory,
            customLocalizedName: customLocalizedName,
            audioURLPattern: resolvedPattern,
            databaseZipURL: resolvedDatabaseZipURL
        )
    }

    private static func isSafeDirectory(_ path: String) -> Bool {
        !path.isEmpty
            && !path.contains("..")
            && !path.hasPrefix("/")
            && !path.hasSuffix("/")
            && !path.contains("\\")
    }

    private static func validatedHTTPSURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              let host = url.host,
              !host.isEmpty
        else {
            return nil
        }
        return url
    }

    private static func parseAudioURL(from rawPattern: String) -> (directoryURL: URL, pattern: String?)? {
        let trimmed = rawPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        let containsPlaceholder = trimmed.contains("%03d") || trimmed.contains("%d")

        if containsPlaceholder {
            let probe = trimmed
                .replacingOccurrences(of: "%03d", with: "001")
                .replacingOccurrences(of: "%d", with: "1")
            guard let probeURL = validatedHTTPSURL(probe) else {
                return nil
            }
            let dirURL = probeURL.deletingLastPathComponent()
            return (dirURL, trimmed)
        }

        guard let directURL = validatedHTTPSURL(trimmed) else {
            return nil
        }
        return (directURL, nil)
    }

    private static func parseCategory(_ raw: String?) -> Reciter.Category? {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !normalized.isEmpty
        else {
            return nil
        }
        switch normalized {
        case "arabic":
            return .arabic
        case "english", "translation":
            return .english
        case "arabicenglish", "arabic_english", "arabic-english":
            return .arabicEnglish
        default:
            return nil
        }
    }

    private static func resolveCustomLocalizedName(
        item: RemoteQariItem,
        base: Reciter?,
        preferredLanguages: [String]
    ) -> String? {
        if let names = item.names, !names.isEmpty {
            let normalizedNames = Dictionary(
                names.compactMap { key, value -> (String, String)? in
                    let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmedValue.isEmpty else {
                        return nil
                    }
                    return (key.lowercased(), trimmedValue)
                },
                uniquingKeysWith: { first, _ in first }
            )

            for language in preferredLanguages {
                let lowered = language.lowercased()
                if let exact = normalizedNames[lowered] {
                    return exact
                }
                if let baseLang = lowered.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init),
                   let match = normalizedNames[baseLang]
                {
                    return match
                }
            }

            if base == nil {
                if let english = normalizedNames["en"] {
                    return english
                }
                if let first = normalizedNames.values.first {
                    return first
                }
            }
        }

        if let explicitName = item.name?.trimmingCharacters(in: .whitespacesAndNewlines),
           !explicitName.isEmpty
        {
            return explicitName
        }

        if base == nil {
            if let label = item.label?.trimmingCharacters(in: .whitespacesAndNewlines),
               !label.isEmpty
            {
                return label
            }
            return item.path?.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return nil
    }
}
