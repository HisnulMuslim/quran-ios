//
//  PrayerTimeCalculator.swift
//  SalahTimes
//

import Foundation

enum PrayerSlot: String, CaseIterable, Identifiable, Codable, Hashable {
    case fajr
    case sunrise
    case dhuhr
    case asr
    case maghrib
    case isha

    var id: String { rawValue }

    var index: Int {
        switch self {
        case .fajr: 0
        case .sunrise: 1
        case .dhuhr: 2
        case .asr: 3
        case .maghrib: 4
        case .isha: 5
        }
    }

    var isObligatory: Bool {
        self != .sunrise
    }

    var defaultIqamaMinutes: Int {
        switch self {
        case .fajr, .dhuhr, .asr, .isha: 20
        case .maghrib: 10
        case .sunrise: 0
        }
    }

    var localizationKey: String {
        "prayer_\(rawValue)"
    }

    static var obligatorySlots: [PrayerSlot] {
        allCases.filter(\.isObligatory)
    }
}

enum PrayerCalcMethod: String, CaseIterable, Identifiable, Codable {
    case ummAlQura = "umm_al_qura"
    case mwl
    case karachi
    case isna
    case egyptian
    case singapore
    case turkey
    case dubai
    case kuwait
    case qatar

    var id: String { rawValue }

    var displayNameEn: String {
        switch self {
        case .ummAlQura: "Umm Al-Qura Calendar"
        case .mwl: "Muslim World League"
        case .karachi: "University of Islamic Sciences, Karachi"
        case .isna: "ISNA (North America)"
        case .egyptian: "Egyptian General Authority"
        case .singapore: "MUIS / JAKIM (SE Asia)"
        case .turkey: "Diyanet (Turkey)"
        case .dubai: "Dubai (UAE)"
        case .kuwait: "Kuwait"
        case .qatar: "Qatar"
        }
    }

    var displayNameAr: String {
        switch self {
        case .ummAlQura: "تقويم أم القرى"
        case .mwl: "رابطة العالم الإسلامي"
        case .karachi: "جامعة العلوم الإسلامية بكراتشي"
        case .isna: "الجمعية الإسلامية لأمريكا الشمالية"
        case .egyptian: "الهيئة المصرية العامة للمساحة"
        case .singapore: "سنغافورة وماليزيا"
        case .turkey: "رئاسة الشؤون الدينية التركية"
        case .dubai: "دبي (الإمارات)"
        case .kuwait: "الكويت"
        case .qatar: "قطر"
        }
    }

    func displayName(locale: Locale = .current) -> String {
        locale.language.languageCode?.identifier == "ar" ? displayNameAr : displayNameEn
    }

    var fajrAngle: Double {
        switch self {
        case .ummAlQura: 18.5
        case .mwl, .karachi, .turkey, .kuwait, .qatar: 18.0
        case .isna: 15.0
        case .egyptian: 19.5
        case .singapore: 20.0
        case .dubai: 18.2
        }
    }

    var ishaAngle: Double? {
        switch self {
        case .ummAlQura, .qatar: nil
        case .mwl, .turkey: 17.0
        case .karachi, .singapore: 18.0
        case .isna: 15.0
        case .egyptian, .kuwait: 17.5
        case .dubai: 18.2
        }
    }

    var ishaIntervalMinutes: Int? {
        (self == .ummAlQura || self == .qatar) ? 90 : nil
    }
}

enum AsrMadhab: String, CaseIterable, Identifiable, Codable {
    case shafi
    case hanafi

    var id: String { rawValue }

    var shadowFactor: Double {
        self == .shafi ? 1.0 : 2.0
    }
}

struct PrayerCityPreset: Identifiable, Hashable, Codable {
    let id: String
    let nameEn: String
    let nameAr: String
    let countryEn: String
    let countryAr: String
    let latitude: Double
    let longitude: Double
    let timeZoneId: String
    let defaultMethod: PrayerCalcMethod
    var defaultMadhab: AsrMadhab = .shafi

