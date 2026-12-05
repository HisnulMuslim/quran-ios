//
//  LaunchStartup.swift
//  Quran
//
//  Created by Afifi, Mohamed on 8/8/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import AppDependencies
import AppMigrationFeature
import AppMigrator
import AudioDownloadsFeature
import AudioUpdater
import Localization
import NetworkSupport
import QuranContentFeature
import QuranKit
import QuranViewFeature
import ReadingService
import ReciterService
import SettingsService
import TranslationService
import TranslationsFeature
import UIKit
import VLogging

@MainActor
public final class LaunchStartup {
    // MARK: Lifecycle

    init(
        container: AppDependencies,
        appBuilder: AppBuilder,
        baseURL: URL,
        audioUpdater: AudioUpdater,
        translationsUpdater: TranslationsUpdater,
        fileSystemMigrator: FileSystemMigrator,
        recitersPathMigrator: RecitersPathMigrator,
        reviewService: ReviewService
    ) {
        self.container = container
        self.appBuilder = appBuilder
        self.baseURL = baseURL
        self.audioUpdater = audioUpdater
        self.translationsUpdater = translationsUpdater
        self.fileSystemMigrator = fileSystemMigrator
        self.recitersPathMigrator = recitersPathMigrator
        self.reviewService = reviewService
    }

    // MARK: Public

    public func launch(from window: UIWindow) {
        // Share Studio attribution tiers unlock with reading/listening time (shared with Video Quran).
        RecitationMilestoneTracker.shared.start()
        upgradeIfNeeded(window: window)
    }

