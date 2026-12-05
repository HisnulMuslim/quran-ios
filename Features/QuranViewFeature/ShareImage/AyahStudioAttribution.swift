//
//  AyahStudioAttribution.swift
//  Quran
//
//  Share Studio "Attribution" tab, shared by Kannada Quran and Video Quran (Android
//  feature/sharestudio: StudioCustomizationTab, AyahCardWatermarkMode, ClosingDua*,
//  RecitationMilestoneTracker). Reading or listening time unlocks cleaner exports; Jumu'ah counts 2x.
//

import Combine
import Localization
import UIKit

// MARK: - Tabs

public enum AyahStudioTab: String, CaseIterable, Identifiable {
    case style
    case audioAndRange
    case attribution

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .style: lChoice(kn: "ಶೈಲಿ", en: "Style", ar: "التصميم")
        case .audioAndRange: lChoice(kn: "ಆಡಿಯೋ ಮತ್ತು ಶ್ರೇಣಿ", en: "Audio & Range", ar: "الصوت والنطاق")
        case .attribution: lChoice(kn: "ಕ್ರೆಡಿಟ್ ಮತ್ತು ದುಆ", en: "Attribution", ar: "النسب والدعاء")
        }
    }

    /// Video: Style | Audio & Range | Attribution. Image: Style | Attribution.
    public static func tabs(isVideoMode: Bool) -> [AyahStudioTab] {
        isVideoMode ? [.style, .audioAndRange, .attribution] : [.style, .attribution]
    }
}

// MARK: - Watermark

public enum AyahCardWatermarkMode: String, CaseIterable, Identifiable {
    case fullBadge = "full_badge"
    case minimalText = "minimal_text"
    case none

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .fullBadge: lChoice(kn: "ಪೂರ್ಣ ಬ್ಯಾಡ್ಜ್", en: "Full Badge (QR)", ar: "الشارة الكاملة")
        case .minimalText: lChoice(kn: "ಸರಳ ಕ್ರೆಡಿಟ್", en: "Minimal Credit", ar: "نص مختصر")
        case .none: lChoice(kn: "ಬ್ಯಾಡ್ಜ್ ರಹಿತ", en: "No Badge", ar: "بدون شارة")
        }
    }

    /// Points needed to use the mode (Full Badge is always available).
    public var unlockPoints: Int {
        switch self {
        case .fullBadge: 0
        case .minimalText: RecitationMilestoneTracker.minimalUnlockPoints
        case .none: RecitationMilestoneTracker.cleanUnlockPoints
        }
    }

    static let displayURL = "quran.hisnulmuslimdua.com"

    /// "Brand  •  quran.hisnulmuslimdua.com" (Android formatMinimalCreditLabel).
    static var minimalCreditLabel: String {
        let brand = (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? "Video Quran"
        return "\(brand)  •  \(displayURL)"
    }
}

// MARK: - Closing Du'a

public enum ClosingDuaMode: String, CaseIterable, Identifiable {
    case off
    case parentsAndAll = "parents_all"
    case customDeceased = "custom_deceased"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .off: lChoice(kn: "ಆಫ್", en: "Off", ar: "إيقاف")
        case .parentsAndAll: lChoice(kn: "ಆಯ್ದ ದುಆ", en: "Preset Du'a", ar: "أدعية مختارة")
        case .customDeceased: lChoice(kn: "ಮರಣಹೊಂದಿದವರಿಗಾಗಿ", en: "For Deceased", ar: "دعاء لمتوفى")
        }
    }
}