    func displayName(locale: Locale = .current) -> String {
        locale.language.languageCode?.identifier == "ar" ? nameAr : nameEn
    }

    func displayCountry(locale: Locale = .current) -> String {
        locale.language.languageCode?.identifier == "ar" ? countryAr : countryEn
    }
}

struct DailyPrayerSchedule: Equatable {
    let fajrMinutes: Int
    let sunriseMinutes: Int
    let dhuhrMinutes: Int
    let asrMinutes: Int
    let maghribMinutes: Int
    let ishaMinutes: Int

    func minutes(for slot: PrayerSlot) -> Int {
        switch slot {
        case .fajr: fajrMinutes
        case .sunrise: sunriseMinutes
        case .dhuhr: dhuhrMinutes
        case .asr: asrMinutes
        case .maghrib: maghribMinutes
        case .isha: ishaMinutes
        }
    }
}

struct PrayerRowCountdown: Identifiable, Equatable {
    let slot: PrayerSlot
    let minutesOfDay: Int
    let minutesUntil: Int
    let isNext: Bool

    var id: PrayerSlot { slot }
}

enum PrayerTimeCalculator {

    static let cityPresets: [PrayerCityPreset] = [
        // Saudi Arabia & Gulf
        PrayerCityPreset(id: "riyadh", nameEn: "Riyadh", nameAr: "الرياض", countryEn: "Saudi Arabia", countryAr: "السعودية", latitude: 24.7136, longitude: 46.6753, timeZoneId: "Asia/Riyadh", defaultMethod: .ummAlQura),
        PrayerCityPreset(id: "makkah", nameEn: "Makkah", nameAr: "مكة المكرمة", countryEn: "Saudi Arabia", countryAr: "السعودية", latitude: 21.3891, longitude: 39.8579, timeZoneId: "Asia/Riyadh", defaultMethod: .ummAlQura),
        PrayerCityPreset(id: "madinah", nameEn: "Madinah", nameAr: "المدينة المنورة", countryEn: "Saudi Arabia", countryAr: "السعودية", latitude: 24.5247, longitude: 39.5692, timeZoneId: "Asia/Riyadh", defaultMethod: .ummAlQura),
        PrayerCityPreset(id: "jeddah", nameEn: "Jeddah", nameAr: "جدة", countryEn: "Saudi Arabia", countryAr: "السعودية", latitude: 21.4858, longitude: 39.1925, timeZoneId: "Asia/Riyadh", defaultMethod: .ummAlQura),
        PrayerCityPreset(id: "dammam", nameEn: "Dammam", nameAr: "الدمام", countryEn: "Saudi Arabia", countryAr: "السعودية", latitude: 26.4207, longitude: 50.0888, timeZoneId: "Asia/Riyadh", defaultMethod: .ummAlQura),
        PrayerCityPreset(id: "abha", nameEn: "Abha", nameAr: "أبها", countryEn: "Saudi Arabia", countryAr: "السعودية", latitude: 18.2164, longitude: 42.5053, timeZoneId: "Asia/Riyadh", defaultMethod: .ummAlQura),
        PrayerCityPreset(id: "dubai", nameEn: "Dubai", nameAr: "دبي", countryEn: "UAE", countryAr: "الإمارات", latitude: 25.2048, longitude: 55.2708, timeZoneId: "Asia/Dubai", defaultMethod: .dubai),
        PrayerCityPreset(id: "abudhabi", nameEn: "Abu Dhabi", nameAr: "أبو ظبي", countryEn: "UAE", countryAr: "الإمارات", latitude: 24.4539, longitude: 54.3773, timeZoneId: "Asia/Dubai", defaultMethod: .dubai),
        PrayerCityPreset(id: "doha", nameEn: "Doha", nameAr: "الدوحة", countryEn: "Qatar", countryAr: "قطر", latitude: 25.2854, longitude: 51.5310, timeZoneId: "Asia/Qatar", defaultMethod: .qatar),
        PrayerCityPreset(id: "kuwait", nameEn: "Kuwait City", nameAr: "الكويت", countryEn: "Kuwait", countryAr: "الكويت", latitude: 29.3759, longitude: 47.9774, timeZoneId: "Asia/Kuwait", defaultMethod: .kuwait),
        PrayerCityPreset(id: "muscat", nameEn: "Muscat", nameAr: "مسقط", countryEn: "Oman", countryAr: "عمان", latitude: 23.5880, longitude: 58.3829, timeZoneId: "Asia/Muscat", defaultMethod: .ummAlQura),
        PrayerCityPreset(id: "manama", nameEn: "Manama", nameAr: "المنامة", countryEn: "Bahrain", countryAr: "البحرين", latitude: 26.2285, longitude: 50.5860, timeZoneId: "Asia/Bahrain", defaultMethod: .ummAlQura),
        // South Asia
        PrayerCityPreset(id: "bengaluru", nameEn: "Bengaluru", nameAr: "بنغالور", countryEn: "India", countryAr: "الهند", latitude: 12.9716, longitude: 77.5946, timeZoneId: "Asia/Kolkata", defaultMethod: .karachi),
        PrayerCityPreset(id: "mangaluru", nameEn: "Mangaluru", nameAr: "مانغالور", countryEn: "India", countryAr: "الهند", latitude: 12.9141, longitude: 74.8560, timeZoneId: "Asia/Kolkata", defaultMethod: .karachi),
        PrayerCityPreset(id: "hyderabad", nameEn: "Hyderabad", nameAr: "حيدر آباد", countryEn: "India", countryAr: "الهند", latitude: 17.3850, longitude: 78.4867, timeZoneId: "Asia/Kolkata", defaultMethod: .karachi),
        PrayerCityPreset(id: "mumbai", nameEn: "Mumbai", nameAr: "مومباي", countryEn: "India", countryAr: "الهند", latitude: 19.0760, longitude: 72.8777, timeZoneId: "Asia/Kolkata", defaultMethod: .karachi),
        PrayerCityPreset(id: "delhi", nameEn: "New Delhi", nameAr: "نيودلهي", countryEn: "India", countryAr: "الهند", latitude: 28.6139, longitude: 77.2090, timeZoneId: "Asia/Kolkata", defaultMethod: .karachi, defaultMadhab: .hanafi),
        PrayerCityPreset(id: "lucknow", nameEn: "Lucknow", nameAr: "لكناو", countryEn: "India", countryAr: "الهند", latitude: 26.8467, longitude: 80.9462, timeZoneId: "Asia/Kolkata", defaultMethod: .karachi, defaultMadhab: .hanafi),
        PrayerCityPreset(id: "chennai", nameEn: "Chennai", nameAr: "تشيناي", countryEn: "India", countryAr: "الهند", latitude: 13.0827, longitude: 80.2707, timeZoneId: "Asia/Kolkata", defaultMethod: .karachi),
        PrayerCityPreset(id: "kochi", nameEn: "Kochi", nameAr: "كوتشي", countryEn: "India", countryAr: "الهند", latitude: 9.9312, longitude: 76.2673, timeZoneId: "Asia/Kolkata", defaultMethod: .karachi),
        PrayerCityPreset(id: "kolkata", nameEn: "Kolkata", nameAr: "كولكاتا", countryEn: "India", countryAr: "الهند", latitude: 22.5726, longitude: 88.3639, timeZoneId: "Asia/Kolkata", defaultMethod: .karachi, defaultMadhab: .hanafi),
        PrayerCityPreset(id: "karachi", nameEn: "Karachi", nameAr: "كراتشي", countryEn: "Pakistan", countryAr: "باكستان", latitude: 24.8607, longitude: 67.0011, timeZoneId: "Asia/Karachi", defaultMethod: .karachi, defaultMadhab: .hanafi),
        PrayerCityPreset(id: "lahore", nameEn: "Lahore", nameAr: "لاهور", countryEn: "Pakistan", countryAr: "باكستان", latitude: 31.5204, longitude: 74.3587, timeZoneId: "Asia/Karachi", defaultMethod: .karachi, defaultMadhab: .hanafi),
        PrayerCityPreset(id: "islamabad", nameEn: "Islamabad", nameAr: "إسلام آباد", countryEn: "Pakistan", countryAr: "باكستان", latitude: 33.6844, longitude: 73.0479, timeZoneId: "Asia/Karachi", defaultMethod: .karachi, defaultMadhab: .hanafi),
        PrayerCityPreset(id: "dhaka", nameEn: "Dhaka", nameAr: "دكا", countryEn: "Bangladesh", countryAr: "بنغلاديش", latitude: 23.8103, longitude: 90.4125, timeZoneId: "Asia/Dhaka", defaultMethod: .karachi, defaultMadhab: .hanafi),
        // Southeast Asia
        PrayerCityPreset(id: "singapore", nameEn: "Singapore", nameAr: "سنغافورة", countryEn: "Singapore", countryAr: "سنغافورة", latitude: 1.3521, longitude: 103.8198, timeZoneId: "Asia/Singapore", defaultMethod: .singapore),
        PrayerCityPreset(id: "kualalumpur", nameEn: "Kuala Lumpur", nameAr: "كوالالمبور", countryEn: "Malaysia", countryAr: "ماليزيا", latitude: 3.1390, longitude: 101.6869, timeZoneId: "Asia/Kuala_Lumpur", defaultMethod: .singapore),
        PrayerCityPreset(id: "jakarta", nameEn: "Jakarta", nameAr: "جاكرتا", countryEn: "Indonesia", countryAr: "إندونيسيا", latitude: -6.2088, longitude: 106.8456, timeZoneId: "Asia/Jakarta", defaultMethod: .singapore),
        PrayerCityPreset(id: "surabaya", nameEn: "Surabaya", nameAr: "سورابايا", countryEn: "Indonesia", countryAr: "إندونيسيا", latitude: -7.2575, longitude: 112.7521, timeZoneId: "Asia/Jakarta", defaultMethod: .singapore),
        PrayerCityPreset(id: "brunei", nameEn: "Bandar Seri Begawan", nameAr: "بندر سري بكاوان", countryEn: "Brunei", countryAr: "بروناي", latitude: 4.9031, longitude: 114.9398, timeZoneId: "Asia/Brunei", defaultMethod: .singapore),
        // Levant, North Africa & Turkey
        PrayerCityPreset(id: "istanbul", nameEn: "Istanbul", nameAr: "إسطنبول", countryEn: "Turkey", countryAr: "تركيا", latitude: 41.0082, longitude: 28.9784, timeZoneId: "Europe/Istanbul", defaultMethod: .turkey),
        PrayerCityPreset(id: "ankara", nameEn: "Ankara", nameAr: "أنقرة", countryEn: "Turkey", countryAr: "تركيا", latitude: 39.9334, longitude: 32.8597, timeZoneId: "Europe/Istanbul", defaultMethod: .turkey),
        PrayerCityPreset(id: "cairo", nameEn: "Cairo", nameAr: "القاهرة", countryEn: "Egypt", countryAr: "مصر", latitude: 30.0444, longitude: 31.2357, timeZoneId: "Africa/Cairo", defaultMethod: .egyptian),
        PrayerCityPreset(id: "alexandria", nameEn: "Alexandria", nameAr: "الإسكندرية", countryEn: "Egypt", countryAr: "مصر", latitude: 31.2001, longitude: 29.9187, timeZoneId: "Africa/Cairo", defaultMethod: .egyptian),
        PrayerCityPreset(id: "amman", nameEn: "Amman", nameAr: "عمّان", countryEn: "Jordan", countryAr: "الأردن", latitude: 31.9454, longitude: 35.9284, timeZoneId: "Asia/Amman", defaultMethod: .mwl),
        PrayerCityPreset(id: "jerusalem", nameEn: "Al-Quds", nameAr: "القدس", countryEn: "Palestine", countryAr: "فلسطين", latitude: 31.7683, longitude: 35.2137, timeZoneId: "Asia/Jerusalem", defaultMethod: .mwl),
        PrayerCityPreset(id: "casablanca", nameEn: "Casablanca", nameAr: "الدار البيضاء", countryEn: "Morocco", countryAr: "المغرب", latitude: 33.5731, longitude: -7.5898, timeZoneId: "Africa/Casablanca", defaultMethod: .mwl),
        PrayerCityPreset(id: "tunis", nameEn: "Tunis", nameAr: "تونس", countryEn: "Tunisia", countryAr: "تونس", latitude: 36.8065, longitude: 10.1815, timeZoneId: "Africa/Tunis", defaultMethod: .mwl),
        PrayerCityPreset(id: "algiers", nameEn: "Algiers", nameAr: "الجزائر", countryEn: "Algeria", countryAr: "الجزائر", latitude: 36.7538, longitude: 3.0588, timeZoneId: "Africa/Algiers", defaultMethod: .mwl),
        // Europe
        PrayerCityPreset(id: "london", nameEn: "London", nameAr: "لندن", countryEn: "UK", countryAr: "المملكة المتحدة", latitude: 51.5074, longitude: -0.1278, timeZoneId: "Europe/London", defaultMethod: .mwl),
        PrayerCityPreset(id: "birmingham", nameEn: "Birmingham", nameAr: "برمنغهام", countryEn: "UK", countryAr: "المملكة المتحدة", latitude: 52.4862, longitude: -1.8904, timeZoneId: "Europe/London", defaultMethod: .mwl),
        PrayerCityPreset(id: "paris", nameEn: "Paris", nameAr: "باريس", countryEn: "France", countryAr: "فرنسا", latitude: 48.8566, longitude: 2.3522, timeZoneId: "Europe/Paris", defaultMethod: .mwl),
        PrayerCityPreset(id: "berlin", nameEn: "Berlin", nameAr: "برلين", countryEn: "Germany", countryAr: "ألمانيا", latitude: 52.5200, longitude: 13.4050, timeZoneId: "Europe/Berlin", defaultMethod: .mwl),
        PrayerCityPreset(id: "amsterdam", nameEn: "Amsterdam", nameAr: "أمستردام", countryEn: "Netherlands", countryAr: "هولندا", latitude: 52.3676, longitude: 4.9041, timeZoneId: "Europe/Amsterdam", defaultMethod: .mwl),
        PrayerCityPreset(id: "stockholm", nameEn: "Stockholm", nameAr: "ستوكهولم", countryEn: "Sweden", countryAr: "السويد", latitude: 59.3293, longitude: 18.0686, timeZoneId: "Europe/Stockholm", defaultMethod: .mwl),
        // Americas & Oceania
        PrayerCityPreset(id: "newyork", nameEn: "New York", nameAr: "نيويورك", countryEn: "USA", countryAr: "الولايات المتحدة", latitude: 40.7128, longitude: -74.0060, timeZoneId: "America/New_York", defaultMethod: .isna),
        PrayerCityPreset(id: "chicago", nameEn: "Chicago", nameAr: "شيكاغو", countryEn: "USA", countryAr: "الولايات المتحدة", latitude: 41.8781, longitude: -87.6298, timeZoneId: "America/Chicago", defaultMethod: .isna),
        PrayerCityPreset(id: "houston", nameEn: "Houston", nameAr: "هيوستن", countryEn: "USA", countryAr: "الولايات المتحدة", latitude: 29.7604, longitude: -95.3698, timeZoneId: "America/Chicago", defaultMethod: .isna),
        PrayerCityPreset(id: "losangeles", nameEn: "Los Angeles", nameAr: "لوس أنجلوس", countryEn: "USA", countryAr: "الولايات المتحدة", latitude: 34.0522, longitude: -118.2437, timeZoneId: "America/Los_Angeles", defaultMethod: .isna),
        PrayerCityPreset(id: "toronto", nameEn: "Toronto", nameAr: "تورنتو", countryEn: "Canada", countryAr: "كندا", latitude: 43.6532, longitude: -79.3832, timeZoneId: "America/Toronto", defaultMethod: .isna),
        PrayerCityPreset(id: "sydney", nameEn: "Sydney", nameAr: "سيدني", countryEn: "Australia", countryAr: "أستراليا", latitude: -33.8688, longitude: 151.2093, timeZoneId: "Australia/Sydney", defaultMethod: .mwl),
        PrayerCityPreset(id: "melbourne", nameEn: "Melbourne", nameAr: "ملبورن", countryEn: "Australia", countryAr: "أستراليا", latitude: -37.8136, longitude: 144.9631, timeZoneId: "Australia/Melbourne", defaultMethod: .mwl),
        // Africa
        PrayerCityPreset(id: "lagos", nameEn: "Lagos", nameAr: "لاغوس", countryEn: "Nigeria", countryAr: "نيجيريا", latitude: 6.5244, longitude: 3.3792, timeZoneId: "Africa/Lagos", defaultMethod: .egyptian),
        PrayerCityPreset(id: "capetown", nameEn: "Cape Town", nameAr: "كيب تاون", countryEn: "South Africa", countryAr: "جنوب أفريقيا", latitude: -33.9249, longitude: 18.4241, timeZoneId: "Africa/Johannesburg", defaultMethod: .mwl),
        PrayerCityPreset(id: "nairobi", nameEn: "Nairobi", nameAr: "نيروبي", countryEn: "Kenya", countryAr: "كينيا", latitude: -1.2921, longitude: 36.8219, timeZoneId: "Africa/Nairobi", defaultMethod: .egyptian)
    ]

