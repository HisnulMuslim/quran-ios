//
//  SettingsRootViewModel.swift
//
//
//  Created by Mohamed Afifi on 2023-06-26.
//

import Analytics
import AudioDownloadsFeature
import Combine
import Localization
import NoorUI
import QuranAudio
import QuranAudioKit
import QuranProfileService
import ReadingSelectorFeature
import SafariServices
import SettingsService
import SwiftUI
import TranslationsFeature
import UIKit
import UIx
import VLogging

@MainActor
final class SettingsRootViewModel: ObservableObject {
    // MARK: Lifecycle

    init(
        analytics: AnalyticsLibrary,
        reviewService: ReviewService,
        quranProfileService: QuranProfileService,
        audioDownloadsBuilder: AudioDownloadsBuilder,
        translationsListBuilder: TranslationsListBuilder,
        readingSelectorBuilder: ReadingSelectorBuilder,
        diagnosticsBuilder: DiagnosticsBuilder,
        myVideosBuilder: (() -> UIViewController)? = nil,
        navigationController: UINavigationController
    ) {
        self.myVideosBuilder = myVideosBuilder
        appearanceMode = themeService.appearanceMode
        audioEnd = audioPreferences.audioEnd
        self.analytics = analytics
        self.reviewService = reviewService
        self.quranProfileService = quranProfileService
        self.audioDownloadsBuilder = audioDownloadsBuilder
        self.translationsListBuilder = translationsListBuilder
        self.readingSelectorBuilder = readingSelectorBuilder
        self.diagnosticsBuilder = diagnosticsBuilder
        self.navigationController = navigationController

        themeService.appearanceModePublisher.assign(to: &$appearanceMode)
        audioPreferences.$audioEnd.assign(to: &$audioEnd)
    }

    // MARK: Internal

    let analytics: AnalyticsLibrary
    let reviewService: ReviewService
    let quranProfileService: QuranProfileService
    let audioDownloadsBuilder: AudioDownloadsBuilder
    let translationsListBuilder: TranslationsListBuilder
    let readingSelectorBuilder: ReadingSelectorBuilder
    let diagnosticsBuilder: DiagnosticsBuilder

    let contactUsService = ContactUsService()
    let themeService = ThemeService.shared
    let audioPreferences = AudioPreferences.shared

    weak var navigationController: UINavigationController?

    @Published var audioEnd: AudioEnd

    @Published var appearanceMode: AppearanceMode {
        didSet {
            themeService.appearanceMode = appearanceMode
        }
    }

    func navigateToAudioEndSelector() {
        logger.info("Settings: presentAudioEndSelector")
        showSingleChoiceSelector(
            title: l("audio.download-play-amount"),
            sections: [SingleChoiceSection(
                header: l("audio.download-play-amount.description"),
                items: [AudioEnd.juz, .sura, .page, .quran]
            )],
            selected: audioPreferences.audioEnd,
            itemText: { $0.name },
            onSelection: { [weak self] item in
                self?.audioPreferences.audioEnd = item
            }
        )
    }

    func navigateToAudioManager() {
        logger.info("Settings: presentAudioDownloads")
        let viewController = audioDownloadsBuilder.build()
        navigationController?.pushViewController(viewController, animated: true)
    }

    func navigateToTranslationsList() {
        logger.info("Settings: presentTranslationsList")
        let viewController = translationsListBuilder.build()
        navigationController?.pushViewController(viewController, animated: true)
    }

    let myVideosBuilder: (() -> UIViewController)?

    var hasMyVideos: Bool { myVideosBuilder != nil }

    func navigateToMyVideos() {
        logger.info("Settings: navigateToMyVideos")
        guard let viewController = myVideosBuilder?() else { return }
        navigationController?.pushViewController(viewController, animated: true)
    }

    func navigateToShareSettings() {
        logger.info("Settings: navigateToShareSettings")
        let viewController = UIHostingController(rootView: ShareSettingsView())
        viewController.title = lAndroid("prefs_category_sharing")
        navigationController?.pushViewController(viewController, animated: true)
    }

    func navigateToReadingSelectors() {
        logger.info("Settings: navigateToReadingSelectors")
        let viewController = readingSelectorBuilder.build()
        navigationController?.pushViewController(viewController, animated: true)
    }

    func navigateToLanguageSelector() {
        logger.info("Settings: presentLanguageSelector")
        showSingleChoiceSelector(
            title: lChoice(kn: "ಆ್ಯಪ್ ಭಾಷೆ", en: "App Language", ar: "لغة التطبيق"),
            sections: [SingleChoiceSection(
                header: nil,
                items: [Language.kannada, Language.english, Language.arabic]
            )],
            selected: AppLanguage,
            itemText: {
                switch $0 {
                case .kannada: return "ಕನ್ನಡ (Kannada)"
                case .english: return "English"
                case .arabic: return "العربية (Arabic)"
                }
            },
            onSelection: { item in
                AppLanguage = item
            }
        )
    }

    func navigateToHelp() {
        logger.info("Settings: navigateToHelp")
        let viewController = UIHostingController(rootView: HelpView())
        viewController.title = lChoice(kn: "ಸಹಾಯ", en: "Help", ar: "المساعدة")
        navigationController?.pushViewController(viewController, animated: true)
    }

    func navigateToAboutUs() {
        logger.info("Settings: navigateToAboutUs")
        let viewController = UIHostingController(rootView: AboutUsView())
        viewController.title = lChoice(kn: "ನಮ್ಮ ಬಗ್ಗೆ", en: "About Us", ar: "من نحن")
        navigationController?.pushViewController(viewController, animated: true)
    }

    func writeAReview() {
        logger.info("Settings: writeAReview")
        reviewService.openAppReview()
    }

    func openOtherApps() {
        logger.info("Settings: openOtherApps")
        reviewService.openOtherApps()
    }

    func loginToQuranCom() async {
        logger.info("Settings: Login to Quran.com")
        guard let viewController = navigationController else {
            return
        }
        do {
            try await quranProfileService.login(on: viewController)
            // TODO: Replace with the needed UI changes.
            print("Login seems successful")
        } catch {
            logger.error("Failed to login to Quran.com: \(error)")
        }
    }

    // MARK: Private

    private func showSingleChoiceSelector<T: Hashable>(
        title: String,
        sections: [SingleChoiceSection<T>],
        selected: T?,
        itemText: @escaping (T) -> String,
        onSelection: @escaping (T) -> Void
    ) {
        let viewController = singleChoiceSelector(
            sections: sections,
            selected: selected,
            itemText: itemText,
            onSelection: { [weak self] item in
                onSelection(item)
                self?.navigationController?.popViewController(animated: true)
            }
        )
        viewController.title = title
        navigationController?.pushViewController(viewController, animated: true)
    }
}