public enum ClosingDuaPreset: String, CaseIterable, Identifiable {
    case parentsAndAll = "parents_all"
    case forParents = "for_parents"
    case goodInBothWorlds = "both_worlds"
    case steadfastHeart = "steadfast_heart"
    case mercyAndGuidance = "mercy_guidance"
    case righteousFamily = "family_offspring"
    case lightOfQuran = "light_of_quran"
    case salawatProphet = "salawat_prophet"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .parentsAndAll: lChoice(kn: "ತಂದೆ-ತಾಯಿ ಮತ್ತು ಮುಸ್ಲಿಮರು", en: "Parents & Muslims", ar: "للوالدين والمسلمين")
        case .forParents: lChoice(kn: "ಮಾತಾಪಿತರಿಗೆ ದಯೆ", en: "For Parents", ar: "بر الوالدين")
        case .goodInBothWorlds: lChoice(kn: "ಇಹ-ಪರದ ಒಳಿತು", en: "Both Worlds", ar: "خير الدنيا والآخرة")
        case .steadfastHeart: lChoice(kn: "ದೃಢ ಹೃದಯ", en: "Steadfast Heart", ar: "ثبات القلب")
        case .mercyAndGuidance: lChoice(kn: "ಕಾರುಣ್ಯ ಮತ್ತು ಮಾರ್ಗದರ್ಶನ", en: "Mercy & Guidance", ar: "الرحمة والرشد")
        case .righteousFamily: lChoice(kn: "ಕುಟುಂಬದ ಒಳಿತು", en: "Righteous Family", ar: "الذرية الصالحة")
        case .lightOfQuran: lChoice(kn: "ಕುರ್‌ಆನ್ ಬೆಳಕು", en: "Light of Qur'an", ar: "ربيع القلوب")
        case .salawatProphet: lChoice(kn: "ಪ್ರವಾದಿ ಸಲವಾತ್", en: "Salawat ﷺ", ar: "الصلاة على النبي ﷺ")
        }
    }

    var ayahRef: String? {
        switch self {
        case .forParents: "17:24"
        case .goodInBothWorlds: "2:201"
        case .steadfastHeart: "3:8"
        case .mercyAndGuidance: "18:10"
        case .righteousFamily: "25:74"
        case .parentsAndAll, .lightOfQuran, .salawatProphet: nil
        }
    }

    var isQuranic: Bool { ayahRef != nil }

    var uthmaniArabic: String {
        switch self {
        case .parentsAndAll: "اللَّهُمَّ اغْفِرْ لِوَالِدَيْنَا وَلِجَمِيعِ مَوْتَى الْمُسْلِمِينَ"
        case .forParents: "رَّبِّ ٱرۡحَمۡهُمَا كَمَا رَبَّيَانِي صَغِيرٗا"
        case .goodInBothWorlds: "رَبَّنَآ ءَاتِنَا فِي ٱلدُّنۡيَا حَسَنَةٗ وَفِي ٱلۡأٓخِرَةِ حَسَنَةٗ وَقِنَا عَذَابَ ٱلنَّارِ"
        case .steadfastHeart: "رَبَّنَا لَا تُزِغۡ قُلُوبَنَا بَعۡدَ إِذۡ هَدَيۡتَنَا وَهَبۡ لَنَا مِن لَّدُنكَ رَحۡمَةًۚ إِنَّكَ أَنتَ ٱلۡوَهَّابُ"
        case .mercyAndGuidance: "رَبَّنَآ ءَاتِنَا مِن لَّدُنكَ رَحۡمَةٗ وَهَيِّئۡ لَنَا مِنۡ أَمۡرِنَا رَشَدٗا"
        case .righteousFamily: "رَبَّنَا هَبۡ لَنَا مِنۡ أَزۡوَٰجِنَا وَذُرِّيَّٰتِنَا قُرَّةَ أَعۡيُنٖ وَٱجۡعَلۡنَا لِلۡمُتَّقِينَ إِمَامًا"
        case .lightOfQuran: "اللَّهُمَّ اجْعَلِ الْقُرْآنَ رَبِيعَ قُلُوبِنَا وَنُورَ صُدُورِنَا"
        case .salawatProphet: "اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ"
        }
    }

    var standardArabic: String {
        switch self {
        case .forParents: "رَّبِّ ارْحَمْهُمَا كَمَا رَبَّيَانِي صَغِيرًا"
        case .goodInBothWorlds: "رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ"
        case .steadfastHeart: "رَبَّنَا لَا تُزِغْ قُلُوبَنَا بَعْدَ إِذْ هَدَيْتَنَا وَهَبْ لَنَا مِن لَّدُنكَ رَحْمَةً ۚ إِنَّكَ أَنتَ الْوَهَّابُ"
        case .mercyAndGuidance: "رَبَّنَا آتِنَا مِن لَّدُنكَ رَحْمَةً وَهَيِّئْ لَنَا مِنْ أَمْرِنَا رَشَدًا"
        case .righteousFamily: "رَبَّنَا هَبْ لَنَا مِنْ أَزْوَاجِنَا وَذُرِّيَّاتِنَا قُرَّةَ أَعْيُنٍ وَاجْعَلْنَا لِلْمُتَّقِينَ إِمَامًا"
        case .parentsAndAll, .lightOfQuran, .salawatProphet: uthmaniArabic
        }
    }

    var translationEn: String {
        switch self {
        case .parentsAndAll: "O Allah, forgive our parents and all deceased Muslims."
        case .forParents: "My Lord, have mercy upon them as they brought me up [when I was] small."
        case .goodInBothWorlds: "Our Lord, give us in this world good and in the Hereafter good and protect us from the punishment of the Fire."
        case .steadfastHeart: "Our Lord, let not our hearts deviate after You have guided us and grant us from Yourself mercy."
        case .mercyAndGuidance: "Our Lord, grant us from Yourself mercy and prepare for us from our affair right guidance."
        case .righteousFamily: "Our Lord, grant us from among our wives and offspring comfort to our eyes and make us a leader for the righteous."
        case .lightOfQuran: "O Allah, make the Qur'an the spring of our hearts and the light of our chests."
        case .salawatProphet: "O Allah, send peace, blessings, and grace upon our Prophet Muhammad."
        }
    }

    var translationKn: String {
        switch self {
        case .parentsAndAll: "ಅಲ್ಲಾಹನೇ, ನಮ್ಮ ತಂದೆ-ತಾಯಿಗಳನ್ನು ಮತ್ತು ಮರಣಹೊಂದಿದ ಎಲ್ಲಾ ಮುಸ್ಲಿಮರನ್ನು ಕ್ಷಮಿಸು."
        case .forParents: "ಓ ನನ್ನ ರಬ್ಬ್! ಚಿಕ್ಕಂದಿನಲ್ಲಿ ಅವರಿಬ್ಬರೂ ನನ್ನನ್ನು ಸಾಕಿಸಲಹಿದಂತೆ ಅವರಿಗೆ ದಯೆ ತೋರು."
        case .goodInBothWorlds: "ಓ ನಮ್ಮ ರಬ್ಬ್! ನಮಗೆ ಇಹಲೋಕದಲ್ಲಿ ಒಳಿತನ್ನು ಮತ್ತು ಪರಲೋಕದಲ್ಲೂ ಒಳಿತನ್ನು ದಯಪಾಲಿಸು ಹಾಗೂ ನರಕ ಶಿಕ್ಷೆಯಿಂದ ಪಾರುಮಾಡು."
        case .steadfastHeart: "ಓ ನಮ್ಮ ರಬ್ಬ್! ನಮ್ಮನ್ನು ಸನ್ಮಾರ್ಗಕ್ಕೆ ಸೇರಿಸಿದ ಬಳಿಕ ನಮ್ಮ ಹೃದಯಗಳನ್ನು ವಕ್ರಗೊಳಿಸದಿರು, ನಿನ್ನ ವತಿಯ ದಯೆಯನ್ನು ನೀಡು."
        case .mercyAndGuidance: "ಓ ನಮ್ಮ ರಬ್ಬ್! ನಿನ್ನ ವತಿಯ ಕಾರುಣ್ಯವನ್ನು ದಯಪಾಲಿಸು ಮತ್ತು ನಮ್ಮ ಕಾರ್ಯವನ್ನು ಸರಿಯಾದ ವಿಧದಲ್ಲಿ ನಿರ್ವಹಿಸಲು ಅನುಕೂಲ ಮಾಡಿಕೊಡು."
        case .righteousFamily: "ಓ ನಮ್ಮ ರಬ್ಬ್! ನಮ್ಮ ಪತ್ನಿಯರಲ್ಲಿ ಮತ್ತು ಸಂತತಿಗಳಲ್ಲಿ ಕಣ್ಮನ ತಣಿಸುವಿಕೆಯನ್ನು ದಯಪಾಲಿಸು, ಭಯಭಕ್ತರಿಗೆ ಮಾದರಿಯನ್ನಾಗಿ ಮಾಡು."
        case .lightOfQuran: "ಅಲ್ಲಾಹನೇ, ಕುರ್‌ಆನ್ ಅನ್ನು ನಮ್ಮ ಹೃದಯಗಳ ವಸಂತವನ್ನಾಗಿಯೂ ನಮ್ಮ ಎದೆಗಳ ಬೆಳಕನ್ನಾಗಿಯೂ ಮಾಡು."
        case .salawatProphet: "ಅಲ್ಲಾಹನೇ, ನಮ್ಮ ಪ್ರವಾದಿ ಮುಹಮ್ಮದ್(ಸ) ಅವರ ಮೇಲೆ ಶಾಂತಿ ಮತ್ತು ಅನುಗ್ರಹವನ್ನು ಸುರಿಸು."
        }
    }

    var durationSec: Double {
        switch self {
        case .parentsAndAll, .forParents, .salawatProphet: 2.5
        case .mercyAndGuidance, .lightOfQuran: 2.8
        case .goodInBothWorlds, .steadfastHeart, .righteousFamily: 3.2
        }
    }
}