    static func findPresetByTimeZone(_ tzId: String) -> PrayerCityPreset {
        if let exact = cityPresets.first(where: { $0.timeZoneId.caseInsensitiveCompare(tzId) == .orderedSame }) {
            return exact
        }
        let lower = tzId.lowercased()
        if lower.hasPrefix("america/") { return cityPresets.first { $0.id == "newyork" }! }
        if lower.hasPrefix("europe/london") { return cityPresets.first { $0.id == "london" }! }
        if lower.hasPrefix("europe/") { return cityPresets.first { $0.id == "paris" }! }
        if lower.hasPrefix("australia/") { return cityPresets.first { $0.id == "sydney" }! }
        if lower.contains("kolkata") { return cityPresets.first { $0.id == "bengaluru" }! }
        if lower.contains("karachi") { return cityPresets.first { $0.id == "karachi" }! }
        if lower.contains("dhaka") { return cityPresets.first { $0.id == "dhaka" }! }
        if lower.contains("singapore") { return cityPresets.first { $0.id == "singapore" }! }
        if lower.contains("jakarta") { return cityPresets.first { $0.id == "jakarta" }! }
        if lower.contains("kuala_lumpur") { return cityPresets.first { $0.id == "kualalumpur" }! }
        return cityPresets.first { $0.id == "riyadh" }!
    }

