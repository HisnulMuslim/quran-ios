//
//  SalahWidgetShared.swift
//  SalahTimes + SalahTimesWidgets
//

import Foundation

enum SalahWidgetConfig {
    static let appGroupId = "group.com.hisnulmuslimdua.prayers"

    static let prayerTimesKind = "SalahPrayerTimesWidget"
    static let upcomingKind = "SalahUpcomingWidget"
    static let dateTimeKind = "SalahDateTimeWidget"

    static let prayersURL = URL(string: "salahtimes://prayers")!
    static let calendarURL = URL(string: "salahtimes://calendar")!

    static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupId) ?? .standard
    }
}

enum SalahWidgetTheme: String, CaseIterable, Identifiable {
    case charcoal = "charcoal"
    case charcoalGold = "charcoal_gold"
    case frostedGlass = "frosted_glass"
    case midnightGold = "midnight_gold"
    case emerald = "emerald"
    case light = "light"

    var id: String { rawValue }

    var localizationKey: String {
        switch self {
        case .charcoal: "widget_style_charcoal"
        case .charcoalGold: "widget_style_charcoal_gold"
        case .frostedGlass: "widget_style_frosted_glass"
        case .midnightGold: "widget_style_midnight_gold"
        case .emerald: "widget_style_emerald"
        case .light: "widget_style_light"
        }
    }
}

struct SalahWidgetSnapshot {
    let cityName: String
    let latitude: Double
    let longitude: Double
    let timeZoneId: String
    let calcMethod: PrayerCalcMethod
    let asrMadhab: AsrMadhab
    let hijriOffsetDays: Int
    let languageRaw: String
    var widgetTheme: SalahWidgetTheme = .charcoal
    var iqamaMinutes: [PrayerSlot: Int] = [:]
    var hijriStartsAtMaghrib: Bool = true

    func iqamaMinutes(for slot: PrayerSlot) -> Int {
        slot.isObligatory ? (iqamaMinutes[slot] ?? slot.defaultIqamaMinutes) : 0
    }

    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneId) ?? .current
    }

    var isArabic: Bool {
        if languageRaw == "ar" { return true }
        if languageRaw == "en" { return false }
        return Locale.current.language.languageCode?.identifier == "ar"
    }

    var locale: Locale {
        if languageRaw == "ar" { return Locale(identifier: "ar") }
        if languageRaw == "en" { return Locale(identifier: "en") }
        return .current
    }

    func string(_ key: String) -> String {
        let ar = isArabic
        switch key {
        case "fajr": return ar ? "الفجر" : "Fajr"
        case "sunrise": return ar ? "الشروق" : "Sunrise"
        case "dhuhr": return ar ? "الظهر" : "Dhuhr"
        case "asr": return ar ? "العصر" : "Asr"
        case "maghrib": return ar ? "المغرب" : "Maghrib"
        case "isha": return ar ? "العشاء" : "Isha"
        case "next": return ar ? "التالي" : "Next"
        case "now": return ar ? "الآن" : "Now"
        case "next_salah_label": return ar ? "الصلاة القادمة" : "NEXT SALAH"
        case "tomorrow": return ar ? "غداً" : "Tomorrow"
        case "iqama_in": return ar ? "الإقامة بعد" : "Iqama in"
        case "last_third_short": return ar ? "الثلث الأخير من الليل" : "Last Third of Night"
        default: return key
        }
    }

    func slotTitle(_ slot: PrayerSlot) -> String {
        string(slot.rawValue)
    }

    static func load(from defaults: UserDefaults = SalahWidgetConfig.sharedDefaults) -> SalahWidgetSnapshot {
        let defaultPreset = PrayerTimeCalculator.findPresetByTimeZone(TimeZone.current.identifier)
        let languageRaw = defaults.string(forKey: "st_language") ?? "system"
        let locale: Locale = languageRaw == "ar"
            ? Locale(identifier: "ar")
            : (languageRaw == "en" ? Locale(identifier: "en") : .current)

        let cityName = defaults.string(forKey: "st_city_name") ?? defaultPreset.displayName(locale: locale)
        let lat = defaults.object(forKey: "st_latitude") != nil
            ? defaults.double(forKey: "st_latitude")
            : defaultPreset.latitude
        let lon = defaults.object(forKey: "st_longitude") != nil
            ? defaults.double(forKey: "st_longitude")
            : defaultPreset.longitude
        let tzId = defaults.string(forKey: "st_timezone_id") ?? defaultPreset.timeZoneId
        let calcMethod = PrayerCalcMethod(rawValue: defaults.string(forKey: "st_calc_method") ?? "")
            ?? defaultPreset.defaultMethod
        let madhab = AsrMadhab(rawValue: defaults.string(forKey: "st_asr_madhab") ?? "")
            ?? defaultPreset.defaultMadhab
        let hijriOffset = min(max(defaults.integer(forKey: "st_hijri_offset"), -2), 2)
        let widgetTheme = SalahWidgetTheme(rawValue: defaults.string(forKey: "st_widget_theme") ?? "") ?? .charcoal
        var iqamaMap: [PrayerSlot: Int] = [:]
        for slot in PrayerSlot.obligatorySlots {
            let stored = defaults.integer(forKey: "st_iqama_min_" + slot.rawValue)
            iqamaMap[slot] = stored > 0 ? min(max(stored, 5), 60) : slot.defaultIqamaMinutes
        }
        let hijriStartsAtMaghrib = defaults.object(forKey: "st_hijri_starts_at_maghrib") != nil
            ? defaults.bool(forKey: "st_hijri_starts_at_maghrib")
            : true

        return SalahWidgetSnapshot(
            cityName: cityName,
            latitude: lat,
            longitude: lon,
            timeZoneId: tzId,
            calcMethod: calcMethod,
            asrMadhab: madhab,
            hijriOffsetDays: hijriOffset,
            languageRaw: languageRaw,
            widgetTheme: widgetTheme,
            iqamaMinutes: iqamaMap,
            hijriStartsAtMaghrib: hijriStartsAtMaghrib
        )
    }
}

