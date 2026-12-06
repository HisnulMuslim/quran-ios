//
//  AudioUpdaterTests.swift
//
//
//  Created by Mohamed Afifi on 2023-05-07.
//

import Foundation
import NetworkSupportFake
import ReciterServiceFake
import SystemDependenciesFake
import XCTest
@testable import AudioUpdater
@testable import NetworkSupport
@testable import QuranAudio
@testable import ReciterService

class AudioUpdaterTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        preferences.reset()

        session = NetworkSessionFake(queue: .main, delegate: nil)
        fileSystem = FileSystemFake()
        time = SystemTimeFake()
        bundle = SystemBundleFake()

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        updater = AudioUpdater(
            networkManager: networkManager,
            recitersRetriever: ReciterDataRetriever(bundle: bundle),
            fileSystem: fileSystem,
            time: time
        )

        // Prepare data
        setUpReciters()
        setUpFileSystem()
        time.now = now
    }

    override func tearDown() async throws {
        Reciter.cleanUpAudio()
    }

    func test_updateAudioIfNeeded_noDownloads() async {
        fileSystem.filesInDirectory = [:]

        await updater.updateAudioIfNeeded()
        XCTAssertEqual(fileSystem.removedItems, [])
        XCTAssertNil(preferences.lastChecked)
        XCTAssertEqual(preferences.lastRevision, 1)
    }

    func test_updateAudioIfNeeded_noUpdates() async throws {
        let now = Date(timeIntervalSince1970: 0)
        time.now = now

        let updates = AudioUpdates(currentRevision: 45, updates: [])
        try nextUpdates(updates)

        await updater.updateAudioIfNeeded()

        XCTAssertEqual(Set(fileSystem.removedItems), [])
        XCTAssertEqual(preferences.lastRevision, 45)
    }

    func test_updateAudioIfNeeded_gapped_removeFiles() async throws {
        let update = makeUpdate(reciter: gappedReciter, files: [file1, file2])
        let updates = AudioUpdates(currentRevision: 1945, updates: [update])
        try nextUpdates(updates)

        await updater.updateAudioIfNeeded()

        XCTAssertEqual(Set(fileSystem.removedItems), [
            gappedReciter.localFolder().appendingPathComponent(file1, isDirectory: false).url,
            gappedReciter.localFolder().appendingPathComponent(file2, isDirectory: false).url,
        ])
        XCTAssertEqual(preferences.lastRevision, updates.currentRevision)
        XCTAssertEqual(preferences.lastChecked, time.now)

        let nextUpdate = AudioUpdates(currentRevision: updates.currentRevision + 1, updates: [update])

        // Try again same day
        time.now = Date(timeInterval: AudioUpdatePreferences.updateCheckInterval / 2, since: now)
        try nextUpdates(nextUpdate)

        await updater.updateAudioIfNeeded()
        XCTAssertEqual(preferences.lastRevision, updates.currentRevision)

        // Try again after 7 days
        time.now = Date(timeInterval: AudioUpdatePreferences.updateCheckInterval + 1, since: now)
        try nextUpdates(nextUpdate)

        await updater.updateAudioIfNeeded()
        XCTAssertEqual(preferences.lastRevision, nextUpdate.currentRevision)
        XCTAssertEqual(preferences.lastChecked, time.now)
    }

    func test_updateAudioIfNeeded_gapless_removeFileAndZip() async throws {
        let update = makeUpdate(reciter: gaplessReciter, files: [file1])
        let updates = AudioUpdates(currentRevision: 45, updates: [update])
        try nextUpdates(updates)

        await updater.updateAudioIfNeeded()

        XCTAssertEqual(Set(fileSystem.removedItems), [
            gaplessReciter.gaplessDatabaseZipPath.url,
            gaplessReciter.localFolder().appendingPathComponent(file1, isDirectory: false).url,
        ])
        XCTAssertEqual(preferences.lastRevision, updates.currentRevision)
        XCTAssertEqual(preferences.lastChecked, time.now)

        let nextUpdate = AudioUpdates(currentRevision: updates.currentRevision + 1, updates: [update])

        // Try again same day
        time.now = Date(timeInterval: AudioUpdatePreferences.updateCheckInterval / 2, since: now)
        try nextUpdates(nextUpdate)

        await updater.updateAudioIfNeeded()
        XCTAssertEqual(preferences.lastRevision, updates.currentRevision)

        // Try again after 7 days
        time.now = Date(timeInterval: AudioUpdatePreferences.updateCheckInterval + 1, since: now)
        try nextUpdates(nextUpdate)

        await updater.updateAudioIfNeeded()
        XCTAssertEqual(preferences.lastRevision, nextUpdate.currentRevision)
        XCTAssertEqual(preferences.lastChecked, time.now)
    }

    func test_updateAudioIfNeeded_gapless_removeDatabase() async throws {
        try gaplessReciter.prepareGaplessReciterForTests(unZip: true)

        fileSystem.files.insert(gaplessReciter.gaplessDatabasePath.url)

        let update = makeUpdate(reciter: gaplessReciter, databaseVersion: 100, files: [])
        let updates = AudioUpdates(currentRevision: 19, updates: [update])
        try nextUpdates(updates)

        await updater.updateAudioIfNeeded()

        XCTAssertEqual(Set(fileSystem.removedItems), [
            gaplessReciter.gaplessDatabaseZipPath.url,
            gaplessReciter.gaplessDatabasePath.url,
        ])
        XCTAssertEqual(preferences.lastRevision, updates.currentRevision)
        XCTAssertEqual(preferences.lastChecked, time.now)
    }

    func test_updateAudioIfNeeded_gapless_upToDateDatabase() async throws {
        try gaplessReciter.prepareGaplessReciterForTests(unZip: true)
        fileSystem.files.insert(gaplessReciter.gaplessDatabasePath.url)

        let update = makeUpdate(reciter: gaplessReciter, databaseVersion: 6, files: [])
        let updates = AudioUpdates(currentRevision: 19, updates: [update])
        try nextUpdates(updates)

        await updater.updateAudioIfNeeded()

        XCTAssertEqual(Set(fileSystem.removedItems), [])
        XCTAssertEqual(preferences.lastRevision, updates.currentRevision)
        XCTAssertEqual(preferences.lastChecked, time.now)
    }

    func test_updateAudioIfNeeded_noUpdates_decodingErrorGraceful() async throws {
        let now = Date(timeIntervalSince1970: 0)
        time.now = now

        let requestRevision = preferences.lastRevision
        let path = AudioUpdatesNetworkManager.path(revision: requestRevision)
        let request = NetworkManager.request(
            baseURL: baseURL,
            path: path,
            parameters: []
        )
        // Simulate a 404 response by returning non-JSON data
        session.dataResults[request.url!] = .success("Not Found".data(using: .utf8)!)

        await updater.updateAudioIfNeeded()

        XCTAssertEqual(Set(fileSystem.removedItems), [])
        XCTAssertEqual(preferences.lastRevision, 1)
        XCTAssertNotNil(preferences.lastChecked)
    }

    func test_updateAudioIfNeeded_honorsRemoteCacheTtlHoursAndPreservesOn404() async throws {
        let updates = AudioUpdates(currentRevision: 45, updates: [], cacheTtlHours: 2)
        try nextUpdates(updates)

        await updater.updateAudioIfNeeded()
        XCTAssertEqual(preferences.lastRevision, 45)
        XCTAssertEqual(preferences.cachedTtlHours, 2)
        XCTAssertEqual(preferences.effectiveUpdateCheckInterval, 2 * 60 * 60)

        // Prepare next revision (rev 46)
        let nextUpdate = AudioUpdates(currentRevision: 46, updates: [], cacheTtlHours: 6)
        try nextUpdates(nextUpdate)

        // At +1h (within 2h TTL): skipped
        time.now = Date(timeInterval: 1 * 60 * 60, since: now)
        await updater.updateAudioIfNeeded()
        XCTAssertEqual(preferences.lastRevision, 45)

        // At +2h + 1s (past 2h TTL, still well under default 7d): fetches and applies rev 46
        time.now = Date(timeInterval: 2 * 60 * 60 + 1, since: now)
        await updater.updateAudioIfNeeded()
        XCTAssertEqual(preferences.lastRevision, 46)
        XCTAssertEqual(preferences.cachedTtlHours, 6)

        // Subsequent 404 (non-JSON) preserves previously saved 6h TTL instead of resetting
        let path = AudioUpdatesNetworkManager.path(revision: 46)
        let req = NetworkManager.request(baseURL: baseURL, path: path, parameters: [])
        session.dataResults[req.url!] = .success("Not Found".data(using: .utf8)!)
        time.now = Date(timeInterval: 10 * 60 * 60, since: now)
        await updater.updateAudioIfNeeded()
        XCTAssertEqual(preferences.cachedTtlHours, 6)
    }

    func test_updateAudioIfNeeded_http403And404ReturnCleanlyAndPreserveTtl() async throws {
        // Seed initial 6h TTL at revision 45
        try nextUpdates(AudioUpdates(currentRevision: 45, updates: [], cacheTtlHours: 6))
        await updater.updateAudioIfNeeded()
        XCTAssertEqual(preferences.lastRevision, 45)
        XCTAssertEqual(preferences.cachedTtlHours, 6)

        // All candidate paths return HTTP 403 / HTTP 404 (e.g. unpublished audio_updates_v45.json)
        let paths = AudioUpdatesNetworkManager.paths(revision: 45)
        for (index, path) in paths.enumerated() {
            let req = NetworkManager.request(baseURL: baseURL, path: path, parameters: [])
            let status = index == 0 ? "HTTP 404" : "HTTP 403"
            session.dataResults[req.url!] = .failure(NetworkError.serverError(status))
        }

        let checkTime = Date(timeInterval: 7 * 60 * 60, since: now)
        time.now = checkTime
        await updater.updateAudioIfNeeded()

        XCTAssertEqual(preferences.lastRevision, 45)
        XCTAssertEqual(preferences.cachedTtlHours, 6)
        XCTAssertEqual(preferences.lastChecked, checkTime)
    }

    func test_audioUpdatesNetworkManager_fallsBackToProductionInDebug() async throws {
        let paths = AudioUpdatesNetworkManager.paths(revision: 40)
        guard paths.count > 1 else {
            return
        }

        let testReq = NetworkManager.request(baseURL: baseURL, path: paths[0], parameters: [])
        let prodReq = NetworkManager.request(baseURL: baseURL, path: paths[1], parameters: [])

        session.dataResults[testReq.url!] = .failure(NetworkError.serverError("HTTP 404"))
        let expected = AudioUpdates(currentRevision: 42, updates: [], cacheTtlHours: 12)
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        session.dataResults[prodReq.url!] = .success(try encoder.encode(expected))

        let manager = AudioUpdatesNetworkManager(networkManager: NetworkManager(session: session, baseURL: baseURL))
        let result = try await manager.getAudioUpdates(revision: 40)
        XCTAssertEqual(result?.currentRevision, 42)
        XCTAssertEqual(result?.cacheTtlHours, 12)
    }

    func test_audioUpdatesNetworkManager_decodesLiteralCamelCaseCacheTtlHours() async throws {
        let paths = AudioUpdatesNetworkManager.paths(revision: 39)
        let req = NetworkManager.request(baseURL: baseURL, path: paths[0], parameters: [])
        let literalJson = """
        {"current_revision":40,"cacheTtlHours":24,"updates":[{"url":"https://mirrors.quranicaudio.com/tvquran/maher_al_mu3aiqly/","path":"maher_al_muaiqly","database_version":4,"files":[{"filename":"076.mp3","md5":"7cad52681b0a286ecc72185c348e0254"}]}]}
        """
        session.dataResults[req.url!] = .success(Data(literalJson.utf8))

        let manager = AudioUpdatesNetworkManager(networkManager: NetworkManager(session: session, baseURL: baseURL))
        let result = try await manager.getAudioUpdates(revision: 39)
        XCTAssertEqual(result?.currentRevision, 40)
        XCTAssertEqual(result?.cacheTtlHours, 24)
        XCTAssertEqual(result?.updates.first?.databaseVersion, 4)
        XCTAssertEqual(result?.updates.first?.files.first?.filename, "076.mp3")
    }

    // MARK: Private

    private var updater: AudioUpdater!
    private var session: NetworkSessionFake!
    private var fileSystem: FileSystemFake!
    private var time: SystemTimeFake!
    private var bundle: SystemBundleFake!
    private var preferences = AudioUpdatePreferences.shared

    private let now = Date(timeIntervalSince1970: 0)

    private let reciters: [Reciter] = [.gaplessReciter, .gappedReciter]
    private let gappedReciter: Reciter = .gappedReciter
    private let gaplessReciter: Reciter = .gaplessReciter

    private let baseURL = URL(validURL: "http://example.com")
    private let file1 = "1.mp3"
    private let file2 = "2.mp3"

    private func setUpReciters() {
        let recitersPlist = "reciters.plist"
        bundle.arrays = [recitersPlist: reciters.map { $0.toPlistDictionary() } as NSArray]
    }

    private func setUpFileSystem() {
        fileSystem.filesInDirectory[Reciter.audioFiles.url] = reciters.map { URL(fileURLWithPath: $0.directory) }
        fileSystem.files = Set(reciters.flatMap { reciter in
            [
                reciter.localFolder().url,
                reciter.localFolder().appendingPathComponent(file1, isDirectory: false).url,
                reciter.localFolder().appendingPathComponent(file1, isDirectory: false).url,
                reciter.localFolder().appendingPathComponent(file2, isDirectory: false).url,
            ]
        })
    }

    private func makeUpdate(reciter: Reciter, databaseVersion: Int? = nil, files: [String]) -> AudioUpdates.Update {
        AudioUpdates.Update(
            path: reciter.directory,
            databaseVersion: databaseVersion,
            files: files.map { AudioUpdates.Update.File(filename: $0, md5: "") }
        )
    }

    private func nextUpdates(_ updates: AudioUpdates) throws {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let requestRevision = preferences.lastRevision
        let path = AudioUpdatesNetworkManager.path(revision: requestRevision)
        let request = NetworkManager.request(
            baseURL: baseURL,
            path: path,
            parameters: []
        )
        session.dataResults[request.url!] = .success(try encoder.encode(updates))
    }
}
