//
//  VQContainer.swift
//  VideoQuran
//
//  Singleton dependencies, mirroring Example/QuranEngineApp's Container.
//

import Analytics
import AppDependencies
import AudioUpdater
import AuthenticationClient
import BatchDownloader
import CoreDataModel
import CoreDataPersistence
import Foundation
import LastPagePersistence
import NotePersistence
import PageBookmarkPersistence
import QuranKit
import ReadingService
import Utilities
import VLogging

final class VQContainer: AppDependencies {
    static let shared = VQContainer()

    private init() {}

    static let quran = Quran.hafsMadani1405

    let analytics: AnalyticsLibrary = VQLoggingAnalytics()
    let remoteResources: ReadingRemoteResources? = nil
    let authenticationClient: (any AuthenticationClient)? = nil

    private(set) lazy var readingResources = ReadingResourcesService(downloader: downloadManager, remoteResources: remoteResources)
    private(set) lazy var lastPagePersistence: LastPagePersistence = CoreDataLastPagePersistence(stack: coreDataStack)
    private(set) lazy var pageBookmarkPersistence: PageBookmarkPersistence = CoreDataPageBookmarkPersistence(stack: coreDataStack)
    private(set) lazy var notePersistence: NotePersistence = CoreDataNotePersistence(stack: coreDataStack)

    private(set) lazy var downloadManager: DownloadManager = {
        let configuration = URLSessionConfiguration.background(withIdentifier: "com.quran.video.downloads")
        configuration.timeoutIntervalForRequest = 60 * 5
        return DownloadManager(
            maxSimultaneousDownloads: 100,
            configuration: configuration,
            downloadsURL: VQConstants.databasesURL.appendingPathComponent("downloads.db", isDirectory: false)
        )
    }()

    var databasesURL: URL { VQConstants.databasesURL }
    var databasesDirectory: URL { VQConstants.databasesURL }
    // Word-by-word data is a Phase 2 feature; nothing in Phase 1 opens this file.
    var wordsDatabase: URL { FileManager.documentsURL.appendingPathComponent("words.db") }
    var appHost: URL { VQConstants.appHost }
    /// Shared with Kannada Quran: invalidates outdated timing databases and audio files.
    private(set) lazy var audioUpdater = AudioUpdater(baseURL: VQConstants.appHost)
    var filesAppHost: URL { VQConstants.appHost }
    var logsDirectory: URL { FileManager.documentsURL.appendingPathComponent("logs") }
    var supportsCloudKit: Bool { false }

    private lazy var coreDataStack: CoreDataStack = CoreDataStack(name: "Quran", modelUrl: CoreDataModelResources.quranModel) {
        [CoreDataLastPageUniquifier(), CoreDataPageBookmarkUniquifier(), CoreDataNoteUniquifier()]
    }
}

enum VQConstants {
    static let appHost = URL(validURL: "https://quran-files.hisnulmuslimdua.com/")
    static let apiBase = URL(validURL: "https://quran-files.hisnulmuslimdua.com/data/api/")
    static let databasesURL = FileManager.documentsURL.appendingPathComponent("databases", isDirectory: true)
    static let myVideosURL = FileManager.documentsURL.appendingPathComponent("MyVideos", isDirectory: true)
}

/// Logs analytics events locally. Firebase arrives in Phase 4 with a com.quran.video config.
struct VQLoggingAnalytics: AnalyticsLibrary {
    func logEvent(_ name: String, value: String) {
        logger.info("[Analytics] \(name)=\(value)")
    }
}