    static func suggestCalcMethod(latitude: Double, longitude: Double, timeZoneId: String) -> PrayerCalcMethod {
        let lower = timeZoneId.lowercased()
        if lower.contains("dubai") { return .dubai }
        if lower.contains("kuwait") { return .kuwait }
        if lower.contains("qatar") { return .qatar }
        if lower.contains("istanbul") { return .turkey }
        if lower.contains("cairo") { return .egyptian }
        if lower.hasPrefix("america/") { return .isna }
        if lower.contains("riyadh") || ((16.0 ... 32.5).contains(latitude) && (34.0 ... 56.0).contains(longitude)) {
            return .ummAlQura
        }
        if (5.0 ... 37.0).contains(latitude) && (60.0 ... 95.0).contains(longitude) {
            return .karachi
        }
        if (-11.0 ... 10.0).contains(latitude) && (95.0 ... 141.0).contains(longitude) {
            return .singapore
        }
        return .mwl
    }

    static func formatMinutes(_ minutesOfDay: Int, is24Hour: Bool = false) -> String {
        let wrapped = ((minutesOfDay % 1440) + 1440) % 1440
        let hour24 = wrapped / 60
        let minute = wrapped % 60
        if is24Hour {
            return String(format: "%02d:%02d", hour24, minute)
        }
        let amPm = hour24 < 12 ? "AM" : "PM"
        let h12 = hour24 % 12
        let hour12 = h12 == 0 ? 12 : h12
        return String(format: "%02d:%02d %@", hour12, minute, amPm)
    }

