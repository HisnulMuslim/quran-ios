//
//  VQRootView.swift
//  VideoQuran
//
//  Port of ReelsAppRoot: Today · Quran · For You · My Videos, onboarding, app-level sheets and Video Mode.
//

import QuranKit
import SwiftUI

struct VQRootView: View {
    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @StateObject private var router = VQRouter.shared
    @StateObject private var saved = VQSavedStore.shared
    @Environment(\.vq) private var vq
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $router.tab) {
            VQQuranHomeView(mode: .home)
                .tabItem { Label("Today", systemImage: "house") }
                .tag(VQTab.home)
            VQQuranHomeView(mode: .quran)
                .tabItem { Label("Quran", systemImage: "book.pages") }
                .tag(VQTab.quran)
            VQForYouView()
                .toolbarBackground(.black, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .toolbarColorScheme(.dark, for: .tabBar)
                .tabItem { Label("For You", systemImage: "play.rectangle.on.rectangle") }
                .tag(VQTab.forYou)
            VQMyVideosView()
                .tabItem { Label("My Videos", systemImage: "film.stack") }
                .tag(VQTab.myVideos)
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .environmentObject(router)
        .environmentObject(saved)
        .sheet(item: $router.sheet) { sheet in
            VQSheetContent(sheet: sheet)
                .environmentObject(router)
                .environmentObject(saved)
        }
        .fullScreenCover(item: $router.videoMode) { request in
            VQVideoModeView(request: request)
                .vqThemed()
                .environmentObject(router)
                .environmentObject(saved)
        }
        .fullScreenCover(isPresented: Binding(get: { !settings.hasOnboarded }, set: { _ in })) {
            VQOnboardingView().vqThemed()
        }
        .overlay(alignment: .bottom) { VQToast().environmentObject(router) }
        .overlay { VQAppUpdateOverlay() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await VQAppUpdate.shared.check() }
            }
        }
        .alert(
            "Could not play audio. Check internet connection.",
            isPresented: Binding(get: { player.errorMessage != nil }, set: { if !$0 { player.errorMessage = nil } }),
            actions: { Button("OK", role: .cancel) {} },
            message: { Text(player.errorMessage ?? "") }
        )
        #if DEBUG
        .onAppear(perform: applyDebugLaunchRoute)
        #endif
    }

    #if DEBUG
    /// Simulator hook: `VQ_OPEN_SURA=18 VQ_OPEN_AYAH=10 VQ_PLAY=1 VQ_VIDEO=1 VQ_TAB=quran|forYou|myVideos
    /// VQ_SHEET=saved|jump|settings|reading|translations`.
    private func applyDebugLaunchRoute() {
        let env = ProcessInfo.processInfo.environment
        if let reciter = env["VQ_RECITER"].flatMap(Int.init) { player.selectReciter(reciter) }
        if let sura = env["VQ_OPEN_SURA"].flatMap(Int.init) {
            let ayah = env["VQ_OPEN_AYAH"].flatMap(Int.init) ?? 1
            if env["VQ_VIDEO"] != nil, let verse = VQQuranRepository.shared.verse(sura: sura, ayah: ayah) {
                router.openVideoMode(VQVideoModeRequest(start: verse))
            } else {
                router.openReader(sura: sura, ayah: ayah, select: env["VQ_OPEN_AYAH"] != nil)
                if env["VQ_PLAY"] != nil, let surah = Sura(quran: VQContainer.quran, suraNumber: sura) {
                    player.play(surah.verses)
                }
            }
        }
        switch env["VQ_TAB"] {
        case "quran": router.tab = .quran
        case "forYou": router.tab = .forYou
        case "myVideos": router.tab = .myVideos
        default: break
        }
        if env["VQ_KHATMAH_DEMO"] != nil, VQKhatmahStore.shared.plans.isEmpty {
            VQKhatmahStore.shared.createPlan(pace: .monthly30, style: .fiveSalah, startPage: 5, name: "", targetEndDateKey: "")
        }
        if let kind = env["VQ_SHARE"], let verse = VQQuranRepository.shared.verse(sura: 18, ayah: 10) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                VQShare.present(verses: [verse], asVideo: kind == "video")
            }
        }
        if env["VQ_NIGHT_PLAY"] == "1" { VQNightRecitation.shared.start(router: router) }
        if env["VQ_RUQYAH_PLAY"] == "1" { VQRuqyah.shared.start(router: router) }
        // VQ_HIFZ=67:1-5 → reader with Learning & Hifz Repeat on that range.
        if let spec = env["VQ_HIFZ"]?.split(whereSeparator: { ":-".contains($0) }).compactMap({ Int($0) }), spec.count == 3,
           let start = VQQuranRepository.shared.verse(sura: spec[0], ayah: spec[1]),
           let end = VQQuranRepository.shared.verse(sura: spec[0], ayah: spec[2]) {
            router.practiceHifz(start.array(to: end))
        }
        if let period = env["VQ_PROTECTION_PLAY"].flatMap(VQProtectionPeriod.init(rawValue:)) {
            VQProtection.shared.start(period, router: router)
        }
        if let mode = env["VQ_UPDATE_TEST"] {
            VQAppUpdate.shared.applyDebugOverride(mode)
        }
        switch env["VQ_SHEET"] {
        case "saved": router.sheet = .saved
        case "jump": router.sheet = .jump(nil)
        case "settings": router.sheet = .settings(.general, readerTitle: false)
        case "reading": router.sheet = .settings(.reading, readerTitle: true)
        case "translations": router.sheet = .translations
        case "khatmah": router.sheet = .khatmah
        case "journal": router.openJournal()
        case "recitations": router.openRecitations()
        case "night": router.openRecitations(.settings(.beforeSleep))
        case "protection": router.openRecitations(.settings(.protection))
        case "ruqyah": router.openRecitations(.settings(.ruqyah))
        case "routine": router.openRecitations(.newRoutine)
        case "audio": router.sheet = .audioManager
        case "widgets": router.sheet = .widgets
        case "prayers": router.openPrayerTimes()
        default: break
        }
    }
    #endif
}

