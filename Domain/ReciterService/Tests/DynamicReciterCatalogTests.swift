//
//  DynamicReciterCatalogTests.swift
//

import Foundation
import NetworkSupportFake
import QuranAudio
import QuranKit
import SystemDependenciesFake
import XCTest
@testable import NetworkSupport
@testable import ReciterService

final class DynamicReciterCatalogTests: XCTestCase {
    // MARK: Internal

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DynamicReciterCatalogTests-\(UUID().uuidString)", isDirectory: true)
        session = NetworkSessionFake(queue: .main, delegate: nil)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    func test_fetchAndCacheIfNeeded_honorsCacheTtlHoursAndForceRefresh() async throws {
        let catalog = DynamicReciterCatalog(cacheDirectoryURL: tempDir)
        let json = """
        {
          "version": 1,
          "cacheTtlHours": 2,
          "replaceBaseList": true,
          "defaultQariId": 9,
          "qaris": [
            {
              "id": 9,
              "enabled": true,
              "targets": ["app", "video"],
              "label": "Abdulaziz Az-Zahrani",
              "urlPattern": "https://example.com/zahrani/%03d.mp3",
              "path": "abdulaziz_zahrani",
              "db": "abdulaziz_zahrani",
              "databaseZipUrl": "https://cdn.example.com/db/abdulaziz_zahrani.zip",
              "sortOrder": 1
            }
          ]
        }
        """

        let primaryRequest = NetworkManager.request(baseURL: baseURL, path: DynamicReciterCatalog.paths[0])
        session.dataResults[primaryRequest.url!] = .success(Data(json.utf8))

        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertTrue(catalog.shouldFetch(now: t0))

        await catalog.fetchAndCacheIfNeeded(baseURL: baseURL, session: session, forceRefresh: false, now: t0)
        XCTAssertEqual(catalog.effectiveCacheTtlHours(), 2)
        XCTAssertFalse(catalog.shouldFetch(now: t0.addingTimeInterval(3600)))
        XCTAssertTrue(catalog.shouldFetch(now: t0.addingTimeInterval(2 * 3600 + 1)))

        // Persisted snapshot survives reload into a fresh DynamicReciterCatalog instance at same cache directory
        let reloaded = DynamicReciterCatalog(cacheDirectoryURL: tempDir)
        XCTAssertEqual(reloaded.effectiveCacheTtlHours(), 2)
        XCTAssertFalse(reloaded.shouldFetch(now: t0.addingTimeInterval(3600)))

        let applied = reloaded.applyCachedCatalog(to: [makeBaseReciter(id: 0, path: "minshawi", db: "minshawi")])
        XCTAssertEqual(applied.map(\.id), [9])
        XCTAssertEqual(reloaded.preferredDefaultReciterId(from: applied), 9)

        // Updated remote payload applies on forceRefresh even within cooldown
        let updatedJson = json.replacingOccurrences(of: "\"cacheTtlHours\": 2", with: "\"cacheTtlHours\": 12")
        session.dataResults[primaryRequest.url!] = .success(Data(updatedJson.utf8))
        await catalog.fetchAndCacheIfNeeded(
            baseURL: baseURL,
            session: session,
            forceRefresh: true,
            now: t0.addingTimeInterval(100)
        )
        XCTAssertEqual(catalog.effectiveCacheTtlHours(), 12)
    }

    func test_fetchAndCacheIfNeeded_fallsBackFromTestToProductionPath() async {
        let catalog = DynamicReciterCatalog(cacheDirectoryURL: tempDir)
        let paths = DynamicReciterCatalog.paths
        XCTAssertFalse(paths.isEmpty)

        if paths.count > 1 {
            let testReq = NetworkManager.request(baseURL: baseURL, path: paths[0])
            session.dataResults[testReq.url!] = .failure(NetworkError.serverError("HTTP 404"))
        }

        let prodPath = paths.last!
        let prodReq = NetworkManager.request(baseURL: baseURL, path: prodPath)
        let prodJson = """
        {
          "version": 1,
          "cacheTtlHours": 6,
          "replaceBaseList": true,
          "defaultQariId": 5,
          "qaris": [
            {
              "id": 5,
              "enabled": true,
              "targets": ["ios"],
              "label": "Maher",
              "urlPattern": "https://cdn.example.com/maher/%03d.mp3",
              "path": "maher_al_muaiqly",
              "db": "maher_al_muaiqly"
            }
          ]
        }
        """
        session.dataResults[prodReq.url!] = .success(Data(prodJson.utf8))

        await catalog.fetchAndCacheIfNeeded(baseURL: baseURL, session: session, forceRefresh: true)
        let resolved = catalog.applyCachedCatalog(to: [])
        XCTAssertEqual(resolved.map(\.id), [5])
        XCTAssertEqual(catalog.effectiveCacheTtlHours(), 6)
    }