    static func calculateForDate(
        year: Int,
        month1Based: Int,
        dayOfMonth: Int,
        latitude: Double,
        longitude: Double,
        timeZone: TimeZone,
        method: PrayerCalcMethod,
        madhab: AsrMadhab
    ) -> DailyPrayerSchedule {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let noonDate = cal.date(from: DateComponents(year: year, month: month1Based, day: dayOfMonth, hour: 12)) ?? Date()
        let offsetHours = Double(timeZone.secondsFromGMT(for: noonDate)) / 3600.0
        return calculateDailySchedule(
            year: year,
            month1Based: month1Based,
            dayOfMonth: dayOfMonth,
            latitude: latitude,
            longitude: longitude,
            timeZoneOffsetHours: offsetHours,
            method: method,
            madhab: madhab
        )
    }

    static func buildRowCountdowns(
        today: DailyPrayerSchedule,
        tomorrow: DailyPrayerSchedule,
        nowMinutesOfDay: Int
    ) -> [PrayerRowCountdown] {
        let diffs: [(PrayerSlot, Int)] = PrayerSlot.allCases.map { slot in
            let todayMin = today.minutes(for: slot)
            let diff = todayMin > nowMinutesOfDay
                ? (todayMin - nowMinutesOfDay)
                : ((1440 - nowMinutesOfDay) + tomorrow.minutes(for: slot))
            return (slot, diff)
        }
        let nextSlot = diffs.min(by: { $0.1 < $1.1 })?.0 ?? .fajr
        return diffs.map { slot, diff in
            PrayerRowCountdown(
                slot: slot,
                minutesOfDay: today.minutes(for: slot),
                minutesUntil: diff,
                isNext: slot == nextSlot
            )
        }
    }

