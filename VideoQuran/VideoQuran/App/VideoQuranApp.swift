//
//  VideoQuranApp.swift
//  VideoQuran
//
//  iOS port of quran-android/videoquran (com.quran.video).
//

import AVFoundation
import Localization
import NoorFont
import QuranViewFeature
import SwiftUI
import UIKit
import UserNotifications
import VLogging

@main
struct VideoQuranApp: App {
    @UIApplicationDelegateAdaptor(VQAppDelegate.self) private var appDelegate
    @StateObject private var settings = VQSettings.shared
    @StateObject private var player = VQAudioPlayer.shared

    var body: some Scene {
        WindowGroup {
            VQRootView()
                .vqThemed()
                .environmentObject(settings)
                .environmentObject(player)
                .preferredColorScheme(settings.appearance.colorScheme)
                .onOpenURL { VQWidgetBridge.shared.open($0) }
        }
    }
}

final class VQAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // QuranEngine's shared localization defaults to Kannada (the sibling app); Video Quran
        // ships in English until in-app language switching lands (Phase 4).
        if UserDefaults.standard.string(forKey: "AppLanguage") == nil {
            AppLanguage = .english
        }
        FontName.registerFonts()
        UNUserNotificationCenter.current().delegate = VQNotificationHandler.shared
        VQFirebase.shared.configure(application)
        #if DEBUG
        // Simulator hook: VQ_PUSH_TARGET=message VQ_PUSH_TITLE=… VQ_PUSH_MESSAGE=… acts like a push tap.
        let env = ProcessInfo.processInfo.environment
        if let target = env["VQ_PUSH_TARGET"] {
            var info: [AnyHashable: Any] = ["target": target]
            for (key, name) in [("title", "VQ_PUSH_TITLE"), ("message", "VQ_PUSH_MESSAGE"), ("surah", "VQ_PUSH_SURAH"), ("ayah", "VQ_PUSH_AYAH"), ("end_ayah", "VQ_PUSH_END_AYAH"), ("qari_id", "VQ_PUSH_QARI_ID"), ("background_id", "VQ_PUSH_BACKGROUND_ID"), ("url", "VQ_PUSH_URL")] {
                if let value = env[name] { info[key] = value }
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(2))
                VQPush.route(info, fallbackTitle: "", fallbackBody: "")
            }
        }
        #endif
        VQDailyReminder.registerCategories()
        Task { await VQNotificationAsk.shared.requestQuietIfNeeded() }
        AyahVideoExportCoordinator.shared.onOpenFinishedVideo = { _ in
            VQRouter.shared.sheet = nil
            VQRouter.shared.tab = .myVideos
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        Task {
            await VQBootstrap.shared.start()
        }
        return true
    }

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        VQContainer.shared.downloadManager.setBackgroundSessionCompletion(completionHandler)
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        VQFirebase.shared.didRegisterForRemoteNotifications(deviceToken: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        logger.warning("Remote notifications unavailable: \(error)")
    }
}
