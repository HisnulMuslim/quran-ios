//
//  HijriCalendarHelper.swift
//  SalahTimes
//

import Foundation

struct HijriDate: Equatable {
    let year: Int
    let month1Based: Int
    let day: Int
}

enum HijriCalendarHelper {

    static let offsetRange: ClosedRange<Int> = -2 ... 2

    private static let hijriMonthsEn = [
        "Muharram", "Safar", "Rabi' I", "Rabi' II",
        "Jumada I", "Jumada II", "Rajab", "Sha'ban",
        "Ramadan", "Shawwal", "Dhul Qi'dah", "Dhul Hijjah"
    ]

    private static let hijriCellMonthsEn = [
        "Muharram", "Safar", "Rabi' I", "Rabi' II",
        "Jumada I", "Jumada II", "Rajab", "Sha'ban",
        "Ramadan", "Shawwal", "Dhul Q.", "Dhul H."
    ]

    private static let hijriMonthsAr = [
        "محرم", "صفر", "ربيع الأول", "ربيع الآخر",
        "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان",
        "رمضان", "شوال", "ذو القعدة", "ذو الحجة"
    ]

    private static let hijriCellMonthsAr = [
        "محرم", "صفر", "ربيع١", "ربيع٢",
        "جماد١", "جماد٢", "رجب", "شعبان",
        "رمضان", "شوال", "قعدة", "حجة"
    ]

    private static let gregorianMonthsEn = [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]

    private static let gregorianMonthsAr = [
        "يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
        "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"
    ]

    private static let weekdaysEn = [
        "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    ]

    private static let weekdaysAr = [
        "الأحد", "الإثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"
    ]

    static func gregorianToHijri(
        year: Int,
        month1Based: Int,
        day: Int,
        offsetDays: Int = 0
    ) -> HijriDate {
        var gCal = Calendar(identifier: .gregorian)
        gCal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let baseDate = gCal.date(from: DateComponents(year: year, month: month1Based, day: day, hour: 12)) ?? Date()
        let shiftedDate = offsetDays == 0
            ? baseDate
            : (gCal.date(byAdding: .day, value: offsetDays, to: baseDate) ?? baseDate)

        var hijriCal = Calendar(identifier: .islamicUmmAlQura)
        hijriCal.timeZone = gCal.timeZone
        let comps = hijriCal.dateComponents([.year, .month, .day], from: shiftedDate)
        return HijriDate(
            year: comps.year ?? 1448,
            month1Based: min(max(comps.month ?? 1, 1), 12),
            day: min(max(comps.day ?? 1, 1), 30)
        )
    }

    static func hijriMonthName(_ month1Based: Int, locale: Locale = .current) -> String {
        let arr = locale.language.languageCode?.identifier == "ar" ? hijriMonthsAr : hijriMonthsEn
        let idx = month1Based - 1
        return arr.indices.contains(idx) ? arr[idx] : ""
    }

    /// Full "Ramadan", "Muharram", "Safar", etc. sized for calendar day circles.
    static func hijriCalendarCellMonthName(_ month1Based: Int, locale: Locale = .current) -> String {
        let arr = locale.language.languageCode?.identifier == "ar" ? hijriCellMonthsAr : hijriCellMonthsEn
        let idx = month1Based - 1
        return arr.indices.contains(idx) ? arr[idx] : ""
    }

    static func gregorianMonthName(_ month1Based: Int, locale: Locale = .current) -> String {
        let arr = locale.language.languageCode?.identifier == "ar" ? gregorianMonthsAr : gregorianMonthsEn
        let idx = month1Based - 1
        return arr.indices.contains(idx) ? arr[idx] : ""
    }

    static func weekdayName(dayOfWeek1Based: Int, locale: Locale = .current) -> String {
        let arr = locale.language.languageCode?.identifier == "ar" ? weekdaysAr : weekdaysEn
        let idx = dayOfWeek1Based - 1
        return arr.indices.contains(idx) ? arr[idx] : ""
    }

    static func formatGregorianFull(_ date: Date, timeZone: TimeZone, locale: Locale = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let weekday = weekdayName(dayOfWeek1Based: cal.component(.weekday, from: date), locale: locale)
        let day = cal.component(.day, from: date)
        let month = gregorianMonthName(cal.component(.month, from: date), locale: locale)
        let year = cal.component(.year, from: date)
        return String(format: "%@, %02d %@ %d", weekday, day, month, year)
    }

    static func formatHijriFull(
        _ date: Date,
        timeZone: TimeZone,
        offsetDays: Int = 0,
        locale: Locale = .current
    ) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let hijri = gregorianToHijri(
            year: cal.component(.year, from: date),
            month1Based: cal.component(.month, from: date),
            day: cal.component(.day, from: date),
            offsetDays: offsetDays
        )
        let month = hijriMonthName(hijri.month1Based, locale: locale)
        return "\(hijri.day) \(month) \(hijri.year)"
    }

    static func formatHijriMonthSpan(
        year: Int,
        month1Based: Int,
        offsetDays: Int = 0,
        locale: Locale = .current
    ) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let firstDate = cal.date(from: DateComponents(year: year, month: month1Based, day: 1, hour: 12)) ?? Date()
        let daysInMonth = cal.range(of: .day, in: .month, for: firstDate)?.count ?? 30
        let first = gregorianToHijri(year: year, month1Based: month1Based, day: 1, offsetDays: offsetDays)
        let last = gregorianToHijri(year: year, month1Based: month1Based, day: daysInMonth, offsetDays: offsetDays)
        let firstMonth = hijriMonthName(first.month1Based, locale: locale)
        let lastMonth = hijriMonthName(last.month1Based, locale: locale)
        if first.month1Based == last.month1Based && first.year == last.year {
            return "\(firstMonth) \(first.year)"
        }
        if first.year == last.year {
            return "\(firstMonth) - \(lastMonth) \(first.year)"
        }
        return "\(firstMonth) \(first.year) - \(lastMonth) \(last.year)"
    }
}