    static func calculateDailySchedule(
        year: Int,
        month1Based: Int,
        dayOfMonth: Int,
        latitude: Double,
        longitude: Double,
        timeZoneOffsetHours: Double,
        method: PrayerCalcMethod,
        madhab: AsrMadhab
    ) -> DailyPrayerSchedule {
        var y = year
        var m = month1Based
        if m <= 2 {
            y -= 1
            m += 12
        }
        let a = floor(Double(y) / 100.0)
        let b = 2.0 - a + floor(a / 4.0)
        let jd0 = floor(365.25 * Double(y + 4716)) + floor(30.6001 * Double(m + 1)) + Double(dayOfMonth) + b - 1524.5
        let jd = jd0 + 0.5 - timeZoneOffsetHours / 24.0
        let d = jd - 2451545.0

        let g = fixAngle(357.529 + 0.98560028 * d)
        let q = fixAngle(280.459 + 0.98564736 * d)
        let eclipticLon = fixAngle(q + 1.915 * sinDeg(g) + 0.020 * sinDeg(2.0 * g))
        let obliquity = 23.439 - 0.00000036 * d
        let raHours = fixHours(atan2Deg(cosDeg(obliquity) * sinDeg(eclipticLon), cosDeg(eclipticLon)) / 15.0)
        let decl = asinDeg(sinDeg(obliquity) * sinDeg(eclipticLon))
        let eqtHours = fixHourSigned(q / 15.0 - raHours)

        let clampedLat = min(max(latitude, -65.0), 65.0)
        let transit = 12.0 + timeZoneOffsetHours - longitude / 15.0 - eqtHours

        let sunHorizonT = hourAngleForSunDepression(clampedLat, decl, 0.8333) ?? 6.0
        let sunriseHours = transit - sunHorizonT
        let sunsetHours = transit + sunHorizonT
        let maghribHours = sunsetHours
        let nightDuration = (sunriseHours + 24.0) - sunsetHours

        let fajrT = hourAngleForSunDepression(clampedLat, decl, method.fajrAngle)
        let fajrHours = fajrT.map { transit - $0 } ?? (sunriseHours - nightDuration / 7.0)

        let asrElevation = atanDeg(
            1.0 / (madhab.shadowFactor + tan(abs(clampedLat - decl) * .pi / 180.0))
        )
        let asrT = hourAngleForSunAltitude(clampedLat, decl, asrElevation) ?? 3.5
        let asrHours = transit + asrT

        let ishaHours: Double
        if let interval = method.ishaIntervalMinutes {
            ishaHours = maghribHours + Double(interval) / 60.0
        } else if let ishaAngle = method.ishaAngle {
            let ishaT = hourAngleForSunDepression(clampedLat, decl, ishaAngle)
            ishaHours = ishaT.map { transit + $0 } ?? (sunsetHours + nightDuration / 7.0)
        } else {
            ishaHours = maghribHours + 1.5
        }

        let fajrMin = toClampedMinute(fajrHours)
        let sunriseMin = max(toClampedMinute(sunriseHours), fajrMin + 10)
        let dhuhrMin = max(toClampedMinute(transit), sunriseMin + 10)
        let asrMin = max(toClampedMinute(asrHours), dhuhrMin + 10)
        let maghribMin = max(toClampedMinute(maghribHours), asrMin + 10)
        let ishaMin = max(toClampedMinute(ishaHours), maghribMin + 15)

        return DailyPrayerSchedule(
            fajrMinutes: fajrMin,
            sunriseMinutes: sunriseMin,
            dhuhrMinutes: dhuhrMin,
            asrMinutes: asrMin,
            maghribMinutes: maghribMin,
            ishaMinutes: ishaMin
        )
    }