struct SalahWidgetScheduleState {
    enum Status { case past, now, next, upcoming }

    struct Row: Identifiable {
        let slot: PrayerSlot
        let date: Date
        let status: Status
        var id: PrayerSlot { slot }
    }

    struct ActiveIqama {
        let slot: PrayerSlot
        let adhanDate: Date
        let iqamaEndDate: Date
    }

    let date: Date
    let snapshot: SalahWidgetSnapshot
    /// Midday of the day shown: always today. It changes at midnight, not after Isha.
    let day: Date
    let hijri: HijriDate
    let rows: [Row]
    let next: Row
    let activeIqama: ActiveIqama?
    let lastThirdDate: Date

    var hijriLabel: String {
        let month = HijriCalendarHelper.hijriMonthName(hijri.month1Based, locale: snapshot.locale)
        return "\(hijri.day) \(month) \(hijri.year)"
    }

    var hijriShortLabel: String {
        let month = HijriCalendarHelper.hijriMonthName(hijri.month1Based, locale: snapshot.locale)
        return "\(hijri.day) \(month)"
    }

    static func times(for snapshot: SalahWidgetSnapshot, on day: Date) -> [(PrayerSlot, Date)] {
        let tz = snapshot.timeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let comps = cal.dateComponents([.year, .month, .day], from: day)
        let schedule = PrayerTimeCalculator.calculateForDate(
            year: comps.year ?? 2026,
            month1Based: comps.month ?? 1,
            dayOfMonth: comps.day ?? 1,
            latitude: snapshot.latitude,
            longitude: snapshot.longitude,
            timeZone: tz,
            method: snapshot.calcMethod,
            madhab: snapshot.asrMadhab
        )
        let startOfDay = cal.startOfDay(for: day)
        return PrayerSlot.allCases.map { slot in
            let at = startOfDay.addingTimeInterval(TimeInterval(schedule.minutes(for: slot) * 60))
            return (slot, at)
        }
    }