public enum DeceasedDuaTemplate: String, CaseIterable, Identifiable {
    case forgiveAndMercy = "forgive_mercy"
    case grantParadise = "grant_paradise"
    case lightGrave = "light_grave"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .forgiveAndMercy: lChoice(kn: "ಕ್ಷಮೆ ಮತ್ತು ಕರುಣೆ", en: "Forgive & Mercy", ar: "المغفرة والرحمة")
        case .grantParadise: lChoice(kn: "ಸ್ವರ್ಗ ಪ್ರದಾನ", en: "Grant Paradise", ar: "الفردوس الأعلى")
        case .lightGrave: lChoice(kn: "ಸಮಾಧಿಯ ಬೆಳಕು", en: "Light in Grave", ar: "نور القبر")
        }
    }

    var durationSec: Double { self == .forgiveAndMercy ? 2.5 : 3.0 }
}

public enum DeceasedGender: String, CaseIterable, Identifiable {
    case male, female

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .male: lChoice(kn: "ಪುರುಷ (اغفر له)", en: "Male (اغفر له)", ar: "ذكر (اغفر له)")
        case .female: lChoice(kn: "ಮಹಿಳೆ (اغفر لها)", en: "Female (اغفر لها)", ar: "أنثى (اغفر لها)")
        }
    }
}

