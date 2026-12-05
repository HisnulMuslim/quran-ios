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
        VQDailyReminder.registerCategories()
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
}
