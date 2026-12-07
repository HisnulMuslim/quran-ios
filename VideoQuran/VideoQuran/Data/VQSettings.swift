//
//  VQSettings.swift
//  VideoQuran
//
//  Port of ReelsPreferences. Labels and defaults follow the Android app.
//

import SwiftUI

enum VQDisplayMode: String, CaseIterable, Identifiable {
    case both, translation, arabic
    var id: String { rawValue }
    var title: String {
        switch self {
        case .both: "Arabic & Trans."
        case .translation: "Translation"
        case .arabic: "Arabic Only"
        }
    }

    var showsArabic: Bool { self != .translation }
    var showsTranslation: Bool { self != .arabic }
}

enum VQAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum VQDarkStyle: String, CaseIterable, Identifiable {
    case obsidianEmerald, smokedEspresso
    var id: String { rawValue }
    var title: String { self == .obsidianEmerald ? "Obsidian Emerald" : "Smoked Espresso" }
}

enum VQReadingTheme: String, CaseIterable, Identifiable {
    case light, cream, sage, slate, dark
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum VQArabicFont: String, CaseIterable, Identifiable {
    case hafsBold, kitab, naskh, system
    var id: String { rawValue }
    var title: String {
        switch self {
        case .hafsBold: "Hafs Bold"
        case .kitab: "Kitab"
        case .naskh: "Naskh"
        case .system: "System"
        }
    }
}

enum VQAyahLayout: String, CaseIterable, Identifiable {
    case divider, bands, cards, leftBar
    var id: String { rawValue }
    var title: String {
        switch self {
        case .divider: "Divider"
        case .bands: "Bands"
        case .cards: "Cards"
        case .leftBar: "Left Bar"
        }
    }
}

/// For You loop behaviour (Android PreviewLoopMode).
enum VQLoopMode: String, CaseIterable {
    case once, three, infinite
    var title: String {
        switch self {
        case .once: "1× Next"
        case .three: "3× Next"
        case .infinite: "∞ Loop"
        }
    }

    var next: VQLoopMode {
        switch self {
        case .once: .three
        case .three: .infinite
        case .infinite: .once
        }
    }
}

/// Video Mode backdrop choice (Android video_mode_backdrop_*).
enum VQBackdropChoice: Hashable {
    case autoAmbient
    case calmGradient
    case item(String)

    var storageValue: String {
        switch self {
        case .autoAmbient: "auto"
        case .calmGradient: "gradient"
        case .item(let id): id
        }
    }

    init(storageValue: String?) {
        switch storageValue {
        case nil, "auto": self = .autoAmbient
        case "gradient": self = .calmGradient
        case let id?: self = .item(id)
        }
    }
}

@MainActor
final class VQSettings: ObservableObject {
    static let shared = VQSettings()

    /// Android sizes are in sp; the Hafs face renders smaller on iOS at the same point size.
    static let arabicPointScale = 1.2
    static let defaultArabicSize = 24.0
    static let defaultTranslationSize = 16.0
    /// Android ReelsPreferences MIN/MAX_VIDEO_ARABIC_TEXT_SIZE.
    static let videoTextSizeRange = 18.0 ... 64.0
    static let arabicSizeRange = 16.0 ... 44.0
    static let translationSizeRange = 12.0 ... 30.0
    static let playbackSpeeds: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

    private let defaults = UserDefaults.standard

    @Published var hasOnboarded: Bool { didSet { store(hasOnboarded, Keys.onboarded) } }
    @Published var displayMode: VQDisplayMode { didSet { store(displayMode.rawValue, Keys.displayMode) } }
    @Published var appearance: VQAppearance { didSet { store(appearance.rawValue, Keys.appearance) } }
    @Published var darkStyle: VQDarkStyle { didSet { store(darkStyle.rawValue, Keys.darkStyle) } }
    @Published var readingTheme: VQReadingTheme { didSet { store(readingTheme.rawValue, Keys.readingTheme) } }
    @Published var arabicFont: VQArabicFont { didSet { store(arabicFont.rawValue, Keys.arabicFont) } }
    @Published var ayahLayout: VQAyahLayout { didSet { store(ayahLayout.rawValue, Keys.ayahLayout) } }
    @Published var arabicFontSize: Double { didSet { store(arabicFontSize, Keys.arabicSize) } }
    @Published var translationFontSize: Double { didSet { store(translationFontSize, Keys.translationSize) } }
    @Published var playbackSpeed: Float { didSet { store(playbackSpeed, Keys.playbackSpeed) } }
    @Published var videoModeTextSize: Double { didSet { store(videoModeTextSize, Keys.videoTextSize) } }
    /// Video Mode Silent + Hifz: blur each ayah until tapped (Android KEY_VIDEO_HIFZ_BLUR).
    @Published var videoHifzBlur: Bool { didSet { store(videoHifzBlur, Keys.videoHifzBlur) } }
    @Published var hideTranslationInVideo: Bool { didSet { store(hideTranslationInVideo, Keys.hideVideoTranslation) } }
    @Published var wordHighlight: Bool { didSet { store(wordHighlight, Keys.wordHighlight) } }
    @Published var hideTranslationInFeed: Bool { didSet { store(hideTranslationInFeed, Keys.hideFeedTranslation) } }
    @Published var feedMuted: Bool { didSet { store(feedMuted, Keys.feedMuted) } }
    @Published var feedLoopMode: VQLoopMode { didSet { store(feedLoopMode.rawValue, Keys.feedLoop) } }
    /// `nil` = Auto (each reel's curated reciter).
    @Published var feedReciterId: Int? { didSet { store(feedReciterId ?? -1, Keys.feedReciter) } }
    @Published var backdrop: VQBackdropChoice { didSet { store(backdrop.storageValue, Keys.backdrop) } }
    @Published var lastReadPage: Int {
        didSet {
            store(lastReadPage, Keys.lastPage)
            VQQuranDays.shared.recordPage(lastReadPage) // My Qur'an Journey surah map
        }
    }
    /// Hijri date shift in days (-2…+2) to match the local moon sighting (Prayer Times widget).
    @Published var hijriOffset: Int { didSet { store(hijriOffset, Keys.hijriOffset) } }
    /// Whether the Prayer Times page shows the reading plan & Before Sleep rows under each prayer.
    @Published var showReadingPlanInPrayerTimes: Bool { didSet { store(showReadingPlanInPrayerTimes, Keys.showPrayerPlan) } }
    /// Whether the reader was ever opened (Android getLastRead() != null): drives Continue Reading.
    var hasLastRead: Bool { UserDefaults.standard.object(forKey: Keys.lastPage) != nil }
    /// `nil` means Arabic only (no active translation).
    @Published var activeTranslationId: Int? {
        didSet { store(activeTranslationId ?? -1, Keys.activeTranslation) }
    }