public struct ClosingDuaRenderedLines: Equatable {
    public let headerLabel: String
    /// Mushaf (Uthmani) spelling, used with the Quran fonts for Quranic du'as.
    public let arabicText: String
    /// Standard spelling, used with general Arabic fonts.
    public let standardArabicText: String
    public let translationText: String
    public let ameenLabel: String
    public let isQuranicScript: Bool
}

public struct ClosingDuaConfig: Equatable {
    public static let maxNameLength = 30
    /// Audio fade before the outro frame (Android ClosingDuaConfig.AUDIO_FADE_OUT_MS).
    public static let audioFadeOutSec = 0.4

    public var mode: ClosingDuaMode = .off
    public var deceasedName = ""
    public var gender: DeceasedGender = .male
    public var preset: ClosingDuaPreset = .parentsAndAll
    public var deceasedTemplate: DeceasedDuaTemplate = .forgiveAndMercy

    public init() {}

    public var sanitizedName: String { Self.sanitizeDeceasedName(deceasedName) }
    public var isValid: Bool { mode != .customDeceased || !sanitizedName.isEmpty }
    public var isEnabledAndValid: Bool { mode != .off && isValid }

    public var durationSec: Double {
        guard isEnabledAndValid else { return 0 }
        switch mode {
        case .off: return 0
        case .parentsAndAll: return preset.durationSec
        case .customDeceased: return deceasedTemplate.durationSec
        }
    }