    static func make(_ snapshot: SalahWidgetSnapshot, at date: Date) -> SalahWidgetScheduleState {
        let tz = snapshot.timeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let tomorrowDay = cal.date(byAdding: .day, value: 1, to: date) ?? date.addingTimeInterval(86_400)
        let yesterdayDay = cal.date(byAdding: .day, value: -1, to: date) ?? date.addingTimeInterval(-86_400)

        let today = times(for: snapshot, on: date)
        let tomorrow = times(for: snapshot, on: tomorrowDay)
        let yesterday = times(for: snapshot, on: yesterdayDay)

        // Today's times until midnight (Isha's time runs to about then); after Isha only the next
        // prayer and its countdown look ahead to tomorrow's Fajr. Same rule as Video Quran.
        let shown = today
        let next = (today + tomorrow).first { $0.1 > date } ?? tomorrow[0]

        let activeIqama: ActiveIqama? = shown.last { slot, at in
            let duration = TimeInterval(snapshot.iqamaMinutes(for: slot) * 60)
            return duration > 0 && at <= date && date < at.addingTimeInterval(duration)
        }.map { slot, at in
            ActiveIqama(
                slot: slot,
                adhanDate: at,
                iqamaEndDate: at.addingTimeInterval(TimeInterval(snapshot.iqamaMinutes(for: slot) * 60))
            )
        }

        let rows = shown.map { slot, at -> Row in
            let status: Status
            // While an iqama countdown runs, only that prayer is highlighted; the next one waits.
            if activeIqama == nil && slot == next.0 && at == next.1 { status = .next }
            else if at > date { status = .upcoming }
            else if activeIqama?.slot == slot && activeIqama?.adhanDate == at { status = .now }
            else { status = .past }
            return Row(slot: slot, date: at, status: status)
        }

        let maghribDate = today.first(where: { $0.0 == .maghrib })?.1 ?? date
        let hijriDay: Date
        if snapshot.hijriStartsAtMaghrib && date >= maghribDate {
            hijriDay = tomorrowDay
        } else {
            hijriDay = date
        }
        let comps = cal.dateComponents([.year, .month, .day], from: hijriDay)
        let hijri = HijriCalendarHelper.gregorianToHijri(
            year: comps.year ?? 2026,
            month1Based: comps.month ?? 1,
            day: comps.day ?? 1,
            offsetDays: snapshot.hijriOffsetDays
        )

        let todayFajr = today.first?.1 ?? date
        let tomorrowFajr = tomorrow.first?.1 ?? tomorrowDay
        let yesterdayMaghrib = yesterday.first(where: { $0.0 == .maghrib })?.1 ?? yesterdayDay
        let (nightStart, nightEnd) = date < todayFajr
            ? (yesterdayMaghrib, todayFajr)
            : (maghribDate, tomorrowFajr)
        let lastThirdDate = nightEnd.addingTimeInterval(-(nightEnd.timeIntervalSince(nightStart) / 3.0))

        let midday = cal.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date

        return SalahWidgetScheduleState(
            date: date,
            snapshot: snapshot,
            day: midday,
            hijri: hijri,
            rows: rows,
            next: Row(slot: next.0, date: next.1, status: .next),
            activeIqama: activeIqama,
            lastThirdDate: lastThirdDate
        )
    }

    static func changeDates(_ snapshot: SalahWidgetSnapshot, from start: Date, hours: Int = 24) -> [Date] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = snapshot.timeZone
        let end = start.addingTimeInterval(TimeInterval(hours * 3600))
        var dates: [Date] = []
        for offset in 0 ... 2 {
            let day = cal.date(byAdding: .day, value: offset, to: start) ?? start
            dates.append(cal.startOfDay(for: day))
            for (slot, at) in times(for: snapshot, on: day) {
                dates.append(at)
                let duration = TimeInterval(snapshot.iqamaMinutes(for: slot) * 60)
                if duration > 0 {
                    dates.append(at.addingTimeInterval(duration))
                }
            }
        }
        return Array(Set(dates.filter { $0 > start && $0 <= end })).sorted()
    }

    static func formattedHijriDate(for date: Date, snapshot: SalahWidgetSnapshot) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = snapshot.timeZone
        let today = times(for: snapshot, on: date)
        let maghribDate = today.first(where: { $0.0 == .maghrib })?.1 ?? date
        let hijriDay = (snapshot.hijriStartsAtMaghrib && date >= maghribDate)
            ? (cal.date(byAdding: .day, value: 1, to: date) ?? date.addingTimeInterval(86_400))
            : date
        let comps = cal.dateComponents([.year, .month, .day], from: hijriDay)
        let hijri = HijriCalendarHelper.gregorianToHijri(
            year: comps.year ?? 2026,
            month1Based: comps.month ?? 1,
            day: comps.day ?? 1,
            offsetDays: snapshot.hijriOffsetDays
        )
        let month = HijriCalendarHelper.hijriMonthName(hijri.month1Based, locale: snapshot.locale)
        return "\(hijri.day) \(month) \(hijri.year)"
    }
}