    public func handle(route: AppDeepLinkRoute) {
        guard let tabBarController = appViewController as? UITabBarController else {
            pendingRoute = route
            return
        }

        if let presented = tabBarController.presentedViewController {
            presented.dismiss(animated: false)
        }

        switch route {
        case .translations:
            let viewControllers = tabBarController.viewControllers ?? []
            let settingsIndex = viewControllers.count > 4 ? 4 : max(0, viewControllers.count - 1)
            tabBarController.selectedIndex = settingsIndex
            guard let navController = tabBarController.selectedViewController as? UINavigationController else {
                return
            }
            navController.popToRootViewController(animated: false)
            let translationsVC = TranslationsListBuilder(container: container).build()
            navController.pushViewController(translationsVC, animated: true)
            let repository = TranslationsRepository(databasesURL: container.databasesURL, baseURL: container.appHost)
            Task {
                try? await repository.downloadAndSyncTranslations()
            }
        case let .surah(suraNumber, ayahNumber):
            tabBarController.selectedIndex = 0
            guard let navController = tabBarController.selectedViewController as? UINavigationController else {
                return
            }
            navController.popToRootViewController(animated: false)
            let quran = ReadingPreferences.shared.reading.quran
            guard let sura = Sura(quran: quran, suraNumber: suraNumber) else {
                return
            }
            let clampedAyah = min(max(ayahNumber, 1), sura.lastVerse.ayah)
            let ayah = AyahNumber(sura: sura, ayah: clampedAyah) ?? sura.firstVerse
            let input = QuranInput(initialPage: ayah.page, lastPage: nil, highlightingSearchAyah: ayah)
            let quranVC = QuranBuilder(container: container).build(input: input)
            navController.pushViewController(quranVC, animated: true)
        case let .juz(juzNumber):
            tabBarController.selectedIndex = 0
            guard let navController = tabBarController.selectedViewController as? UINavigationController else {
                return
            }
            navController.popToRootViewController(animated: false)
            let quran = ReadingPreferences.shared.reading.quran
            guard let juz = quran.juzs.first(where: { $0.juzNumber == juzNumber }) else {
                return
            }
            let input = QuranInput(initialPage: juz.page, lastPage: nil, highlightingSearchAyah: juz.firstVerse)
            let quranVC = QuranBuilder(container: container).build(input: input)
            navController.pushViewController(quranVC, animated: true)
        case let .page(pageNumber):
            tabBarController.selectedIndex = 0
            guard let navController = tabBarController.selectedViewController as? UINavigationController else {
                return
            }
            navController.popToRootViewController(animated: false)
            let quran = ReadingPreferences.shared.reading.quran
            let clampedPage = min(max(pageNumber, 1), quran.pages.count)
            guard let page = Page(quran: quran, pageNumber: clampedPage) else {
                return
            }
            let input = QuranInput(initialPage: page, lastPage: nil, highlightingSearchAyah: nil)
            let quranVC = QuranBuilder(container: container).build(input: input)
            navController.pushViewController(quranVC, animated: true)
        case .audio:
            let viewControllers = tabBarController.viewControllers ?? []
            let settingsIndex = viewControllers.count > 4 ? 4 : max(0, viewControllers.count - 1)
            tabBarController.selectedIndex = settingsIndex
            guard let navController = tabBarController.selectedViewController as? UINavigationController else {
                return
            }
            navController.popToRootViewController(animated: false)
            let audioVC = AudioDownloadsBuilder(container: container).build()
            navController.pushViewController(audioVC, animated: true)
        case .bookmarks:
            let viewControllers = tabBarController.viewControllers ?? []
            if viewControllers.count > 2 {
                tabBarController.selectedIndex = 2
                (tabBarController.selectedViewController as? UINavigationController)?
                    .popToRootViewController(animated: false)
            }
        case .search:
            let viewControllers = tabBarController.viewControllers ?? []
            if viewControllers.count > 3 {
                tabBarController.selectedIndex = 3
                (tabBarController.selectedViewController as? UINavigationController)?
                    .popToRootViewController(animated: false)
            }
        case .settings:
            let viewControllers = tabBarController.viewControllers ?? []
            let settingsIndex = viewControllers.count > 4 ? 4 : max(0, viewControllers.count - 1)
            tabBarController.selectedIndex = settingsIndex
            (tabBarController.selectedViewController as? UINavigationController)?
                .popToRootViewController(animated: false)
        case let .shareImage(suraNumber, startAyah, endAyah, backgroundId):
            openShareEditor(
                in: tabBarController,
                suraNumber: suraNumber,
                startAyah: startAyah,
                endAyah: endAyah,
                isVideoMode: false,
                qariId: nil,
                backgroundId: backgroundId
            )
        case let .shareVideo(suraNumber, startAyah, endAyah, qariId, backgroundId):
            openShareEditor(
                in: tabBarController,
                suraNumber: suraNumber,
                startAyah: startAyah,
                endAyah: endAyah,
                isVideoMode: true,
                qariId: qariId,
                backgroundId: backgroundId
            )
        case let .message(title, body):
            let alertTitle = title ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            let alert = UIAlertController(title: alertTitle, message: body, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: l("ayah.menu.share"), style: .default) { _ in
                let shareText = [alertTitle, body].compactMap { $0 }.joined(separator: "\n\n")
                let activityVC = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)
                if let popover = activityVC.popoverPresentationController {
                    popover.sourceView = tabBarController.view
                    popover.sourceRect = CGRect(
                        x: tabBarController.view.bounds.midX,
                        y: tabBarController.view.bounds.midY,
                        width: 0,
                        height: 0
                    )
                    popover.permittedArrowDirections = []
                }
                tabBarController.present(activityVC, animated: true)
            })
            alert.addAction(UIAlertAction(title: lAndroid("dialog_ok"), style: .cancel))
            tabBarController.present(alert, animated: true)
        case let .url(url):
            UIApplication.shared.open(url)
        case .home:
            tabBarController.selectedIndex = 0
            (tabBarController.selectedViewController as? UINavigationController)?
                .popToRootViewController(animated: false)
        }
    }

    private func openShareEditor(
        in tabBarController: UITabBarController,
        suraNumber: Int,
        startAyah: Int,
        endAyah: Int,
        isVideoMode: Bool,
        qariId: Int?,
        backgroundId: String?
    ) {
        tabBarController.selectedIndex = 0
        guard let navController = tabBarController.selectedViewController as? UINavigationController else {
            return
        }
        navController.popToRootViewController(animated: false)
        let quran = ReadingPreferences.shared.reading.quran
        guard let sura = Sura(quran: quran, suraNumber: suraNumber) else {
            return
        }
        let maxAyah = max(1, sura.lastVerse.ayah)
        let clampedStart = min(max(startAyah, 1), maxAyah)
        let clampedEnd = min(max(endAyah, clampedStart), maxAyah)
        let verses = (clampedStart ... clampedEnd).compactMap { AyahNumber(sura: sura, ayah: $0) }
        guard let firstVerse = verses.first else {
            return
        }
        let quranBuilder = QuranBuilder(container: container)
        let input = QuranInput(initialPage: firstVerse.page, lastPage: nil, highlightingSearchAyah: firstVerse)
        let quranVC = quranBuilder.build(input: input)
        navController.pushViewController(quranVC, animated: false)
        DispatchQueue.main.async {
            let shareVC = quranBuilder.buildShareEditor(
                verses: verses,
                isVideoMode: isVideoMode,
                initialReciterId: qariId,
                initialBackgroundId: backgroundId
            )
            tabBarController.present(shareVC, animated: true)
        }
    }

    // MARK: Private

    private let container: AppDependencies
    private let fileSystemMigrator: FileSystemMigrator
    private let recitersPathMigrator: RecitersPathMigrator
    private let appBuilder: AppBuilder
    private let baseURL: URL
    private let audioUpdater: AudioUpdater
    private let translationsUpdater: TranslationsUpdater
    private let reviewService: ReviewService

    private let appMigrator = AppMigrator()
    private var appViewController: UIViewController?
    private var pendingRoute: AppDeepLinkRoute?

    private func upgradeIfNeeded(window: UIWindow) {
        registerMigrators()

        // Show the SplashViewController for the branding delay
        let splashVC = SplashViewController()
        window.rootViewController = splashVC
        window.makeKeyAndVisible()

        Task {
            let delayTask = Task {
                try? await Task.sleep(nanoseconds: 2_000_000_000) // 2.0 seconds branding delay (matching Android)
            }

            switch appMigrator.migrationStatus() {
            case .noMigration:
                _ = await delayTask.result
                checkAppUpdate(window: window) {
                    self.showApp(window: window)
                }
            case let .migrate(blocksUI, titles):
                if blocksUI {
                    _ = await delayTask.result
                    logger.notice("Performing long upgrade task: \(titles)")
                    let migrationVC = MigrationViewController()
                    migrationVC.setTitles(titles)
                    window.rootViewController = migrationVC

                    await appMigrator.migrate()
                    checkAppUpdate(window: window) {
                        self.showApp(window: window)
                    }
                } else {
                    await appMigrator.migrate()
                    _ = await delayTask.result
                    checkAppUpdate(window: window) {
                        self.showApp(window: window)
                    }
                }
            }
        }
    }

    private func checkAppUpdate(window: UIWindow, completion: @escaping () -> Void) {
        let networkManager = NetworkManager(baseURL: baseURL)
        let checker = AppUpdateChecker(networkManager: networkManager, baseURL: baseURL)
        Task {
            let status = await withTaskGroup(of: AppUpdateStatus.self) { group in
                group.addTask {
                    await checker.checkUpdate()
                }
                group.addTask {
                    try? await Task.sleep(nanoseconds: 1_500_000_000) // 1.5 seconds timeout
                    return .noUpdate
                }
                if let first = await group.next() {
                    group.cancelAll()
                    return first
                }
                return .noUpdate
            }

            switch status {
            case .mandatory(let minVersion):
                showMandatoryUpdateAlert(window: window, minVersion: minVersion)
            case .optional(let latestVersion, let postponeDays):
                showOptionalUpdateAlert(window: window, latestVersion: latestVersion, postponeDays: postponeDays, checker: checker, completion: completion)
            case .noUpdate:
                completion()
            }
        }
    }

    private func showMandatoryUpdateAlert(window: UIWindow, minVersion: String) {
        let alert = UIAlertController(
            title: l("update.mandatory.title"),
            message: l("update.mandatory.message"),
            preferredStyle: .alert
        )
        let updateAction = UIAlertAction(title: l("update.action.update"), style: .default) { _ in
            if let url = URL(string: "https://apps.apple.com/app/id6780201059") {
                UIApplication.shared.open(url, options: [:]) { _ in
                    self.showMandatoryUpdateAlert(window: window, minVersion: minVersion)
                }
            }
        }
        alert.addAction(updateAction)
        window.rootViewController?.present(alert, animated: true, completion: nil)
    }

    private func showOptionalUpdateAlert(window: UIWindow, latestVersion: String, postponeDays: Int, checker: AppUpdateChecker, completion: @escaping () -> Void) {
        let alert = UIAlertController(
            title: l("update.optional.title"),
            message: l("update.optional.message"),
            preferredStyle: .alert
        )
        let updateAction = UIAlertAction(title: l("update.action.update"), style: .default) { _ in
            if let url = URL(string: "https://apps.apple.com/app/id6780201059") {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
            completion()
        }
        let skipAction = UIAlertAction(title: l("update.action.skip"), style: .cancel) { _ in
            checker.postponeUpdate(days: postponeDays)
            completion()
        }
        alert.addAction(updateAction)
        alert.addAction(skipAction)
        window.rootViewController?.present(alert, animated: true, completion: nil)
    }

    private func showApp(window: UIWindow) {
        if self.appViewController != nil {
            return
        }

        updateAudioIfNeeded()
        updateTranslationsIfNeeded()
        updateRecitersIfNeeded()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )

        let wasUpdated = window.rootViewController != nil

        let appViewController = appBuilder.build()
        self.appViewController = appViewController

        if wasUpdated {
            appViewController.transition(to: window, duration: 0.3, options: .transitionCrossDissolve)
        } else {
            appViewController.launch(from: window)
        }
        reviewService.checkForReview(in: window)

        if let route = pendingRoute {
            pendingRoute = nil
            handle(route: route)
        }
    }

    @objc
    private func applicationWillEnterForeground() {
        updateAudioIfNeeded()
        updateTranslationsIfNeeded()
        updateRecitersIfNeeded()
    }

    private func registerMigrators() {
        appMigrator.register(migrator: fileSystemMigrator, for: "0.16.0")
        appMigrator.register(migrator: recitersPathMigrator, for: "0.19.1")
    }

    private func updateAudioIfNeeded() {
        // don't run audio updater after upgrading the app
        if case .sameVersion = appMigrator.launchVersion {
            Task {
                await audioUpdater.updateAudioIfNeeded()
            }
        }
    }

    private func updateTranslationsIfNeeded() {
        // don't run translations updater after upgrading the app
        if case .sameVersion = appMigrator.launchVersion {
            Task {
                await translationsUpdater.updateTranslationsIfNeeded()
            }
        }
    }

    private func updateRecitersIfNeeded() {
        let baseURL = self.baseURL
        Task {
            await DynamicReciterCatalog.shared.fetchAndCacheIfNeeded(baseURL: baseURL)
        }
    }
}

private extension UIViewController {
    func launch(from window: UIWindow) {
        window.rootViewController = self
        window.makeKeyAndVisible()
    }

    func transition(to window: UIWindow, duration: TimeInterval, options: UIView.AnimationOptions) {
        window.switchRootViewController(to: self, duration: duration, options: options)
    }
}
