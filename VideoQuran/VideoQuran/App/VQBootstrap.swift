//
//  VQBootstrap.swift
//  VideoQuran
//

import Foundation
import QuranViewFeature
import ReciterService
import VLogging

/// One-time launch work: start the download manager, register the bundled English
/// translation, and refresh remote catalogs.
@MainActor
final class VQBootstrap {
    static let shared = VQBootstrap()

    private var started = false

    func start() async {
        guard !started else { return }
        started = true
        RecitationMilestoneTracker.shared.start()
        VQJournal.importLegacyFileIfNeeded()
        VQKhatmahStore.shared.scheduleReminders()
        VQNightRecitation.shared.scheduleReminders() // Isha moves daily: keep a week of nights queued
        VQProtection.shared.scheduleReminders() // Fajr and Asr move daily too
        VQWidgetBridge.shared.start()
        VQHasanat.shared.load()
        VQFriday.shared.scheduleReminders()
        #if DEBUG
        // `-vqOpenSheet journal` (launch argument) opens My Qur'an Journey, for screenshots.
        if UserDefaults.standard.string(forKey: "vqOpenSheet") == "journal" {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                VQRouter.shared.openJournal()
            }
        }
        #endif

        try? FileManager.default.createDirectory(at: VQConstants.databasesURL, withIntermediateDirectories: true)
        await VQContainer.shared.downloadManager.start()

        do {
            try await VQTranslationCatalog.shared.installBundledEnglishIfNeeded()
        } catch {
            logger.error("VideoQuran: failed to install bundled English translation: \(error)")
        }

        Task { await VQTranslationCatalog.shared.refreshRemoteCatalog() }
        Task {
            await VQDailyVerseFeed.shared.refreshIfNeeded()
            await VQDailyReminder.shared.reschedule() // keep a week of verse reminders queued
        }
        Task {
            await DynamicReciterCatalog.shared.fetchAndCacheIfNeeded(baseURL: VQConstants.appHost)
            // Android launch: ReelsAudioUpdater.checkAndApplyUpdates(forceCheck = false).
            await VQContainer.shared.audioUpdater.updateAudioIfNeeded()
        }
        Task { await VQAudioPlayer.shared.loadReciters() }
        Task { await VQAppUpdate.shared.check() }
    }
}
