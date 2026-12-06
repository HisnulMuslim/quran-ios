//
//  RemoteBackgroundService.swift
//  Quran
//
//  Created for Kannada Quran App.
//

import Foundation
import UIKit
import VLogging

public final class RemoteBackgroundService {
    public static let shared = RemoteBackgroundService()

    private struct CatalogCacheMetadata: Codable {
        let lastFetchEpochSeconds: TimeInterval
        let cacheTtlHours: Int
    }

    public static let defaultCacheTtlHours = 24
    private static let minCacheTtlHours = 1
    private static let maxCacheTtlHours = 168

    private let primaryCatalogURL: URL
    private let fallbackCatalogURL: URL
    private static let maxVideoCacheBytes: Int64 = 120 * 1024 * 1024
    private let cacheDirectory: URL
    private let dataLoader: @Sendable (URLRequest) async throws -> (Data, URLResponse)
    private let nowProvider: @Sendable () -> Date
    private let videoLock = NSLock()
    private var inFlightVideoDownloads: [String: Task<URL, Error>] = [:]
    private var videoProgressHandlers: [String: [UUID: @Sendable (Int) -> Void]] = [:]
    private let thumbnailCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 150
        cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()

    private convenience init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let defaultDir = caches.appendingPathComponent("remote_ayah_backgrounds", isDirectory: true)
        #if DEBUG
        let primary = URL(string: "https://quran-files.hisnulmuslimdua.com/data/api-test/backgrounds.json")!
        let fallback = URL(string: "https://quran-files.hisnulmuslimdua.com/data/api/backgrounds.json")!
        #else
        let primary = URL(string: "https://quran-files.hisnulmuslimdua.com/data/api/backgrounds.json")!
        let fallback = URL(string: "https://quran-files.hisnulmuslimdua.com/data/api-test/backgrounds.json")!
        #endif
        self.init(
            cacheDirectory: defaultDir,
            primaryCatalogURL: primary,
            fallbackCatalogURL: fallback
        )
    }

    internal init(
        cacheDirectory: URL,
        primaryCatalogURL: URL,
        fallbackCatalogURL: URL,
        dataLoader: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse) = {
            try await URLSession.shared.data(for: $0)
        },
        nowProvider: @escaping @Sendable () -> Date = Date.init
    ) {
        self.cacheDirectory = cacheDirectory
        self.primaryCatalogURL = primaryCatalogURL
        self.fallbackCatalogURL = fallbackCatalogURL
        self.dataLoader = dataLoader
        self.nowProvider = nowProvider
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    private var catalogCacheFile: URL {
        cacheDirectory.appendingPathComponent("catalog_cache.json")
    }

    private var catalogMetaFile: URL {
        cacheDirectory.appendingPathComponent("catalog_meta.json")
    }

    private static func clampTtlHours(_ hours: Int?) -> Int {
        let raw = hours ?? defaultCacheTtlHours
        return min(maxCacheTtlHours, max(minCacheTtlHours, raw))
    }

    private func loadCacheMetadata() -> CatalogCacheMetadata? {
        guard let data = try? Data(contentsOf: catalogMetaFile) else { return nil }
        return try? JSONDecoder().decode(CatalogCacheMetadata.self, from: data)
    }

    private func saveCacheMetadata(ttlHours: Int, now: Date) {
        let meta = CatalogCacheMetadata(
            lastFetchEpochSeconds: now.timeIntervalSince1970,
            cacheTtlHours: ttlHours
        )
        if let encoded = try? JSONEncoder().encode(meta) {
            try? encoded.write(to: catalogMetaFile, options: .atomic)
        }
    }

    internal func shouldAutoFetch(now: Date? = nil) -> Bool {
        let currentNow = now ?? nowProvider()
        guard let cached = cachedCatalog(), !cached.isEmpty,
              let meta = loadCacheMetadata(),
              meta.lastFetchEpochSeconds > 0 else {
            return true
        }
        let elapsed = currentNow.timeIntervalSince1970 - meta.lastFetchEpochSeconds
        if elapsed < 0 { return true }
        let ttlSeconds = TimeInterval(Self.clampTtlHours(meta.cacheTtlHours) * 60 * 60)
        return elapsed >= ttlSeconds
    }

    public func cachedCatalog() -> [RemoteAyahBackgroundItem]? {
        guard FileManager.default.fileExists(atPath: catalogCacheFile.path),
              let data = try? Data(contentsOf: catalogCacheFile),
              let catalog = try? JSONDecoder().decode(RemoteAyahBackgroundCatalog.self, from: data) else {
            return nil
        }
        return catalog.allItems
    }

    private func fetchAndPersistCatalog(from url: URL, now: Date) async throws -> [RemoteAyahBackgroundItem] {
        var request = URLRequest(url: url, timeoutInterval: 12)
        // Bypass URLSession HTTP cache once our client TTL expires or on manual refresh.
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await dataLoader(request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw URLError(.badServerResponse)
        }
        let catalog = try JSONDecoder().decode(RemoteAyahBackgroundCatalog.self, from: data)
        try? data.write(to: catalogCacheFile, options: .atomic)
        saveCacheMetadata(ttlHours: Self.clampTtlHours(catalog.cacheTtlHours), now: now)
        let items = catalog.allItems
        pruneOrphanedCache(keeping: items)
        return items
    }

    public func fetchCatalog(forceRefresh: Bool = false) async throws -> [RemoteAyahBackgroundItem] {
        let now = nowProvider()
        if !forceRefresh, !shouldAutoFetch(now: now), let cached = cachedCatalog(), !cached.isEmpty {
            return cached
        }

        do {
            return try await fetchAndPersistCatalog(from: primaryCatalogURL, now: now)
        } catch {
            logger.warning("RemoteBackgroundService: primary catalog failed (\(error)), trying fallback...")
            do {
                return try await fetchAndPersistCatalog(from: fallbackCatalogURL, now: now)
            } catch {
                // If network fails completely, return locally cached catalog if available
                if let cached = cachedCatalog(), !cached.isEmpty {
                    logger.info("RemoteBackgroundService: network unavailable, using disk-cached catalog (\(cached.count) items)")
                    return cached
                }
                throw error
            }
        }
    }

    public func cachedMemoryThumbnail(for id: String) -> UIImage? {
        thumbnailCache.object(forKey: id as NSString)
    }

    public func cachedThumbnail(for id: String) -> UIImage? {
        if let mem = cachedMemoryThumbnail(for: id) {
            return mem
        }
        let fileURL = cacheDirectory.appendingPathComponent("thumb_\(id).jpg")
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let image = Self.decodedThumbnail(from: data) else {
            return nil
        }
        cacheMemoryThumbnail(image, for: id)
        return image
    }

    /// Loads a decoded, display-ready thumbnail from memory or background disk/network I/O without blocking the main thread.
    public func loadThumbnail(for item: RemoteAyahBackgroundItem) async -> UIImage? {
        if let mem = cachedMemoryThumbnail(for: item.id) {
            return mem
        }

        let fileURL = cacheDirectory.appendingPathComponent("thumb_\(item.id).jpg")
        if let diskImage = await Task.detached(priority: .userInitiated, operation: { () -> UIImage? in
            guard FileManager.default.fileExists(atPath: fileURL.path),
                  let data = try? Data(contentsOf: fileURL) else {
                return nil
            }
            return Self.decodedThumbnail(from: data)
        }).value {
            cacheMemoryThumbnail(diskImage, for: item.id)
            return diskImage
        }

        guard let url = URL(string: item.thumbnailUrl),
              let (data, _) = try? await URLSession.shared.data(from: url) else {
            return nil
        }
        let prepared = await Task.detached(priority: .userInitiated, operation: { () -> UIImage? in
            try? data.write(to: fileURL, options: .atomic)
            return Self.decodedThumbnail(from: data)
        }).value
        if let prepared {
            cacheMemoryThumbnail(prepared, for: item.id)
        }
        return prepared
    }

    public func downloadAndCacheThumbnail(for item: RemoteAyahBackgroundItem) async -> UIImage? {
        await loadThumbnail(for: item)
    }

    /// Returns cached item IDs across disk files in a single directory scan.
    public func cachedBackgroundIds() -> Set<String> {
        guard let files = try? FileManager.default.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) else {
            return []
        }
        var ids = Set<String>()
        for file in files {
            let name = file.lastPathComponent
            if name.hasPrefix("vid_") && name.hasSuffix(".mp4") {
                let id = String(name.dropFirst("vid_".count).dropLast(".mp4".count))
                ids.insert(id)
            } else if !name.hasPrefix("thumb_") && name.hasSuffix(".jpg") {
                let id = String(name.dropLast(".jpg".count))
                ids.insert(id)
            }
        }
        return ids
    }

    private func cacheMemoryThumbnail(_ image: UIImage, for id: String) {
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        thumbnailCache.setObject(image, forKey: id as NSString, cost: max(1, cost))
    }

    private static func decodedThumbnail(from data: Data) -> UIImage? {
        guard let raw = UIImage(data: data) else { return nil }
        let target = CGSize(width: 320, height: 320)
        return raw.preparingThumbnail(of: target) ?? raw.preparingForDisplay() ?? raw
    }

    public func hasCachedImage(for id: String) -> Bool {
        let fileURL = cacheDirectory.appendingPathComponent("\(id).jpg")
        return FileManager.default.fileExists(atPath: fileURL.path)
    }

    public func cachedImage(for id: String) -> UIImage? {
        let fileURL = cacheDirectory.appendingPathComponent("\(id).jpg")
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let image = UIImage(data: data) else {
            return nil
        }
        return image
    }

    public func downloadAndCacheImage(for item: RemoteAyahBackgroundItem) async throws -> UIImage {
        if let cached = cachedImage(for: item.id) {
            return cached
        }
        guard let imageUrl = item.imageUrl, let url = URL(string: imageUrl) else {
            throw URLError(.badURL)
        }
        let (data, _) = try await URLSession.shared.data(from: url)
        guard let image = UIImage(data: data) else {
            throw URLError(.cannotDecodeContentData)
        }
        let fileURL = cacheDirectory.appendingPathComponent("\(item.id).jpg")
        try? data.write(to: fileURL, options: .atomic)
        return image
    }

    public func cachedVideoURL(for id: String) -> URL? {
        let fileURL = cacheDirectory.appendingPathComponent("vid_\(id).mp4")
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let size = attrs[.size] as? Int64,
              size > 0 else {
            return nil
        }
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: fileURL.path)
        return fileURL
    }

    public func cachedVideoSizeBytes(for id: String) -> Int64? {
        let fileURL = cacheDirectory.appendingPathComponent("vid_\(id).mp4")
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let size = attrs[.size] as? Int64,
              size > 0 else {
            return nil
        }
        return size
    }

    public func downloadAndCacheVideo(
        for item: RemoteAyahBackgroundItem,
        progress: (@Sendable (Int) -> Void)? = nil
    ) async throws -> URL {
        if let cached = cachedVideoURL(for: item.id) {
            progress?(100)
            return cached
        }
        guard let urlStr = item.videoUrl, let url = URL(string: urlStr) else {
            throw URLError(.badURL)
        }

        let token = UUID()
        let task = videoLock.withLock { () -> Task<URL, Error> in
            if let progress {
                videoProgressHandlers[item.id, default: [:]][token] = progress
            }
            if let existing = inFlightVideoDownloads[item.id] {
                return existing
            }
            let created = Task<URL, Error> { [weak self] in
                guard let self else { throw CancellationError() }
                return try await self.performVideoDownload(id: item.id, url: url)
            }
            inFlightVideoDownloads[item.id] = created
            return created
        }

        defer {
            videoLock.withLock {
                videoProgressHandlers[item.id]?.removeValue(forKey: token)
                if videoProgressHandlers[item.id]?.isEmpty == true {
                    videoProgressHandlers.removeValue(forKey: item.id)
                }
            }
        }

        return try await task.value
    }

    private func performVideoDownload(id: String, url: URL) async throws -> URL {
        defer {
            videoLock.withLock {
                _ = inFlightVideoDownloads.removeValue(forKey: id)
            }
        }

        if let cached = cachedVideoURL(for: id) {
            notifyVideoProgress(id: id, percent: 100)
            return cached
        }

        let destURL = cacheDirectory.appendingPathComponent("vid_\(id).mp4")
        let tmpURL = cacheDirectory.appendingPathComponent("vid_\(id).mp4.tmp")
        try? FileManager.default.removeItem(at: tmpURL)

        var request = URLRequest(url: url, timeoutInterval: 60)
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }

        let totalExpected = response.expectedContentLength
        FileManager.default.createFile(atPath: tmpURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: tmpURL)
        defer { try? handle.close() }

        var buffer = [UInt8]()
        buffer.reserveCapacity(32_768)
        var downloaded: Int64 = 0
        var lastPct = -1

        for try await byte in bytes {
            buffer.append(byte)
            if buffer.count >= 32_768 {
                try handle.write(contentsOf: Data(buffer))
                downloaded += Int64(buffer.count)
                buffer.removeAll(keepingCapacity: true)
                if totalExpected > 0 {
                    let pct = min(99, Int((Double(downloaded) / Double(totalExpected)) * 100.0))
                    if pct != lastPct {
                        lastPct = pct
                        notifyVideoProgress(id: id, percent: pct)
                    }
                }
            }
        }
        if !buffer.isEmpty {
            try handle.write(contentsOf: Data(buffer))
            downloaded += Int64(buffer.count)
        }
        try handle.synchronize()
        try handle.close()

        guard downloaded > 0 else {
            try? FileManager.default.removeItem(at: tmpURL)
            throw URLError(.cannotDecodeContentData)
        }

        try? FileManager.default.removeItem(at: destURL)
        try FileManager.default.moveItem(at: tmpURL, to: destURL)
        trimVideoCacheIfNeeded(keeping: destURL)
        notifyVideoProgress(id: id, percent: 100)
        return destURL
    }

    private func notifyVideoProgress(id: String, percent: Int) {
        let handlers = videoLock.withLock {
            videoProgressHandlers[id].map { Array($0.values) } ?? []
        }
        for handler in handlers {
            handler(percent)
        }
    }

    private func trimVideoCacheIfNeeded(keeping protectedURL: URL) {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: cacheDirectory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]
        ) else {
            return
        }

        var entries: [(url: URL, size: Int64, modified: Date)] = []
        var totalSize: Int64 = 0
        for file in files {
            let name = file.lastPathComponent
            guard name.hasPrefix("vid_") && name.hasSuffix(".mp4") else { continue }
            let values = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let size = Int64(values?.fileSize ?? 0)
            let modified = values?.contentModificationDate ?? .distantPast
            entries.append((url: file, size: size, modified: modified))
            totalSize += size
        }

        guard totalSize > Self.maxVideoCacheBytes else { return }
        for entry in entries.sorted(by: { $0.modified < $1.modified }) {
            if totalSize <= Self.maxVideoCacheBytes { break }
            if entry.url == protectedURL { continue }
            if (try? FileManager.default.removeItem(at: entry.url)) != nil {
                totalSize -= entry.size
            }
        }
    }

    private func pruneOrphanedCache(keeping validItems: [RemoteAyahBackgroundItem]) {
        guard !validItems.isEmpty else { return }
        let validIds = Set(validItems.map { $0.id })
        guard let files = try? FileManager.default.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) else {
            return
        }
        for file in files {
            let filename = file.lastPathComponent
            if filename == catalogCacheFile.lastPathComponent ||
               filename == catalogMetaFile.lastPathComponent ||
               filename.hasSuffix(".tmp") {
                continue
            }

            var id = filename
                .replacingOccurrences(of: ".jpg", with: "")
                .replacingOccurrences(of: ".mp4", with: "")
            if id.hasPrefix("thumb_") {
                id = String(id.dropFirst("thumb_".count))
            } else if id.hasPrefix("vid_") {
                id = String(id.dropFirst("vid_".count))
            }
            if !validIds.contains(id) {
                try? FileManager.default.removeItem(at: file)
                logger.info("RemoteBackgroundService: pruned removed background from cache: \(filename)")
            }
        }
    }
}

