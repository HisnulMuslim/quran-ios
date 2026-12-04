//
//  AppUpdateCheckerTests.swift
//
//
//  Created by Antigravity on 2026-07-01.
//

import NetworkSupport
import NetworkSupportFake
import XCTest
@testable import AudioUpdater
@testable import NetworkSupport

class AppUpdateCheckerTests: XCTestCase {
    var session: NetworkSessionFake!
    var checker: AppUpdateChecker!
    var preferences: AppUpdatePreferences!
    let baseURL = URL(string: "https://example.com")!

    override func setUp() async throws {
        session = NetworkSessionFake(queue: .main, delegate: nil)
        preferences = AppUpdatePreferences.shared
        preferences.reset()
    }

    func test_checkUpdate_noUpdate() async throws {
        let config = AppVersionConfig(iosMinVersion: "1.0.0", iosLatestVersion: "1.0.0", iosUpdatePostponeDays: 7)
        let data = try JSONEncoder().encode(config)

        let url = baseURL.appendingPathComponent(AppUpdateNetworkManager.path)
        session.dataResults[url] = .success(data)

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        checker = AppUpdateChecker(networkManager: networkManager, baseURL: baseURL, preferences: preferences, currentVersion: "1.0.0")

        let status = await checker.checkUpdate()
        XCTAssertEqual(status, .noUpdate)
    }

    func test_checkUpdate_mandatoryUpdate() async throws {
        let config = AppVersionConfig(iosMinVersion: "1.2.0", iosLatestVersion: "1.3.0", iosUpdatePostponeDays: 7)
        let data = try JSONEncoder().encode(config)

        let url = baseURL.appendingPathComponent(AppUpdateNetworkManager.path)
        session.dataResults[url] = .success(data)

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        checker = AppUpdateChecker(networkManager: networkManager, baseURL: baseURL, preferences: preferences, currentVersion: "1.1.0")

        let status = await checker.checkUpdate()
        XCTAssertEqual(status, .mandatory(minVersion: "1.2.0"))
    }

    func test_checkUpdate_optionalUpdate() async throws {
        let config = AppVersionConfig(iosMinVersion: "1.0.0", iosLatestVersion: "1.2.0", iosUpdatePostponeDays: 7)
        let data = try JSONEncoder().encode(config)

        let url = baseURL.appendingPathComponent(AppUpdateNetworkManager.path)
        session.dataResults[url] = .success(data)

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        checker = AppUpdateChecker(networkManager: networkManager, baseURL: baseURL, preferences: preferences, currentVersion: "1.1.0")

        let status = await checker.checkUpdate()
        XCTAssertEqual(status, .optional(latestVersion: "1.2.0", postponeDays: 7))
    }

    func test_checkUpdate_optionalUpdatePostponed() async throws {
        let config = AppVersionConfig(iosMinVersion: "1.0.0", iosLatestVersion: "1.2.0", iosUpdatePostponeDays: 7)
        let data = try JSONEncoder().encode(config)

        let url = baseURL.appendingPathComponent(AppUpdateNetworkManager.path)
        session.dataResults[url] = .success(data)

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        checker = AppUpdateChecker(networkManager: networkManager, baseURL: baseURL, preferences: preferences, currentVersion: "1.1.0")

        // Postpone it
        checker.postponeUpdate(days: 7)

        let status = await checker.checkUpdate()
        XCTAssertEqual(status, .noUpdate)
    }

    func test_checkUpdate_optionalUpdatePostponeExpired() async throws {
        let config = AppVersionConfig(iosMinVersion: "1.0.0", iosLatestVersion: "1.2.0", iosUpdatePostponeDays: 7)
        let data = try JSONEncoder().encode(config)

        let url = baseURL.appendingPathComponent(AppUpdateNetworkManager.path)
        session.dataResults[url] = .success(data)

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        checker = AppUpdateChecker(networkManager: networkManager, baseURL: baseURL, preferences: preferences, currentVersion: "1.1.0")

        // Set expired postpone date
        preferences.postponeUntil = Date().addingTimeInterval(-10)

        let status = await checker.checkUpdate()
        XCTAssertEqual(status, .optional(latestVersion: "1.2.0", postponeDays: 7))
    }

    func test_checkUpdate_networkErrorGraceful() async throws {
        let url = baseURL.appendingPathComponent(AppUpdateNetworkManager.path)
        session.dataResults[url] = .failure(URLError(.cannotFindHost))

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        checker = AppUpdateChecker(networkManager: networkManager, baseURL: baseURL, preferences: preferences, currentVersion: "1.1.0")

        let status = await checker.checkUpdate()
        XCTAssertEqual(status, .noUpdate)
    }

    func test_checkUpdate_honorsRemoteCacheTtlHoursAndForceRefresh() async throws {
        let json = """
        {
          "cacheTtlHours": 2,
          "ios_min_version": "1.0.0",
          "ios_latest_version": "1.5.0",
          "ios_update_postpone_days": 7
        }
        """
        let url = baseURL.appendingPathComponent(AppUpdateNetworkManager.path)
        session.dataResults[url] = .success(Data(json.utf8))

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        checker = AppUpdateChecker(networkManager: networkManager, baseURL: baseURL, preferences: preferences, currentVersion: "1.1.0")

        // Initial check saves cacheTtlHours = 2
        let firstStatus = await checker.checkUpdate(respectCooldownInDebug: true)
        XCTAssertEqual(firstStatus, .optional(latestVersion: "1.5.0", postponeDays: 7))
        XCTAssertEqual(preferences.cachedTtlHours, 2)
        XCTAssertEqual(preferences.effectiveCheckInterval, 2 * 60 * 60)

        // Within 2h (checked 1h ago): cooldown skips check -> returns .noUpdate
        preferences.lastChecked = Date().addingTimeInterval(-1 * 60 * 60)
        let skippedStatus = await checker.checkUpdate(respectCooldownInDebug: true)
        XCTAssertEqual(skippedStatus, .noUpdate)

        // forceRefresh bypasses cooldown immediately
        let forcedStatus = await checker.checkUpdate(forceRefresh: true, respectCooldownInDebug: true)
        XCTAssertEqual(forcedStatus, .optional(latestVersion: "1.5.0", postponeDays: 7))

        // After 2h expires: automatically checks again
        preferences.lastChecked = Date().addingTimeInterval(-(2 * 60 * 60 + 10))
        let refreshedStatus = await checker.checkUpdate(respectCooldownInDebug: true)
        XCTAssertEqual(refreshedStatus, .optional(latestVersion: "1.5.0", postponeDays: 7))
    }

    func test_checkUpdate_fallsBackFromTestToProductionPath() async throws {
        let paths = AppUpdateNetworkManager.paths
        guard paths.count > 1 else {
            return
        }

        let testReq = NetworkManager.request(baseURL: baseURL, path: paths[0], parameters: [])
        let prodReq = NetworkManager.request(baseURL: baseURL, path: paths[1], parameters: [])

        let config = AppVersionConfig(iosMinVersion: "1.0.0", iosLatestVersion: "2.0.0", iosUpdatePostponeDays: 5)
        session.dataResults[testReq.url!] = .failure(NetworkError.serverError("HTTP 404"))
        session.dataResults[prodReq.url!] = .success(try JSONEncoder().encode(config))

        let networkManager = NetworkManager(session: session, baseURL: baseURL)
        checker = AppUpdateChecker(networkManager: networkManager, baseURL: baseURL, preferences: preferences, currentVersion: "1.1.0")

        let status = await checker.checkUpdate()
        XCTAssertEqual(status, .optional(latestVersion: "2.0.0", postponeDays: 5))
    }
}