    public func buildLines() -> ClosingDuaRenderedLines? {
        guard isEnabledAndValid else { return nil }
        let header = lChoice(kn: "ಸಮಾಪನ ದುಆ", en: "CLOSING DU'A", ar: "دعاء ختامي")
        let isArabicUI = lChoice(kn: "kn", en: "en", ar: "ar") == "ar"
        let isKannada = lChoice(kn: "kn", en: "en", ar: "ar") == "kn"
        let ameen = isArabicUI ? "آمين" : "Ameen • آمين"

        switch mode {
        case .off:
            return nil
        case .parentsAndAll:
            return ClosingDuaRenderedLines(
                headerLabel: preset.ayahRef.map { "\(header) • \($0)" } ?? header,
                arabicText: preset.uthmaniArabic,
                standardArabicText: preset.standardArabic,
                translationText: isKannada ? preset.translationKn : (isArabicUI ? "" : preset.translationEn),
                ameenLabel: ameen,
                isQuranicScript: preset.isQuranic
            )
        case .customDeceased:
            let name = sanitizedName
            let arabicName = Self.isPureArabicName(name)
            let male = gender == .male
            let target = arabicName ? "لِـ \(name)" : (male ? "لَهُ" : "لَهَا")
            let arabic: String
            switch deceasedTemplate {
            case .forgiveAndMercy:
                arabic = "اللَّهُمَّ اغْفِرْ \(target) \(male ? "وَارْحَمْهُ" : "وَارْحَمْهَا")"
            case .grantParadise:
                arabic = "اللَّهُمَّ اغْفِرْ \(target) \(male ? "وَأَسْكِنْهُ" : "وَأَسْكِنْهَا") فَسِيحَ جَنَّاتِكَ"
            case .lightGrave:
                arabic = "اللَّهُمَّ نَوِّرْ \(target) \(male ? "قَبْرَهُ" : "قَبْرَهَا")"
            }
            let translation: String
            if isKannada {
                switch deceasedTemplate {
                case .forgiveAndMercy: translation = "ಅಲ್ಲಾಹನೇ, \(name) ಅವರನ್ನು ಕ್ಷಮಿಸು ಮತ್ತು ಅವರ ಮೇಲೆ ಕರುಣೆ ತೋರು."
                case .grantParadise: translation = "ಅಲ್ಲಾಹನೇ, \(name) ಅವರನ್ನು ಕ್ಷಮಿಸಿ, ವಿಶಾಲವಾದ ಸ್ವರ್ಗದಲ್ಲಿ ನೆಲೆ ನೀಡು."
                case .lightGrave: translation = "ಅಲ್ಲಾಹನೇ, \(name) ಅವರ ಸಮಾಧಿಯನ್ನು ಪ್ರಕಾಶಗೊಳಿಸು ಮತ್ತು ಶಾಂತಿ ನೀಡು."
                }
            } else if isArabicUI {
                translation = arabicName ? "" : "الدعاء لـ \(name) — رحمه الله"
            } else {
                let pronoun = male ? "him" : "her"
                switch deceasedTemplate {
                case .forgiveAndMercy: translation = "O Allah, forgive \(name) and have mercy on \(pronoun)."
                case .grantParadise: translation = "O Allah, forgive \(name) and grant \(pronoun) the highest Paradise."
                case .lightGrave: translation = "O Allah, illuminate \(name)'s grave with light and peace."
                }
            }
            return ClosingDuaRenderedLines(
                headerLabel: header,
                arabicText: arabic,
                standardArabicText: arabic,
                translationText: translation,
                ameenLabel: ameen,
                isQuranicScript: false
            )
        }
    }

    /// Letters, spaces, `.`, `-` and `'` only; URLs removed; at most 30 characters.
    public static func sanitizeDeceasedName(_ raw: String) -> String {
        guard !raw.trimmingCharacters(in: .whitespaces).isEmpty else { return "" }
        let noURLs = raw.replacingOccurrences(of: "(https?://\\S+|www\\.\\S+)", with: " ", options: [.regularExpression, .caseInsensitive])
        let filtered = String(noURLs.unicodeScalars.filter {
            CharacterSet.letters.contains($0) || $0 == " " || $0 == "." || $0 == "-" || $0 == "'"
        }.map(Character.init))
        let collapsed = filtered.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        return collapsed.count <= maxNameLength
            ? collapsed
            : String(collapsed.prefix(maxNameLength)).trimmingCharacters(in: .whitespaces)
    }

    static func isPureArabicName(_ name: String) -> Bool {
        var hasArabic = false
        for scalar in name.unicodeScalars where scalar != " " {
            guard (0x0621 ... 0x064A).contains(scalar.value) || scalar.value == 0x0671 else { return false }
            hasArabic = true
        }
        return hasArabic
    }
}