    func test_apply_filtersTargets_appliesUrlPatternAndCustomZip_andRespectsReplaceBaseList() throws {
        let catalog = DynamicReciterCatalog(cacheDirectoryURL: tempDir)
        let baseReciters = [
            makeBaseReciter(id: 0, path: "minshawi", db: "minshawi"),
            makeBaseReciter(id: 1, path: "husary", db: "husary"),
            makeBaseReciter(id: 2, path: "basfar", db: "basfar"),
        ]

        let manifest = DynamicReciterCatalog.RemoteQariManifest(
            version: 1,
            cacheTtlHours: 24,
            replaceBaseList: true,
            defaultQariId: 23,
            iosDefaultQariId: 23,
            qaris: [
                // Base entry kept for app
                DynamicReciterCatalog.RemoteQariItem(
                    id: 0,
                    enabled: true,
                    targets: ["app", "video"],
                    title: nil,
                    label: "Minshawi Murattal",
                    name: nil,
                    names: nil,
                    urlPattern: "https://mirrors.example.com/minshawi/%03d.mp3",
                    url: nil,
                    path: "minshawi",
                    db: "minshawi",
                    hasGaplessAlternative: false,
                    databaseZipUrl: "https://cdn.example.com/zips/minshawi_custom.zip",
                    category: nil,
                    sortOrder: 0
                ),
                // Dual entry: video-only wbw + app entry for id=1 -> app entry wins, video entry excluded
                DynamicReciterCatalog.RemoteQariItem(
                    id: 1,
                    enabled: true,
                    targets: ["video"],
                    title: nil,
                    label: "Husary WBW",
                    name: nil,
                    names: nil,
                    urlPattern: "https://cdn.example.com/wbw/%d.mp3",
                    url: nil,
                    path: "husary_wbw",
                    db: "husary_wbw",
                    hasGaplessAlternative: false,
                    databaseZipUrl: nil,
                    category: nil,
                    sortOrder: 1
                ),
                DynamicReciterCatalog.RemoteQariItem(
                    id: 1,
                    enabled: true,
                    targets: ["app"],
                    title: nil,
                    label: "Husary",
                    name: nil,
                    names: nil,
                    urlPattern: "https://cdn.example.com/husary/%d.mp3",
                    url: nil,
                    path: "husary",
                    db: "husary",
                    hasGaplessAlternative: false,
                    databaseZipUrl: nil,
                    category: nil,
                    sortOrder: 1
                ),
                // Disabled entry excluded
                DynamicReciterCatalog.RemoteQariItem(
                    id: 2,
                    enabled: false,
                    targets: ["app"],
                    title: nil,
                    label: "Basfar",
                    name: nil,
                    names: nil,
                    urlPattern: "https://cdn.example.com/basfar/%03d.mp3",
                    url: nil,
                    path: "basfar",
                    db: "basfar",
                    hasGaplessAlternative: false,
                    databaseZipUrl: nil,
                    category: nil,
                    sortOrder: 2
                ),
                // Video-only entry excluded from iOS app list
                DynamicReciterCatalog.RemoteQariItem(
                    id: 14,
                    enabled: true,
                    targets: ["video"],
                    title: nil,
                    label: "Khalid Al-Jalil",
                    name: nil,
                    names: nil,
                    urlPattern: "https://cdn.example.com/jalil/%03d.mp3",
                    url: nil,
                    path: "khalid_jalil",
                    db: "khalid_jalil",
                    hasGaplessAlternative: false,
                    databaseZipUrl: nil,
                    category: nil,
                    sortOrder: 14
                ),
                // Brand new dynamic iOS reciter
                DynamicReciterCatalog.RemoteQariItem(
                    id: 23,
                    enabled: true,
                    targets: ["ios"],
                    title: nil,
                    label: "New Dynamic Reader",
                    name: nil,
                    names: ["en": "New Dynamic Reader", "ar": "قارئ جديد"],
                    urlPattern: "https://cdn.example.com/qdc/new_reader/%d.mp3",
                    url: nil,
                    path: "new_reader",
                    db: "new_reader",
                    hasGaplessAlternative: false,
                    databaseZipUrl: "https://cdn.example.com/zips/new_reader.zip",
                    category: "arabic",
                    sortOrder: 3
                ),
            ]
        )

        let resolved = catalog.apply(manifest: manifest, to: baseReciters, preferredLanguages: ["ar-SA"])
        XCTAssertEqual(resolved.map(\.id), [0, 1, 23])

        let r0 = try XCTUnwrap(resolved.first(where: { $0.id == 0 }))
        // Base reciter with only `label` preserves localizable `Readers.strings` nameKey (customLocalizedName stays nil)
        XCTAssertNil(r0.customLocalizedName)
        XCTAssertEqual(
            r0.databaseRemoteURL(baseURL: URL(validURL: "https://fallback.example.com"))?.absoluteString,
            "https://cdn.example.com/zips/minshawi_custom.zip"
        )

        let r1 = try XCTUnwrap(resolved.first(where: { $0.id == 1 }))
        let sura2 = try XCTUnwrap(Quran.hafsMadani1405.suras.first(where: { $0.suraNumber == 2 }))
        XCTAssertEqual(r1.remoteURL(sura: sura2).absoluteString, "https://cdn.example.com/husary/2.mp3")

        let r23 = try XCTUnwrap(resolved.first(where: { $0.id == 23 }))
        XCTAssertEqual(r23.customLocalizedName, "قارئ جديد")
        XCTAssertEqual(r23.localizedName, "قارئ جديد")
        XCTAssertEqual(r23.remoteURL(sura: sura2).absoluteString, "https://cdn.example.com/qdc/new_reader/2.mp3")
    }

