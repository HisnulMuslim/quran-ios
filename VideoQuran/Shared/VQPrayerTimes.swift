//
//  VQPrayerTimes.swift
//  VideoQuran
//
//  Port of ReelsPrayerTimeCalculator: offline solar prayer times for post-Salah reading cues
//  (Reading Plan) and the after-Isha Before Sleep card.
//

import Foundation

enum VQPrayerSlot: String, CaseIterable, Identifiable, Codable {
    case fajr, dhuhr, asr, maghrib, isha
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum VQCalcMethod: String, CaseIterable, Identifiable, Codable {
    case ummAlQura = "umm_al_qura", mwl, karachi, isna, egyptian, singapore, turkey, dubai, kuwait, qatar
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ummAlQura: "Umm al-Qura (Makkah)"
        case .mwl: "Muslim World League"
        case .karachi: "Karachi (South Asia)"
        case .isna: "ISNA (North America)"
        case .egyptian: "Egyptian General Authority"
        case .singapore: "MUIS / JAKIM (SE Asia)"
        case .turkey: "Diyanet (Turkey)"
        case .dubai: "Dubai (UAE)"
        case .kuwait: "Kuwait"
        case .qatar: "Qatar"
        }
    }

    var fajrAngle: Double {
        switch self {
        case .ummAlQura: 18.5
        case .mwl, .karachi, .turkey, .kuwait, .qatar: 18
        case .isna: 15
        case .egyptian: 19.5
        case .singapore: 20
        case .dubai: 18.2
        }
    }

    var ishaAngle: Double? {
        switch self {
        case .ummAlQura, .qatar: nil
        case .mwl, .turkey: 17
        case .karachi, .singapore: 18
        case .isna: 15
        case .egyptian, .kuwait: 17.5
        case .dubai: 18.2
        }
    }

    var ishaIntervalMinutes: Int? { self == .ummAlQura || self == .qatar ? 90 : nil }
}

enum VQAsrMadhab: String, CaseIterable, Identifiable, Codable {
    case shafi, hanafi
    var id: String { rawValue }
    var title: String { self == .shafi ? "Standard (Shafi’i)" : "Hanafi" }
    var shadowFactor: Double { self == .shafi ? 1 : 2 }
}

struct VQCityPreset: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let country: String
    let latitude: Double
    let longitude: Double
    let timeZoneId: String
    let method: VQCalcMethod
    var madhab: VQAsrMadhab = .shafi
}

/// Minutes after local midnight for each prayer.
struct VQDailyPrayerSchedule: Equatable {
    let fajr: Int
    let sunrise: Int
    let dhuhr: Int
    let asr: Int
    let maghrib: Int
    let isha: Int

    func minutes(for slot: VQPrayerSlot) -> Int {
        switch slot {
        case .fajr: fajr
        case .dhuhr: dhuhr
        case .asr: asr
        case .maghrib: maghrib
        case .isha: isha
        }
    }
}