    private static func hourAngleForSunDepression(_ latDeg: Double, _ declDeg: Double, _ depressionDeg: Double) -> Double? {
        hourAngleForSunAltitude(latDeg, declDeg, -depressionDeg)
    }

    private static func hourAngleForSunAltitude(_ latDeg: Double, _ declDeg: Double, _ altitudeDeg: Double) -> Double? {
        let denom = cosDeg(latDeg) * cosDeg(declDeg)
        guard abs(denom) >= 1e-9 else { return nil }
        let cosH = (sinDeg(altitudeDeg) - sinDeg(latDeg) * sinDeg(declDeg)) / denom
        guard (-1.0 ... 1.0).contains(cosH) else { return nil }
        return acos(cosH) * 180.0 / .pi / 15.0
    }

    private static func toClampedMinute(_ hours: Double) -> Int {
        let mins = Int((hours * 60.0).rounded())
        return ((mins % 1440) + 1440) % 1440
    }

    private static func fixAngle(_ deg: Double) -> Double {
        let r = deg.truncatingRemainder(dividingBy: 360.0)
        return r < 0 ? r + 360.0 : r
    }

    private static func fixHours(_ hours: Double) -> Double {
        let r = hours.truncatingRemainder(dividingBy: 24.0)
        return r < 0 ? r + 24.0 : r
    }

    private static func fixHourSigned(_ hours: Double) -> Double {
        var r = hours.truncatingRemainder(dividingBy: 24.0)
        if r > 12.0 { r -= 24.0 }
        if r < -12.0 { r += 24.0 }
        return r
    }

    private static func sinDeg(_ deg: Double) -> Double { sin(deg * .pi / 180.0) }
    private static func cosDeg(_ deg: Double) -> Double { cos(deg * .pi / 180.0) }
    private static func asinDeg(_ x: Double) -> Double { asin(min(max(x, -1.0), 1.0)) * 180.0 / .pi }
    private static func atanDeg(_ x: Double) -> Double { atan(x) * 180.0 / .pi }
    private static func atan2Deg(_ y: Double, _ x: Double) -> Double { atan2(y, x) * 180.0 / .pi }
}
