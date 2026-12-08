//
//  VQRouter.swift
//  VideoQuran
//
//  App-level navigation state (Android ReelsAppRoot's selectedHomeTab, reader target,
//  Video Mode and sheet flags).
//

import QuranKit
import QuranViewFeature
import SwiftUI
import UIKit

/// Android ReelsHomeTab: Today (home cards) · Quran (surah index) · For You · My Videos.
enum VQTab: Hashable {
    case home, quran, forYou, myVideos
}

/// Opens the reader on the page containing `ayah`, or on `page`.
struct VQReaderTarget: Hashable {
    let page: Int
    let highlight: AyahNumber?
    /// Last ayah of a selected range (a routine's range sent to Hifz practice).
    var highlightEnd: AyahNumber?
    /// Open Learning & Hifz Repeat on the selection once the page shows.
    var openHifz = false

    init(page: Int) {
        self.page = page
        highlight = nil
    }

    init(verse: AyahNumber, select: Bool = false) {
        page = verse.page.pageNumber
        highlight = select ? verse : nil
    }

    /// The range selected, with Learning & Hifz Repeat opening on it.
    init(hifz verses: [AyahNumber]) {
        page = verses.first?.page.pageNumber ?? 1
        highlight = verses.first
        highlightEnd = verses.count > 1 ? verses.last : nil
        openHifz = true
    }
}

/// Verses shown full-screen in Video Mode: the whole surah, starting at `start`,
/// with `range` as the active (repeatable) selection.
struct VQVideoModeRequest: Identifiable {
    let id = UUID()
    let sura: Sura
    let start: AyahNumber
    let range: [AyahNumber]
    /// Recitation routine (Before Sleep, …) to follow, step by step.
    let recitation: VQRecitationSession?
    /// Called once when the last ayah of `range` is reached (Friday Al-Kahf marks itself done).
    let onReachEnd: (@MainActor () -> Void)?

    init(start: AyahNumber, range: [AyahNumber]? = nil, recitation: VQRecitationSession? = nil, onReachEnd: (@MainActor () -> Void)? = nil) {
        sura = start.sura
        self.start = start
        self.range = range ?? [start]
        self.recitation = recitation
        self.onReachEnd = onReachEnd
    }
}

enum VQSettingsTab: String, CaseIterable, Identifiable {
    case general = "General", reading = "Reading", audio = "Audio"
    var id: String { rawValue }
}

struct VQBlockComplete {
    let title: String
    let verses: [AyahNumber]
    /// Where the next block starts, for Next Block; nil when it is not ready yet.
    let nextPage: Int?
}

/// Recitations, pushed on the Today tab: the full list, or one routine's settings straight away
/// (cards, Settings, notifications, widgets).
enum VQRecitationRoute: Hashable {
    case all
    case settings(VQRecitationSettings)
    /// My routines editor for a new routine.
    case newRoutine
}

enum VQSheet: Identifiable {
    /// Reader & Reciter settings over the reader (Home Settings is a pushed page).
    case readerSettings
    case translations
    case saved
    case saveTag([AyahNumber])
    case jump(AyahNumber?)
    case khatmah
    case journal
    case audioManager
    case widgets
    /// The day's Reading Plan is done: "Alhamdulillah" and "Which ayah stayed with you?".
    case dayComplete([AyahNumber])
    /// One block done in the reader, more to come today: same moment, plus Next Block.
    case blockComplete(VQBlockComplete)

    var id: String {
        switch self {
        case .readerSettings: "readerSettings"
        case .translations: "translations"
        case .saved: "saved"
        case .saveTag(let verses): "save-\(verses.first?.description ?? "")-\(verses.count)"
        case .jump: "jump"
        case .khatmah: "khatmah"
        case .journal: "journal"
        case .audioManager: "audioManager"
        case .widgets: "widgets"
        case .dayComplete(let verses): "dayComplete-\(verses.first?.description ?? "")"
        case .blockComplete(let done): "blockComplete-\(done.title)-\(done.verses.first?.description ?? "")"
        }
    }
}