enum VQPrayerTimes {
    static let cityPresets: [VQCityPreset] = [
        VQCityPreset(id: "riyadh", name: "Riyadh", country: "Saudi Arabia", latitude: 24.7136, longitude: 46.6753, timeZoneId: "Asia/Riyadh", method: .ummAlQura),
        VQCityPreset(id: "makkah", name: "Makkah", country: "Saudi Arabia", latitude: 21.3891, longitude: 39.8579, timeZoneId: "Asia/Riyadh", method: .ummAlQura),
        VQCityPreset(id: "madinah", name: "Madinah", country: "Saudi Arabia", latitude: 24.5247, longitude: 39.5692, timeZoneId: "Asia/Riyadh", method: .ummAlQura),
        VQCityPreset(id: "jeddah", name: "Jeddah", country: "Saudi Arabia", latitude: 21.4858, longitude: 39.1925, timeZoneId: "Asia/Riyadh", method: .ummAlQura),
        VQCityPreset(id: "dammam", name: "Dammam", country: "Saudi Arabia", latitude: 26.4207, longitude: 50.0888, timeZoneId: "Asia/Riyadh", method: .ummAlQura),
        VQCityPreset(id: "dubai", name: "Dubai", country: "UAE", latitude: 25.2048, longitude: 55.2708, timeZoneId: "Asia/Dubai", method: .dubai),
        VQCityPreset(id: "abudhabi", name: "Abu Dhabi", country: "UAE", latitude: 24.4539, longitude: 54.3773, timeZoneId: "Asia/Dubai", method: .dubai),
        VQCityPreset(id: "doha", name: "Doha", country: "Qatar", latitude: 25.2854, longitude: 51.5310, timeZoneId: "Asia/Qatar", method: .qatar),
        VQCityPreset(id: "kuwait", name: "Kuwait City", country: "Kuwait", latitude: 29.3759, longitude: 47.9774, timeZoneId: "Asia/Kuwait", method: .kuwait),
        VQCityPreset(id: "muscat", name: "Muscat", country: "Oman", latitude: 23.5880, longitude: 58.3829, timeZoneId: "Asia/Muscat", method: .ummAlQura),
        VQCityPreset(id: "manama", name: "Manama", country: "Bahrain", latitude: 26.2285, longitude: 50.5860, timeZoneId: "Asia/Bahrain", method: .ummAlQura),
        VQCityPreset(id: "bengaluru", name: "Bengaluru", country: "India", latitude: 12.9716, longitude: 77.5946, timeZoneId: "Asia/Kolkata", method: .karachi),
        VQCityPreset(id: "mangaluru", name: "Mangaluru", country: "India", latitude: 12.9141, longitude: 74.8560, timeZoneId: "Asia/Kolkata", method: .karachi),
        VQCityPreset(id: "hyderabad", name: "Hyderabad", country: "India", latitude: 17.3850, longitude: 78.4867, timeZoneId: "Asia/Kolkata", method: .karachi),
        VQCityPreset(id: "mumbai", name: "Mumbai", country: "India", latitude: 19.0760, longitude: 72.8777, timeZoneId: "Asia/Kolkata", method: .karachi),
        VQCityPreset(id: "delhi", name: "New Delhi", country: "India", latitude: 28.6139, longitude: 77.2090, timeZoneId: "Asia/Kolkata", method: .karachi, madhab: .hanafi),
        VQCityPreset(id: "lucknow", name: "Lucknow", country: "India", latitude: 26.8467, longitude: 80.9462, timeZoneId: "Asia/Kolkata", method: .karachi, madhab: .hanafi),
        VQCityPreset(id: "chennai", name: "Chennai", country: "India", latitude: 13.0827, longitude: 80.2707, timeZoneId: "Asia/Kolkata", method: .karachi),
        VQCityPreset(id: "kochi", name: "Kochi", country: "India", latitude: 9.9312, longitude: 76.2673, timeZoneId: "Asia/Kolkata", method: .karachi),
        VQCityPreset(id: "kolkata", name: "Kolkata", country: "India", latitude: 22.5726, longitude: 88.3639, timeZoneId: "Asia/Kolkata", method: .karachi, madhab: .hanafi),
        VQCityPreset(id: "karachi", name: "Karachi", country: "Pakistan", latitude: 24.8607, longitude: 67.0011, timeZoneId: "Asia/Karachi", method: .karachi, madhab: .hanafi),
        VQCityPreset(id: "lahore", name: "Lahore", country: "Pakistan", latitude: 31.5204, longitude: 74.3587, timeZoneId: "Asia/Karachi", method: .karachi, madhab: .hanafi),
        VQCityPreset(id: "islamabad", name: "Islamabad", country: "Pakistan", latitude: 33.6844, longitude: 73.0479, timeZoneId: "Asia/Karachi", method: .karachi, madhab: .hanafi),
        VQCityPreset(id: "dhaka", name: "Dhaka", country: "Bangladesh", latitude: 23.8103, longitude: 90.4125, timeZoneId: "Asia/Dhaka", method: .karachi, madhab: .hanafi),
        VQCityPreset(id: "singapore", name: "Singapore", country: "Singapore", latitude: 1.3521, longitude: 103.8198, timeZoneId: "Asia/Singapore", method: .singapore),
        VQCityPreset(id: "kualalumpur", name: "Kuala Lumpur", country: "Malaysia", latitude: 3.1390, longitude: 101.6869, timeZoneId: "Asia/Kuala_Lumpur", method: .singapore),
        VQCityPreset(id: "jakarta", name: "Jakarta", country: "Indonesia", latitude: -6.2088, longitude: 106.8456, timeZoneId: "Asia/Jakarta", method: .singapore),
        VQCityPreset(id: "surabaya", name: "Surabaya", country: "Indonesia", latitude: -7.2575, longitude: 112.7521, timeZoneId: "Asia/Jakarta", method: .singapore),
        VQCityPreset(id: "brunei", name: "Bandar Seri Begawan", country: "Brunei", latitude: 4.9031, longitude: 114.9398, timeZoneId: "Asia/Brunei", method: .singapore),
        VQCityPreset(id: "istanbul", name: "Istanbul", country: "Turkey", latitude: 41.0082, longitude: 28.9784, timeZoneId: "Europe/Istanbul", method: .turkey),
        VQCityPreset(id: "ankara", name: "Ankara", country: "Turkey", latitude: 39.9334, longitude: 32.8597, timeZoneId: "Europe/Istanbul", method: .turkey),
        VQCityPreset(id: "cairo", name: "Cairo", country: "Egypt", latitude: 30.0444, longitude: 31.2357, timeZoneId: "Africa/Cairo", method: .egyptian),
        VQCityPreset(id: "alexandria", name: "Alexandria", country: "Egypt", latitude: 31.2001, longitude: 29.9187, timeZoneId: "Africa/Cairo", method: .egyptian),
        VQCityPreset(id: "amman", name: "Amman", country: "Jordan", latitude: 31.9454, longitude: 35.9284, timeZoneId: "Asia/Amman", method: .mwl),
        VQCityPreset(id: "jerusalem", name: "Al-Quds", country: "Palestine", latitude: 31.7683, longitude: 35.2137, timeZoneId: "Asia/Jerusalem", method: .mwl),
        VQCityPreset(id: "casablanca", name: "Casablanca", country: "Morocco", latitude: 33.5731, longitude: -7.5898, timeZoneId: "Africa/Casablanca", method: .mwl),
        VQCityPreset(id: "tunis", name: "Tunis", country: "Tunisia", latitude: 36.8065, longitude: 10.1815, timeZoneId: "Africa/Tunis", method: .mwl),
        VQCityPreset(id: "algiers", name: "Algiers", country: "Algeria", latitude: 36.7538, longitude: 3.0588, timeZoneId: "Africa/Algiers", method: .mwl),
        VQCityPreset(id: "london", name: "London", country: "UK", latitude: 51.5074, longitude: -0.1278, timeZoneId: "Europe/London", method: .mwl),
        VQCityPreset(id: "birmingham", name: "Birmingham", country: "UK", latitude: 52.4862, longitude: -1.8904, timeZoneId: "Europe/London", method: .mwl),
        VQCityPreset(id: "paris", name: "Paris", country: "France", latitude: 48.8566, longitude: 2.3522, timeZoneId: "Europe/Paris", method: .mwl),
        VQCityPreset(id: "berlin", name: "Berlin", country: "Germany", latitude: 52.5200, longitude: 13.4050, timeZoneId: "Europe/Berlin", method: .mwl),
        VQCityPreset(id: "amsterdam", name: "Amsterdam", country: "Netherlands", latitude: 52.3676, longitude: 4.9041, timeZoneId: "Europe/Amsterdam", method: .mwl),
        VQCityPreset(id: "stockholm", name: "Stockholm", country: "Sweden", latitude: 59.3293, longitude: 18.0686, timeZoneId: "Europe/Stockholm", method: .mwl),
        VQCityPreset(id: "newyork", name: "New York", country: "USA", latitude: 40.7128, longitude: -74.0060, timeZoneId: "America/New_York", method: .isna),
        VQCityPreset(id: "chicago", name: "Chicago", country: "USA", latitude: 41.8781, longitude: -87.6298, timeZoneId: "America/Chicago", method: .isna),
        VQCityPreset(id: "houston", name: "Houston", country: "USA", latitude: 29.7604, longitude: -95.3698, timeZoneId: "America/Chicago", method: .isna),
        VQCityPreset(id: "losangeles", name: "Los Angeles", country: "USA", latitude: 34.0522, longitude: -118.2437, timeZoneId: "America/Los_Angeles", method: .isna),
        VQCityPreset(id: "toronto", name: "Toronto", country: "Canada", latitude: 43.6532, longitude: -79.3832, timeZoneId: "America/Toronto", method: .isna),
        VQCityPreset(id: "sydney", name: "Sydney", country: "Australia", latitude: -33.8688, longitude: 151.2093, timeZoneId: "Australia/Sydney", method: .mwl),
        VQCityPreset(id: "melbourne", name: "Melbourne", country: "Australia", latitude: -37.8136, longitude: 144.9631, timeZoneId: "Australia/Melbourne", method: .mwl),
        VQCityPreset(id: "lagos", name: "Lagos", country: "Nigeria", latitude: 6.5244, longitude: 3.3792, timeZoneId: "Africa/Lagos", method: .egyptian),
        VQCityPreset(id: "capetown", name: "Cape Town", country: "South Africa", latitude: -33.9249, longitude: 18.4241, timeZoneId: "Africa/Johannesburg", method: .mwl),
        VQCityPreset(id: "nairobi", name: "Nairobi", country: "Kenya", latitude: -1.2921, longitude: 36.8219, timeZoneId: "Africa/Nairobi", method: .egyptian),
    ]