    func test_apply_rejectsNonHttpsAndTraversalPaths_andOfflineFallbackPreservesBase() {
        let catalog = DynamicReciterCatalog(cacheDirectoryURL: tempDir)
        let baseReciters = [makeBaseReciter(id: 9, path: "zahrani", db: "zahrani")]

        // Offline empty cache returns base list
        XCTAssertEqual(catalog.applyCachedCatalog(to: baseReciters), baseReciters)

        let unsafeManifest = DynamicReciterCatalog.RemoteQariManifest(
            version: 1,
            cacheTtlHours: 24,
            replaceBaseList: true,
            defaultQariId: 99,
            iosDefaultQariId: nil,
            qaris: [
                // HTTP URL rejected
                DynamicReciterCatalog.RemoteQariItem(
                    id: 50,
                    enabled: true,
                    targets: ["app"],
                    title: nil,
                    label: "Insecure",
                    name: nil,
                    names: nil,
                    urlPattern: "http://insecure.example.com/%03d.mp3",
                    url: nil,
                    path: "insecure",
                    db: "insecure",
                    hasGaplessAlternative: false,
                    databaseZipUrl: nil,
                    category: nil,
                    sortOrder: 0
                ),
                // Path traversal rejected
                DynamicReciterCatalog.RemoteQariItem(
                    id: 51,
                    enabled: true,
                    targets: ["app"],
                    title: nil,
                    label: "Traversal",
                    name: nil,
                    names: nil,
                    urlPattern: "https://cdn.example.com/ok/%03d.mp3",
                    url: nil,
                    path: "../escape",
                    db: "escape",
                    hasGaplessAlternative: false,
                    databaseZipUrl: nil,
                    category: nil,
                    sortOrder: 1
                ),
            ]
        )

        // When all remote entries are invalid under replaceBaseList=true, safely falls back to base list
        let resolved = catalog.apply(manifest: unsafeManifest, to: baseReciters)
        XCTAssertEqual(resolved, baseReciters)
    }

    func test_resolveSelectedReciter_usesPreferredDefaultAndRecoversDisabledSavedId() throws {
        let catalog = DynamicReciterCatalog(cacheDirectoryURL: tempDir)
        let manifest = DynamicReciterCatalog.RemoteQariManifest(
            version: 1,
            cacheTtlHours: 24,
            replaceBaseList: false,
            defaultQariId: 5,
            iosDefaultQariId: 9,
            qaris: [
                DynamicReciterCatalog.RemoteQariItem(
                    id: 9,
                    enabled: true,
                    targets: ["app"],
                    title: nil,
                    label: "Zahrani",
                    name: nil,
                    names: nil,
                    urlPattern: "https://cdn.example.com/zahrani/%03d.mp3",
                    url: nil,
                    path: "zahrani",
                    db: "zahrani",
                    hasGaplessAlternative: false,
                    databaseZipUrl: nil,
                    category: nil,
                    sortOrder: 0
                )
            ]
        )
        let data = try JSONEncoder().encode(
            DynamicReciterCatalog.CachedSnapshot(
                lastFetchedAtEpochSeconds: Date().timeIntervalSince1970,
                manifest: manifest
            )
        )
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        try data.write(to: tempDir.appendingPathComponent("dynamic_qaris_catalog_v1.json"))

        let reciters = [
            makeBaseReciter(id: 0, path: "minshawi", db: "minshawi"),
            makeBaseReciter(id: 5, path: "maher", db: "maher"),
            makeBaseReciter(id: 9, path: "zahrani", db: "zahrani"),
        ]
        let retriever = ReciterDataRetriever(bundle: SystemBundleFake(), catalog: catalog)

        XCTAssertEqual(retriever.resolveSelectedReciter(in: reciters, savedId: 41)?.id, 9)
        XCTAssertEqual(retriever.resolveSelectedReciter(in: reciters, savedId: 999)?.id, 9)
        XCTAssertEqual(retriever.resolveSelectedReciter(in: reciters, savedId: 5)?.id, 5)
    }

    // MARK: Private

    private var tempDir: URL!
    private var session: NetworkSessionFake!
    private let baseURL = URL(validURL: "http://example.com")

    private func makeBaseReciter(id: Int, path: String, db: String) -> Reciter {
        Reciter(
            id: id,
            nameKey: "qari_\(path)",
            directory: path,
            audioURL: URL(validURL: "https://download.quranicaudio.com/quran/\(path)"),
            audioType: .gapless(databaseName: db),
            hasGaplessAlternative: false,
            category: .arabic
        )
    }
}