struct VQToastAction {
    let id = UUID()
    let title: String
    let handler: @MainActor () -> Void
}

@MainActor
final class VQRouter: ObservableObject {
    static let shared = VQRouter()

    @Published var tab: VQTab = .home {
        // Android ReelsAnalytics.logTabSelected (tab names as on Android).
        didSet {
            guard tab != oldValue else { return }
            let name = switch tab {
            case .home: "home"
            case .quran: "quran"
            case .forYou: "preview"
            case .myVideos: "my_videos"
            }
            VQFirebase.logEvent("home_tab_selected", ["tab": name])
        }
    }
    /// Each tab has its own navigation stack: the reader opens on Today, or on Quran from its index.
    @Published var homePath: [VQReaderTarget] = []
    @Published var quranPath: [VQReaderTarget] = []
    /// The Prayer Times page, pushed on the Today tab (Home row, Settings, widgets).
    @Published var showPrayerTimes = false
    /// My Qur'an Journey, pushed on the Today tab (matching Android's full-screen page).
    @Published var showJournal = false
    /// Home Settings and About Us, pushed on the Today tab (Android: full-screen pages).
    @Published var showHomeSettings = false
    @Published var showAbout = false
    /// The Recitations page or a routine's settings, pushed on the Today tab.
    @Published var recitationRoute: VQRecitationRoute?
    @Published var sheet: VQSheet?
    /// The reader turns to this page (Next Block from the completion sheet).
    @Published var readerJumpPage: Int?
    @Published var videoMode: VQVideoModeRequest?
    /// Android pendingPreviewLaunch: For You opens on this reel (push `preview`).
    @Published var forYouLaunch: VQVerseEntry?
    @Published var toast: String?
    /// Optional button on the current toast (e.g. "Undo"); such toasts stay up longer and take taps.
    @Published private(set) var toastAction: VQToastAction?

    /// Opens the reader on the Quran tab when it is showing, otherwise on Today
    /// (cards, notifications, widgets: Android returns them to Today too).
    func openReader(_ target: VQReaderTarget) {
        if tab != .quran { tab = .home }
        sheet = nil
        showPrayerTimes = false
        showHomeSettings = false
        showAbout = false
        showJournal = false
        if tab == .quran {
            if let current = quranPath.last, current.page == target.page, target.highlight == nil { return }
            quranPath = [target]
        } else {
            recitationRoute = nil
            if let current = homePath.last, current.page == target.page, target.highlight == nil { return }
            homePath = [target]
        }
    }

    /// Practice a routine's range in the reader with Learning & Hifz Repeat.
    func practiceHifz(_ verses: [AyahNumber]) {
        guard !verses.isEmpty else { return }
        videoMode = nil
        openReader(VQReaderTarget(hifz: verses))
    }

    func openReader(sura: Int, ayah: Int = 1, select: Bool = false) {
        guard let verse = VQQuranRepository.shared.verse(sura: sura, ayah: ayah) else { return }
        openReader(VQReaderTarget(verse: verse, select: select))
    }

    /// A page of its own (Android: the full-screen ReelsPrayerTimesSheet), not a sheet.
    func openPrayerTimes() {
        tab = .home
        sheet = nil
        videoMode = nil
        homePath = []
        recitationRoute = nil
        showJournal = false
        showPrayerTimes = true
        showHomeSettings = false
        showAbout = false
    }

    /// Home Settings as a pushed page on the Today tab (Android HomeSettingsScreen).
    func openHomeSettings() {
        openPage { $0.showHomeSettings = true }
    }

    /// About Us (with About Sources and Contact Us) as a pushed page on the Today tab.
    func openAbout() {
        openPage { $0.showAbout = true }
    }