    static func preset(id: String) -> VQCityPreset? { cityPresets.first { $0.id == id } }

    static func presetForTimeZone(_ tz: String) -> VQCityPreset {
        if let match = cityPresets.first(where: { $0.timeZoneId.caseInsensitiveCompare(tz) == .orderedSame }) { return match }
        let lower = tz.lowercased()
        let id: String
        if tz.hasPrefix("America/") { id = "newyork" }
        else if tz.hasPrefix("Europe/London") { id = "london" }
        else if tz.hasPrefix("Europe/") { id = "paris" }
        else if tz.hasPrefix("Australia/") { id = "sydney" }
        else if lower.contains("kolkata") || lower.contains("calcutta") { id = "bengaluru" }
        else if lower.contains("karachi") { id = "karachi" }
        else if lower.contains("dhaka") { id = "dhaka" }
        else if lower.contains("singapore") { id = "singapore" }
        else if lower.contains("jakarta") { id = "jakarta" }
        else if lower.contains("kuala_lumpur") { id = "kualalumpur" }
        else { id = "riyadh" }
        return preset(id: id)!
    }

    static func nearestPreset(latitude: Double, longitude: Double) -> VQCityPreset {
        func distance(_ preset: VQCityPreset) -> Double {
            pow(preset.latitude - latitude, 2) + pow(preset.longitude - longitude, 2)
        }
        return cityPresets.min { distance($0) < distance($1) }!
    }

