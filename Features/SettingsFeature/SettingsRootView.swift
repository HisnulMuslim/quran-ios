//
//  SettingsRootView.swift
//
//
//  Created by Mohamed Afifi on 2023-06-25.
//
//

import Localization
import NoorUI
import SwiftUI
import UIx

struct SettingsRootView: View {
    @StateObject var viewModel: SettingsRootViewModel

    var body: some View {
        SettingsRootViewUI(
            appearanceMode: $viewModel.appearanceMode,
            audioEnd: viewModel.audioEnd.name,
            navigateToLanguageSelector: { viewModel.navigateToLanguageSelector() },
            navigateToAudioEndSelector: { viewModel.navigateToAudioEndSelector() },
            navigateToAudioManager: { viewModel.navigateToAudioManager() },
            navigateToTranslationsList: { viewModel.navigateToTranslationsList() },
            navigateToShareSettings: { viewModel.navigateToShareSettings() },
            navigateToMyVideos: viewModel.hasMyVideos ? { viewModel.navigateToMyVideos() } : nil,
            navigateToReadingSelector: { viewModel.navigateToReadingSelectors() },
            navigateToHelp: { viewModel.navigateToHelp() },
            navigateToAboutUs: { viewModel.navigateToAboutUs() },
            openOtherApps: { viewModel.openOtherApps() },
            writeAReview: { viewModel.writeAReview() },
            loginAction: { await viewModel.loginToQuranCom() }
        )
    }
}

private struct SettingsRootViewUI: View {
    @Binding var appearanceMode: AppearanceMode

    let audioEnd: String
    let navigateToLanguageSelector: AsyncAction
    let navigateToAudioEndSelector: AsyncAction
    let navigateToAudioManager: AsyncAction
    let navigateToTranslationsList: AsyncAction
    let navigateToShareSettings: AsyncAction
    var navigateToMyVideos: AsyncAction? = nil
    let navigateToReadingSelector: AsyncAction
    let navigateToHelp: AsyncAction
    let navigateToAboutUs: AsyncAction
    let openOtherApps: AsyncAction
    let writeAReview: AsyncAction
    let loginAction: AsyncAction

    var body: some View {
        NoorList {
            NoorBasicSection {
                VStack {
                    AppearanceModeSelector(appearanceMode: $appearanceMode)
                }
            }

            NoorBasicSection {
                NoorListItem(
                    image: .init(.translation),
                    title: .text(lChoice(kn: "ಆ್ಯಪ್ ಭಾಷೆ", en: "App Language", ar: "لغة التطبيق")),
                    subtitle: .init(text: lChoice(kn: "ಕನ್ನಡ", en: "English", ar: "العربية"), location: .trailing),
                    accessory: .disclosureIndicator,
                    action: navigateToLanguageSelector
                )

                NoorListItem(
                    image: .init(.mushafs),
                    title: .text(l("reading.selector.title")),
                    accessory: .disclosureIndicator,
                    action: navigateToReadingSelector
                )
            }

            NoorBasicSection {
                NoorListItem(
                    image: .init(.audio),
                    title: .text(l("audio.download-play-amount")),
                    subtitle: .init(text: audioEnd, location: .trailing),
                    accessory: .disclosureIndicator,
                    action: navigateToAudioEndSelector
                )

                NoorListItem(
                    image: .init(.downloads),
                    title: .text(lAndroid("audio_manager")),
                    accessory: .disclosureIndicator,
                    action: navigateToAudioManager
                )
            }

            NoorBasicSection {
                NoorListItem(
                    image: .init(.translation),
                    title: .text(lAndroid("prefs_translations")),
                    accessory: .disclosureIndicator,
                    action: navigateToTranslationsList
                )

                NoorListItem(
                    image: .init(.share),
                    title: .text(lAndroid("prefs_category_sharing")),
                    accessory: .disclosureIndicator,
                    action: navigateToShareSettings
                )

                if let navigateToMyVideos {
                    NoorListItem(
                        image: .init(.videos),
                        title: .text(lChoice(kn: "ನನ್ನ ವೀಡಿಯೊಗಳು", en: "My Videos", ar: "فيديوهاتي")),
                        accessory: .disclosureIndicator,
                        action: navigateToMyVideos
                    )
                }
            }

            NoorBasicSection {
                NoorListItem(
                    image: .init(.help), // Need an appropriate icon, like .questionmark or similar, let's use a standard SF Symbol if needed, but since it's NoorListItem, maybe .help or similar exists. Wait, I will use a generic SF Symbol image if needed.
                    title: .text(lChoice(kn: "ಸಹಾಯ", en: "Help", ar: "المساعدة")),
                    accessory: .disclosureIndicator,
                    action: navigateToHelp
                )

                NoorListItem(
                    image: .init(.star),
                    title: .text(lChoice(kn: "ರೇಟ್ ಮಾಡಿ", en: "Rate the App", ar: "تقييم التطبيق")),
                    accessory: .disclosureIndicator,
                    action: writeAReview
                )

                NoorListItem(
                    image: .init(.otherApps),
                    title: .text(lAndroid("menu_other_apps")),
                    accessory: .disclosureIndicator,
                    action: openOtherApps
                )

                NoorListItem(
                    image: .init(.info),
                    title: .text(lChoice(kn: "ನಮ್ಮ ಬಗ್ಗೆ", en: "About Us", ar: "من نحن")),
                    accessory: .disclosureIndicator,
                    action: navigateToAboutUs
                )
            }

            #if QURAN_SYNC
                // TODO: Pending translations, and hiding if OAuth is not configured.
                NoorBasicSection {
                    NoorListItem(
                        title: .text(l("Login with Quran.com")),
                        action: loginAction
                    )
                }
            #endif
        }
    }
}

struct SettingsRootView_Previews: PreviewProvider {
    struct Container: View {
        @State var appearanceMode: AppearanceMode

        var body: some View {
            SettingsRootViewUI(
                appearanceMode: $appearanceMode,
                audioEnd: "Surah",
                navigateToLanguageSelector: {},
                navigateToAudioEndSelector: {},
                navigateToAudioManager: {},
                navigateToTranslationsList: {},
                navigateToShareSettings: {},
                navigateToReadingSelector: {},
                navigateToHelp: {},
                navigateToAboutUs: {},
                openOtherApps: {},
                writeAReview: {},
                loginAction: {}
            )
        }
    }

    // MARK: Internal

    static var previews: some View {
        VStack {
            Container(appearanceMode: .auto)
        }
    }
}