    private func openPage(_ show: (VQRouter) -> Void) {
        tab = .home
        sheet = nil
        videoMode = nil
        homePath = []
        recitationRoute = nil
        showJournal = false
        showPrayerTimes = false
        showHomeSettings = false
        showAbout = false
        show(self)
    }

    /// My Qur'an Journey as a pushed page on the Today tab (matching Android's full-screen page).
    func openJournal() {
        tab = .home
        sheet = nil
        videoMode = nil
        homePath = []
        showPrayerTimes = false
        showHomeSettings = false
        showAbout = false
        recitationRoute = nil
        showJournal = true
    }

    /// Recitations as pages of their own on the Today tab, not sheets.
    func openRecitations(_ route: VQRecitationRoute = .all) {
        tab = .home
        sheet = nil
        videoMode = nil
        homePath = []
        showPrayerTimes = false
        showHomeSettings = false
        showAbout = false
        showJournal = false
        recitationRoute = route
    }

    /// Android openEntryInPreview: the For You tab, on `entry` (pinned first if it is not in the feed).
    func openInForYou(_ entry: VQVerseEntry) {
        sheet = nil
        videoMode = nil
        showPrayerTimes = false
        showHomeSettings = false
        showAbout = false
        showJournal = false
        forYouLaunch = entry
        tab = .forYou
    }

    func openVideoMode(_ request: VQVideoModeRequest) {
        sheet = nil
        videoMode = request
    }

    func showToast(_ message: String, action: VQToastAction? = nil) {
        toast = message
        toastAction = action
        let id = action?.id
        Task { @MainActor in
            // Android Toast.LENGTH_SHORT / LENGTH_LONG; Snackbar LENGTH_LONG for an action.
            try? await Task.sleep(for: .seconds(action != nil ? 5 : message.count > 60 ? 3.5 : 2.2))
            if toast == message, toastAction?.id == id { dismissToast() }
        }
    }

    func dismissToast() {
        toast = nil
        toastAction = nil
    }

    func performToastAction() {
        let action = toastAction
        dismissToast()
        action?.handler()
    }
}

/// Presents the shared share studio (QuranViewFeature/ShareImage) for image or video export.
@MainActor
enum VQShare {
    static func present(verses: [AyahNumber], asVideo: Bool, reciterId: Int? = nil, backgroundId: String? = nil) {
        guard !verses.isEmpty, let presenter = topViewController() else { return }
        VQAudioPlayer.shared.stop()
        let controller = AyahShareImageViewController(
            verses: verses,
            databasesURL: VQConstants.databasesURL,
            quranFileURL: VQContainer.shared.quranUthmaniV2Database,
            appHost: VQConstants.appHost,
            isVideoMode: asVideo,
            initialReciterId: reciterId ?? VQAudioPlayer.shared.selectedReciterId,
            initialBackgroundId: backgroundId,
            onVideoExported: nil
        )
        presenter.present(controller, animated: true)
    }

    static func title(for verses: [AyahNumber]) -> String {
        guard let first = verses.first, let last = verses.last else { return "" }
        let range = first == last ? "\(first.ayah)" : "\(first.ayah)–\(last.ayah)"
        return "\(first.sura.vqName) \(first.sura.suraNumber):\(range)"
    }

    static func copy(_ ayahs: [VQAyah]) {
        guard let first = ayahs.first, let last = ayahs.last else { return }
        let arabic = ayahs.map(\.arabicWithMarker).joined(separator: " ")
        let translation = ayahs.compactMap(\.translation).joined(separator: " ")
        let reference = first.number == last.number
            ? first.number.vqReference
            : "\(first.number.sura.vqName) • \(first.number.sura.suraNumber):\(first.number.ayah)–\(last.number.ayah)"
        UIPasteboard.general.string = [arabic, translation, "— \(reference)"].filter { !$0.isEmpty }.joined(separator: "\n\n")
        VQRouter.shared.showToast("Ayah text copied to clipboard")
    }

    static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive } ?? UIApplication.shared.connectedScenes.first as? UIWindowScene
        var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
