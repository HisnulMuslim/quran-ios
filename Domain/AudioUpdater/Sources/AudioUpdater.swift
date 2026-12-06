//
//  AudioUpdater.swift
//  Quran
//
//  Created by Afifi, Mohamed on 8/15/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import AudioTimingPersistence
import Crashing
import Foundation
import NetworkSupport
import QuranAudio
import ReciterService
import SystemDependencies
import Utilities
import VLogging

public final class AudioUpdater {
    // MARK: Lifecycle

    init(
        networkManager: NetworkManager,
        recitersRetriever: ReciterDataRetriever,
        fileSystem: FileSystem,
        time: SystemTime
    ) {
        networkService = AudioUpdatesNetworkManager(networkManager: networkManager)
        self.recitersRetriever = recitersRetriever
        self.fileSystem = fileSystem
        self.time = time
    }

    public init(baseURL: URL) {
        let networkManager = NetworkManager(baseURL: baseURL)
        networkService = AudioUpdatesNetworkManager(networkManager: networkManager)
        recitersRetriever = ReciterDataRetriever()
        fileSystem = DefaultFileSystem()
        time = DefaultSystemTime()
    }

    // MARK: Public

    /// What a manual check refreshed (Android AudioUpdateCheckResult).
    public struct CheckResult: Sendable {
        public let removedDatabases: Int
        public let removedAudioFiles: Int
        public var hasAnyUpdates: Bool { removedDatabases + removedAudioFiles > 0 }
    }

    /// "Check for updates" button: runs now, ignoring the check interval. Outdated timing databases
    /// and audio files are deleted so they re-download on next play.
    public func checkNow() async throws -> CheckResult {
        let updates = try await networkService.getAudioUpdates(revision: preferences.lastRevision)
        updateLastChecked()
        guard let updates else { return CheckResult(removedDatabases: 0, removedAudioFiles: 0) }
        preferences.updateCacheTtlHours(updates.cacheTtlHours)
        let reciters = await recitersRetriever.getReciters()
        return await update(reciters: reciters, updates: updates)
    }

    public func updateAudioIfNeeded() async {
        let downloadedReciters = try? fileSystem.contentsOfDirectory(at: Reciter.audioFiles, includingPropertiesForKeys: nil)
        if downloadedReciters?.isEmpty ?? true {
            return
        }

        // update if interval has passed since last checked
        let lastChecked = preferences.lastChecked
        if let lastChecked {
            let today = time.now
            let timePassed = today.timeIntervalSince(lastChecked)
            if timePassed < preferences.effectiveUpdateCheckInterval {
                return
            }
        }

        let lastRevision = preferences.lastRevision

        logger.notice("Running AudioUpdater for revision \(lastRevision)")
        do {
            let updates = try await networkService.getAudioUpdates(revision: lastRevision)
            updateLastChecked()
            if let updates {
                preferences.updateCacheTtlHours(updates.cacheTtlHours)
            }
            await update(updates)
        } catch {
            crasher.recordError(error, reason: "Audio Update request failed.")
        }
    }

    // MARK: Private

    private let recitersRetriever: ReciterDataRetriever
    private let networkService: AudioUpdatesNetworkManager
    private let preferences = AudioUpdatePreferences.shared
    private let md5Calculator = MD5Calculator()
    private let fileSystem: FileSystem
    private let time: SystemTime

    private func updateLastChecked() {
        preferences.lastChecked = time.now
    }

    private func update(_ updates: AudioUpdates?) async {
        guard let updates else {
            logger.notice("No new audio updates")
            return
        }
        let reciters = await recitersRetriever.getReciters()
        await update(reciters: reciters, updates: updates)
    }

    @discardableResult
    private func update(reciters: [Reciter], updates: AudioUpdates) async -> CheckResult {
        var removedDatabases = 0
        var removedAudioFiles = 0
        let reciters = Dictionary(uniqueKeysWithValues: reciters.map { ($0.directory.removingLastSlash, $0) })

        for update in updates.updates {
            guard let reciter = reciters[update.path.removingLastSlash] else {
                logger.warning("Couldn't find reciter with path: \(update.path)")
                continue
            }

            // not downloaded before
            if !fileSystem.fileExists(at: reciter.localFolder()) {
                continue
            }

            if await deleteDatabaseIfNeeded(for: reciter, update: update) { removedDatabases += 1 }

            for file in update.files where deleteFileIfNeeded(for: reciter, file: file) {
                removedAudioFiles += 1
            }
        }

        preferences.lastRevision = updates.currentRevision
        return CheckResult(removedDatabases: removedDatabases, removedAudioFiles: removedAudioFiles)
    }

    /// Returns true when an outdated file was deleted.
    private func deleteFileIfNeeded(for reciter: Reciter, file: AudioUpdates.Update.File) -> Bool {
        let directory = reciter.localFolder()
        let localFile = directory.appendingPathComponent(file.filename, isDirectory: false)
        if !fileSystem.fileExists(at: localFile) {
            return false
        }
        let localMD5 = try? md5Calculator.stringMD5(for: localFile.url)
        if localMD5 == file.md5 {
            return false
        }
        delete(localFile)
        return true
    }

    /// Returns true when an outdated timing database was deleted.
    private func deleteDatabaseIfNeeded(for reciter: Reciter, update: AudioUpdates.Update) async -> Bool {
        guard let dbFile = reciter.localDatabasePath, let zipFile = reciter.localZipPath else {
            return false
        }

        if !fileSystem.fileExists(at: dbFile) {
            // in case we failed to unzip the file, it could contain an old version
            delete(zipFile)
            return false
        }

        if await getDatabaseVersion(fileURL: dbFile.url) == update.databaseVersion {
            return false
        }

        // delete the reciter timings database
        delete(dbFile)
        delete(zipFile)
        return true
    }

    private func getDatabaseVersion(fileURL: URL) async -> Int? {
        do {
            let persistence = GRDBAyahTimingPersistence(fileURL: fileURL)
            return try await persistence.getVersion()
        } catch {
            logger.error("Error accessing the timing database. Error: \(error)")
            return nil
        }
    }

    private func delete(_ file: RelativeFilePath) {
        logger.notice("About to delete old audio file: \(file.path)")
        try? fileSystem.removeItem(at: file)
    }
}

private extension String {
    var removingLastSlash: String {
        if hasSuffix("/") {
            return String(dropLast())
        }
        return self
    }
}