// MARK: - Milestone tracker

/// Counts active reading/listening seconds (foreground with a touch in the last 60 s, or any
/// recitation playing), 2x on Fridays, and unlocks Minimal Credit at 45 min and No Badge at 3 h.
/// Both apps start it at launch; audio players report state via `audioStateNotification`.
@MainActor
public final class RecitationMilestoneTracker: ObservableObject {
    public static let shared = RecitationMilestoneTracker()

    public nonisolated static let minimalUnlockPoints = 45 * 60
    public nonisolated static let cleanUnlockPoints = 3 * 60 * 60
    static let idleTimeout: TimeInterval = 60
    private static let flushCadence = 15

    /// Post with `userInfo["playing": Bool, "source": String]` whenever a recitation starts or stops.
    public nonisolated static let audioStateNotification = Notification.Name("QuranRecitationAudioStateChanged")

    private enum Keys {
        static let points = "video_quran_milestones.milestone_points"
        static let minimalNotified = "video_quran_milestones.milestone_minimal_notified"
        static let cleanNotified = "video_quran_milestones.milestone_clean_notified"
        static let debugFriday = "video_quran_milestones.debug_friday_forced"
        static let journalTotal = "video_quran_milestones.journal_total_seconds"
        static let journalFriday = "video_quran_milestones.journal_friday_seconds"
        static let journalDailyLog = "video_quran_milestones.journal_daily_log"
        static let journalGoal = "video_quran_milestones.journal_daily_goal_minutes"
    }

    // MARK: Reading journal (Android ReadingJournalSnapshot): real seconds, no Friday multiplier.

    public nonisolated static let defaultDailyGoalMinutes = 10
    public nonisolated static let dailyGoalOptions = [5, 10, 15, 30]
    private static let maxRetainedJournalDays = 366

    public struct JournalDay: Identifiable, Equatable {
        public let dateKey: String
        public let date: Date
        public let seconds: Int
        public var id: String { dateKey }
    }

    /// Active seconds per day, keyed "yyyy-MM-dd".
    @Published public private(set) var journalDailySeconds: [String: Int] = [:]
    @Published public private(set) var journalTotalSeconds = 0
    @Published public private(set) var journalFridaySeconds = 0
    @Published public private(set) var dailyGoalMinutes = RecitationMilestoneTracker.defaultDailyGoalMinutes

    private let defaults = UserDefaults.standard

    @Published public private(set) var points: Int
    @Published public private(set) var isDebugFridayForced: Bool
    /// A tier unlocked since the user last saw the celebration toast.
    @Published public private(set) var pendingCelebration: AyahCardWatermarkMode?

    private var started = false
    private var timer: Timer?
    private var lastInteraction: Date?
    private var activeAudioSources: Set<String> = []
    private var unflushedTicks = 0
    private var observers: [NSObjectProtocol] = []

    private init() {
        points = defaults.integer(forKey: Keys.points)
        isDebugFridayForced = defaults.bool(forKey: Keys.debugFriday)
        loadJournal()
        refreshCelebration()
    }

    // MARK: State

    public var isMinimalUnlocked: Bool { points >= Self.minimalUnlockPoints }
    public var isCleanUnlocked: Bool { points >= Self.cleanUnlockPoints }
    public var isFridayMultiplierActive: Bool { isDebugFridayForced || Calendar.current.component(.weekday, from: Date()) == 6 }

    public func isUnlocked(_ mode: AyahCardWatermarkMode) -> Bool { points >= mode.unlockPoints }

    public var nextTargetPoints: Int? {
        if !isMinimalUnlocked { return Self.minimalUnlockPoints }
        if !isCleanUnlocked { return Self.cleanUnlockPoints }
        return nil
    }

    public var progressToNext: Double {
        if !isMinimalUnlocked { return min(1, Double(points) / Double(Self.minimalUnlockPoints)) }
        if !isCleanUnlocked {
            let span = Double(Self.cleanUnlockPoints - Self.minimalUnlockPoints)
            return min(1, max(0, Double(points - Self.minimalUnlockPoints) / span))
        }
        return 1
    }