    static func suggestMethod(latitude: Double, longitude: Double, timeZoneId tz: String) -> VQCalcMethod {
        let lower = tz.lowercased()
        if lower.contains("dubai") { return .dubai }
        if lower.contains("kuwait") { return .kuwait }
        if lower.contains("qatar") { return .qatar }
        if lower.contains("istanbul") { return .turkey }
        if lower.contains("cairo") { return .egyptian }
        if tz.hasPrefix("America/") { return .isna }
        if lower.contains("riyadh") || ((16.0 ... 32.5).contains(latitude) && (34.0 ... 56.0).contains(longitude)) { return .ummAlQura }
        if (5.0 ... 37.0).contains(latitude), (60.0 ... 95.0).contains(longitude) { return .karachi }
        if (-11.0 ... 10.0).contains(latitude), (95.0 ... 141.0).contains(longitude) { return .singapore }
        return .mwl
    }

    static func format12h(_ minutesOfDay: Int) -> String {
        let wrapped = ((minutesOfDay % 1440) + 1440) % 1440
        let hour24 = wrapped / 60
        let hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12
        return String(format: "%d:%02d %@", hour12, wrapped % 60, hour24 < 12 ? "AM" : "PM")
    }

    /// Schedule for a calendar day at a location (same algorithm and clamps as Android).
    static func schedule(
        for date: Date, latitude: Double, longitude: Double, timeZone: TimeZone,
        method: VQCalcMethod, madhab: VQAsrMadhab
    ) -> VQDailyPrayerSchedule {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let offsetHours = Double(timeZone.secondsFromGMT(for: date)) / 3600
        return schedule(
            year: parts.year!, month: parts.month!, day: parts.day!, latitude: latitude, longitude: longitude,
            offsetHours: offsetHours, method: method, madhab: madhab
        )
    }