struct VQToast: View {
    @ObservedObject private var router = VQRouter.shared
    var bottomPadding: CGFloat = 90
    /// Snackbars sit at the top over the app (clear of the reader's controls), at the bottom in sheets.
    var actionAtTop = true

    var body: some View {
        if let toast = router.toast {
            if let action = router.toastAction {
                HStack(spacing: 12) {
                    Text(toast)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button(action.title) { router.performToastAction() }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(hex(0x6FD3B8))
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(.black.opacity(0.86), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
                .padding(actionAtTop ? .top : .bottom, actionAtTop ? 8 : bottomPadding)
                .frame(maxHeight: .infinity, alignment: actionAtTop ? .top : .bottom)
                .transition(.move(edge: actionAtTop ? .top : .bottom).combined(with: .opacity))
            } else {
                Text(toast)
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(.horizontal, 24)
                    .padding(.bottom, bottomPadding)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
    }
}

/// App-level sheets (also reused inside Video Mode).
struct VQSheetContent: View {
    let sheet: VQSheet

    var body: some View {
        Group {
            switch sheet {
            case .settings(let tab, let readerTitle):
                VQSettingsSheet(initialTab: tab, readerTitle: readerTitle)
            case .translations:
                VQTranslationsSheet()
            case .saved:
                VQSavedTagsView()
            case .saveTag(let verses):
                VQSaveTagSheet(verses: verses)
            case .jump(let current):
                VQJumpSheet(current: current)
            case .aboutUs:
                VQAboutSheet(kind: .us)
            case .aboutSources:
                VQAboutSheet(kind: .sources)
            case .khatmah:
                VQKhatmahSheet()
            case .journal:
                VQJournalSheet()
            case .audioManager:
                VQAudioManagerSheet()
            case .widgets:
                VQWidgetGuideSheet()
            case .dayComplete(let verses):
                VQDayCompleteSheet(verses: verses)
            case .blockComplete(let done):
                VQDayCompleteSheet(verses: done.verses, block: done)
            }
        }
        .vqThemed()
        // Sheets cover the root overlay, so toasts raised from a sheet show here.
        .overlay(alignment: .bottom) { VQToast(bottomPadding: 24, actionAtTop: false) }
    }
}