    /// The mode actually rendered: a locked selection falls back to the best unlocked tier.
    public func effectiveMode(for selected: AyahCardWatermarkMode) -> AyahCardWatermarkMode {
        switch selected {
        case .fullBadge: .fullBadge
        case .minimalText: isMinimalUnlocked ? .minimalText : .fullBadge
        case .none: isCleanUnlocked ? .none : (isMinimalUnlocked ? .minimalText : .fullBadge)
        }
    }

    public static func formatDurationCompact(_ seconds: Int) -> String {
        let safe = max(0, seconds)
        let hours = safe / 3600, minutes = (safe % 3600) / 60
        if hours > 0, minutes > 0 { return "\(hours)h \(minutes)m" }
        if hours > 0 { return "\(hours)h" }
        if minutes > 0 { return "\(minutes)m" }
        return "\(safe)s"
    }

    // MARK: Tracking

    /// Starts counting. Safe to call more than once.
    public func start() {
        guard !started else { return }
        started = true
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: Self.audioStateNotification, object: nil, queue: .main) { [weak self] note in
            let playing = note.userInfo?["playing"] as? Bool ?? false
            let source = note.userInfo?["source"] as? String ?? "audio"
            MainActor.assumeIsolated { self?.setAudioPlaying(source: source, playing: playing) }
        })
        observers.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.installInteractionRecognizers()
                self?.recordInteraction()
            }
        })
        observers.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.flush() }
        })
        installInteractionRecognizers()
        recordInteraction()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func recordInteraction() {
        lastInteraction = Date()
    }

    public func setAudioPlaying(source: String, playing: Bool) {
        if playing { activeAudioSources.insert(source) } else { activeAudioSources.remove(source) }
    }

    private func tick() {
        let foregroundActive = UIApplication.shared.applicationState == .active
            && lastInteraction.map { Date().timeIntervalSince($0) <= Self.idleTimeout } == true
        guard !activeAudioSources.isEmpty || foregroundActive else { return }
        recordJournalSecond(now: Date())
        add(isFridayMultiplierActive ? 2 : 1)
    }

    private func add(_ increment: Int) {
        points += increment
        unflushedTicks += 1
        if unflushedTicks >= Self.flushCadence { flush() }
        refreshCelebration()
    }

    private func flush() {
        unflushedTicks = 0
        defaults.set(points, forKey: Keys.points)
        persistJournal()
    }

    // MARK: Journal

    public var todaySeconds: Int { journalDailySeconds[Self.dateKey(Date())] ?? 0 }
    public var activeDays: Int { journalDailySeconds.values.filter { $0 > 0 }.count }
    public var isTodayGoalMet: Bool { todaySeconds >= max(1, dailyGoalMinutes) * 60 }
    public var todayGoalProgress: Double { min(1, Double(todaySeconds) / Double(max(1, dailyGoalMinutes) * 60)) }

    /// Oldest first, today last.
    public var last7Days: [JournalDay] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return (0 ..< 7).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let key = Self.dateKey(date)
            return JournalDay(dateKey: key, date: date, seconds: journalDailySeconds[key] ?? 0)
        }
    }

    public func setDailyGoalMinutes(_ minutes: Int) {
        dailyGoalMinutes = min(max(minutes, 1), 180)
        defaults.set(dailyGoalMinutes, forKey: Keys.journalGoal)
    }

    /// Clears the private journal; milestone points and unlocked tiers are kept (as on Android).
    public func clearReadingJournal() {
        journalDailySeconds = [:]
        journalTotalSeconds = 0
        journalFridaySeconds = 0
        defaults.removeObject(forKey: Keys.journalTotal)
        defaults.removeObject(forKey: Keys.journalFriday)
        defaults.removeObject(forKey: Keys.journalDailyLog)
    }

    /// One-time import of a journal an app kept before it moved here. Days are merged by taking the
    /// larger value, so importing twice never double counts.
    public func importLegacyJournal(daily: [String: Int], total: Int, friday: Int, goalMinutes: Int?) {
        for (key, seconds) in daily where seconds > 0 {
            journalDailySeconds[key] = max(journalDailySeconds[key] ?? 0, seconds)
        }
        pruneJournal()
        journalTotalSeconds = max(journalTotalSeconds, total, journalDailySeconds.values.reduce(0, +))
        journalFridaySeconds = max(journalFridaySeconds, friday)
        if let goalMinutes { setDailyGoalMinutes(goalMinutes) }
        persistJournal()
    }

    public nonisolated static func dateKey(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private func recordJournalSecond(now: Date) {
        journalDailySeconds[Self.dateKey(now), default: 0] += 1
        journalTotalSeconds += 1
        // Real Fridays only: the debug "Jumu'ah 2x" chip changes points, not the journal.
        if Calendar.current.component(.weekday, from: now) == 6 { journalFridaySeconds += 1 }
        pruneJournal()
    }

    private func pruneJournal() {
        guard journalDailySeconds.count > Self.maxRetainedJournalDays else { return }
        let drop = journalDailySeconds.keys.sorted().prefix(journalDailySeconds.count - Self.maxRetainedJournalDays)
        for key in drop { journalDailySeconds[key] = nil }
    }

    private func loadJournal() {
        // Same "yyyy-MM-dd:seconds,..." format as Android's journal_daily_log.
        var daily: [String: Int] = [:]
        for token in (defaults.string(forKey: Keys.journalDailyLog) ?? "").split(separator: ",") {
            let parts = token.split(separator: ":")
            guard parts.count == 2, parts[0].count == 10, let seconds = Int(parts[1]), seconds > 0 else { continue }
            daily[String(parts[0])] = seconds
        }
        journalDailySeconds = daily
        pruneJournal()
        journalTotalSeconds = max(defaults.integer(forKey: Keys.journalTotal), daily.values.reduce(0, +))
        journalFridaySeconds = max(0, defaults.integer(forKey: Keys.journalFriday))
        let goal = defaults.object(forKey: Keys.journalGoal) as? Int ?? Self.defaultDailyGoalMinutes
        dailyGoalMinutes = min(max(goal, 1), 180)
    }

    private func persistJournal() {
        let log = journalDailySeconds.filter { $0.value > 0 }.sorted { $0.key < $1.key }
            .map { "\($0.key):\($0.value)" }.joined(separator: ",")
        defaults.set(log, forKey: Keys.journalDailyLog)
        defaults.set(journalTotalSeconds, forKey: Keys.journalTotal)
        defaults.set(journalFridaySeconds, forKey: Keys.journalFriday)
    }

    private func refreshCelebration() {
        if isCleanUnlocked, !defaults.bool(forKey: Keys.cleanNotified) {
            pendingCelebration = AyahCardWatermarkMode.none
        } else if isMinimalUnlocked, !defaults.bool(forKey: Keys.minimalNotified) {
            pendingCelebration = .minimalText
        } else if pendingCelebration != nil {
            pendingCelebration = nil
        }
    }

    public func consumeCelebration() {
        if isMinimalUnlocked { defaults.set(true, forKey: Keys.minimalNotified) }
        if isCleanUnlocked { defaults.set(true, forKey: Keys.cleanNotified) }
        pendingCelebration = nil
    }

    /// Touches anywhere in the app's windows count as activity, without affecting other gestures.
    private func installInteractionRecognizers() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows where !(window.gestureRecognizers ?? []).contains(where: { $0 is InteractionRecognizer }) {
                window.addGestureRecognizer(InteractionRecognizer { [weak self] in self?.recordInteraction() })
            }
        }
    }

    // MARK: Debug (Android debug chips)

    public func addDebugBonus(_ seconds: Int) {
        points += seconds
        flush()
        refreshCelebration()
    }

    public func toggleDebugFriday() {
        isDebugFridayForced.toggle()
        defaults.set(isDebugFridayForced, forKey: Keys.debugFriday)
    }

    public func resetDebugProgress() {
        points = 0
        isDebugFridayForced = false
        defaults.set(false, forKey: Keys.debugFriday)
        defaults.set(false, forKey: Keys.minimalNotified)
        defaults.set(false, forKey: Keys.cleanNotified)
        flush()
        refreshCelebration()
    }
}

/// Observes touches and immediately fails, so it never interferes with real gestures.
private final class InteractionRecognizer: UIGestureRecognizer {
    private let onTouch: () -> Void

    init(onTouch: @escaping () -> Void) {
        self.onTouch = onTouch
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        onTouch()
        state = .failed
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}