    static func schedule(
        year: Int, month: Int, day: Int, latitude: Double, longitude: Double, offsetHours: Double,
        method: VQCalcMethod, madhab: VQAsrMadhab
    ) -> VQDailyPrayerSchedule {
        var y = Double(year), m = Double(month)
        if m <= 2 { y -= 1; m += 12 }
        let a = floor(y / 100)
        let b = 2 - a + floor(a / 4)
        let jd0 = floor(365.25 * (y + 4716)) + floor(30.6001 * (m + 1)) + Double(day) + b - 1524.5
        let d = jd0 + 0.5 - offsetHours / 24 - 2_451_545.0

        let g = fixAngle(357.529 + 0.98560028 * d)
        let q = fixAngle(280.459 + 0.98564736 * d)
        let eclipticLon = fixAngle(q + 1.915 * sinDeg(g) + 0.020 * sinDeg(2 * g))
        let obliquity = 23.439 - 0.00000036 * d
        let raHours = fixHours(atan2(cosDeg(obliquity) * sinDeg(eclipticLon), cosDeg(eclipticLon)) * 180 / .pi / 15)
        let decl = asin(min(max(sinDeg(obliquity) * sinDeg(eclipticLon), -1), 1)) * 180 / .pi
        let eqtHours = fixHourSigned(q / 15 - raHours)

        let lat = min(max(latitude, -65), 65)
        let transit = 12 + offsetHours - longitude / 15 - eqtHours

        let horizonT = hourAngle(lat, decl, altitude: -0.8333) ?? 6
        let sunrise = transit - horizonT
        let sunset = transit + horizonT
        let maghrib = sunset
        let night = (sunrise + 24) - sunset

        let fajr = hourAngle(lat, decl, altitude: -method.fajrAngle).map { transit - $0 } ?? (sunrise - night / 7)
        let asrElevation = atan(1 / (madhab.shadowFactor + tan(abs(lat - decl) * .pi / 180))) * 180 / .pi
        let asr = transit + (hourAngle(lat, decl, altitude: asrElevation) ?? 3.5)

        let isha: Double
        if let interval = method.ishaIntervalMinutes {
            isha = maghrib + Double(interval) / 60
        } else if let angle = method.ishaAngle {
            isha = hourAngle(lat, decl, altitude: -angle).map { transit + $0 } ?? (sunset + night / 7)
        } else {
            isha = maghrib + 1.5
        }

        let fajrMin = minute(fajr)
        let sunriseMin = max(minute(sunrise), fajrMin + 10)
        let dhuhrMin = max(minute(transit), sunriseMin + 10)
        let asrMin = max(minute(asr), dhuhrMin + 10)
        let maghribMin = max(minute(maghrib), asrMin + 10)
        let ishaMin = max(minute(isha), maghribMin + 15)
        return VQDailyPrayerSchedule(fajr: fajrMin, sunrise: sunriseMin, dhuhr: dhuhrMin, asr: asrMin, maghrib: maghribMin, isha: ishaMin)
    }

    private static func hourAngle(_ lat: Double, _ decl: Double, altitude: Double) -> Double? {
        let denom = cosDeg(lat) * cosDeg(decl)
        guard abs(denom) >= 1e-9 else { return nil }
        let cosH = (sinDeg(altitude) - sinDeg(lat) * sinDeg(decl)) / denom
        guard (-1 ... 1).contains(cosH) else { return nil }
        return acos(cosH) * 180 / .pi / 15
    }

    private static func minute(_ hours: Double) -> Int {
        let mins = Int((hours * 60).rounded())
        return ((mins % 1440) + 1440) % 1440
    }

    private static func fixAngle(_ deg: Double) -> Double {
        let r = deg.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }

    private static func fixHours(_ hours: Double) -> Double {
        let r = hours.truncatingRemainder(dividingBy: 24)
        return r < 0 ? r + 24 : r
    }

    private static func fixHourSigned(_ hours: Double) -> Double {
        var r = hours.truncatingRemainder(dividingBy: 24)
        if r > 12 { r -= 24 }
        if r < -12 { r += 24 }
        return r
    }

    private static func sinDeg(_ d: Double) -> Double { sin(d * .pi / 180) }
    private static func cosDeg(_ d: Double) -> Double { cos(d * .pi / 180) }
}