    private init() {
        let d = UserDefaults.standard
        hasOnboarded = d.bool(forKey: Keys.onboarded)
        displayMode = VQDisplayMode(rawValue: d.string(forKey: Keys.displayMode) ?? "") ?? .both
        appearance = VQAppearance(rawValue: d.string(forKey: Keys.appearance) ?? "") ?? .system
        darkStyle = VQDarkStyle(rawValue: d.string(forKey: Keys.darkStyle) ?? "") ?? .obsidianEmerald
        readingTheme = VQReadingTheme(rawValue: d.string(forKey: Keys.readingTheme) ?? "") ?? .dark
        arabicFont = VQArabicFont(rawValue: d.string(forKey: Keys.arabicFont) ?? "") ?? .hafsBold
        ayahLayout = VQAyahLayout(rawValue: d.string(forKey: Keys.ayahLayout) ?? "") ?? .divider
        arabicFontSize = d.object(forKey: Keys.arabicSize) as? Double ?? Self.defaultArabicSize
        translationFontSize = d.object(forKey: Keys.translationSize) as? Double ?? Self.defaultTranslationSize
        playbackSpeed = d.object(forKey: Keys.playbackSpeed) as? Float ?? 1.0
        videoModeTextSize = d.object(forKey: Keys.videoTextSize) as? Double ?? 24
        hideTranslationInVideo = d.bool(forKey: Keys.hideVideoTranslation)
        videoHifzBlur = d.bool(forKey: Keys.videoHifzBlur)
        wordHighlight = d.object(forKey: Keys.wordHighlight) as? Bool ?? true
        hideTranslationInFeed = d.bool(forKey: Keys.hideFeedTranslation)
        feedMuted = d.bool(forKey: Keys.feedMuted)
        feedLoopMode = VQLoopMode(rawValue: d.string(forKey: Keys.feedLoop) ?? "") ?? .once
        let feedReciter = d.object(forKey: Keys.feedReciter) as? Int ?? -1
        feedReciterId = feedReciter < 0 ? nil : feedReciter
        backdrop = VQBackdropChoice(storageValue: d.string(forKey: Keys.backdrop))
        lastReadPage = max(1, d.integer(forKey: Keys.lastPage))
        hijriOffset = min(max(d.integer(forKey: Keys.hijriOffset), VQHijri.offsetRange.lowerBound), VQHijri.offsetRange.upperBound)
        showReadingPlanInPrayerTimes = d.object(forKey: Keys.showPrayerPlan) as? Bool ?? false
        let stored = d.object(forKey: Keys.activeTranslation) as? Int ?? VQTranslationCatalog.bundledEnglishId
        activeTranslationId = stored < 0 ? nil : stored
    }

    /// Effective display mode: Arabic only when no translation is active.
    var effectiveDisplayMode: VQDisplayMode {
        activeTranslationId == nil ? .arabic : displayMode
    }

    func resetTextSizes() {
        arabicFontSize = Self.defaultArabicSize
        translationFontSize = Self.defaultTranslationSize
    }

    private func store(_ value: Any, _ key: String) { defaults.set(value, forKey: key) }

    private enum Keys {
        static let onboarded = "vq.onboarded"
        static let displayMode = "vq.displayMode"
        static let appearance = "vq.appearance"
        static let darkStyle = "vq.darkStyle"
        static let readingTheme = "vq.readingTheme"
        static let arabicFont = "vq.arabicFont"
        static let ayahLayout = "vq.ayahLayout"
        static let arabicSize = "vq.arabicFontSize.sp"
        static let translationSize = "vq.translationFontSize.sp"
        static let playbackSpeed = "vq.playbackSpeed"
        static let videoTextSize = "vq.videoTextSize"
        static let hideVideoTranslation = "vq.video.hideTranslation"
        static let wordHighlight = "vq.wordHighlight"
        static let hideFeedTranslation = "vq.feed.hideTranslation"
        static let feedMuted = "vq.feed.muted"
        static let feedLoop = "vq.feed.loop"
        static let feedReciter = "vq.feed.reciter"
        static let backdrop = "vq.video.backdrop"
        static let lastPage = "vq.lastPage"
        static let hijriOffset = "vq.hijriOffset"
        static let showPrayerPlan = "vq.prayerTimes.showReadingPlan"
        static let videoHifzBlur = "vq.videoHifzBlur"
        static let activeTranslation = "vq.activeTranslationId"
    }
}
