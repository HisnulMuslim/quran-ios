//
//  VQKhatmah.swift
//  VideoQuran
//
//  Port of ReelsKhatmahPlan (engine + store): Reading Plan with 30/60/120-day or
//  target-date pacing, split into 5 post-Salah blocks or one daily block, multiple saved plans
//  (one active), shared prayer/Iqamah settings and post-Salah reminders.
//

import CoreLocation
import Foundation
import QuranKit
import UserNotifications

enum VQKhatmahStyle: String, CaseIterable, Identifiable, Codable {
    case fiveSalah = "five_salah", singleDaily = "single_daily"
    var id: String { rawValue }
    var title: String { self == .fiveSalah ? "5 Salah" : "1 Daily Block" }
}

enum VQKhatmahPace: String, CaseIterable, Identifiable, Codable {
    case monthly30 = "monthly_30", steady60 = "steady_60", yearRound120 = "year_round_120"
    /// Gentle paces for beginners: a page or two a day, finishing in under two years.
    case twoPagesDaily = "daily_2", onePageDaily = "daily_1"
    case targetDate = "target_date"
    var id: String { rawValue }

    /// Fixed pages after each Salah; 0 for the gentle paces, whose daily pages go to the first Salahs.
    var pagesPerSalah: Int {
        switch self {
        case .monthly30, .targetDate: 4
        case .steady60: 2
        case .yearRound120: 1
        case .twoPagesDaily, .onePageDaily: 0
        }
    }

    var pagesPerDay: Int {
        switch self {
        case .twoPagesDaily: 2
        case .onePageDaily: 1
        default: pagesPerSalah * 5
        }
    }

    var isGentle: Bool { self == .twoPagesDaily || self == .onePageDaily }

    /// The Salahs a new gentle plan reads after, until the user picks others: Fajr for 1 page,
    /// Fajr & Maghrib for 2 (morning and evening, usually at home; Dhuhr often falls at work).
    var defaultSalahs: [VQPrayerSlot] {
        switch self {
        case .onePageDaily: [.fajr]
        case .twoPagesDaily: [.fajr, .maghrib]
        default: VQPrayerSlot.allCases
        }
    }

    /// The Salahs to read after for this pace from the user's picks (in tap order): the latest
    /// `pagesPerDay` picks, topped up from the defaults, in prayer order. All five for other paces.
    func resolveSalahs(_ picks: [VQPrayerSlot]) -> [VQPrayerSlot] {
        guard isGentle else { return VQPrayerSlot.allCases }
        var chosen: [VQPrayerSlot] = []
        for slot in picks.reversed() where !chosen.contains(slot) && chosen.count < pagesPerDay { chosen.append(slot) }
        for slot in defaultSalahs where !chosen.contains(slot) && chosen.count < pagesPerDay { chosen.append(slot) }
        return VQPrayerSlot.allCases.filter(chosen.contains)
    }

    /// "Fajr", "Fajr & Maghrib".
    static func salahNames(_ salahs: [VQPrayerSlot]) -> String {
        salahs.map(\.title).joined(separator: " & ")
    }

    var title: String {
        switch self {
        case .monthly30: "30 Days"
        case .steady60: "60 Days"
        case .yearRound120: "120 Days"
        case .twoPagesDaily: "2 Pages a Day"
        case .onePageDaily: "1 Page a Day"
        case .targetDate: "Target Date"
        }
    }

    func subtitle(_ style: VQKhatmahStyle, salahs: [VQPrayerSlot]? = nil) -> String {
        let names = Self.salahNames(resolveSalahs(salahs ?? defaultSalahs))
        return switch (self, style) {
        case (.targetDate, _): "Auto-paced"
        case (.monthly30, .fiveSalah): "4 pages/Salah"
        case (.steady60, .fiveSalah): "2 pages/Salah"
        case (.yearRound120, .fiveSalah): "1 page/Salah"
        case (.monthly30, .singleDaily): "20 pages/day"
        case (.steady60, .singleDaily): "10 pages/day"
        case (.yearRound120, .singleDaily): "5 pages/day"
        case (.twoPagesDaily, .fiveSalah): "1 page after \(names) · ~10 months"
        case (.onePageDaily, .fiveSalah): "1 page after \(names) · ~20 months"
        case (.twoPagesDaily, .singleDaily): "Gentle start · ~10 months"
        case (.onePageDaily, .singleDaily): "Gentle start · ~20 months"
        }
    }

    func defaultName(number: Int) -> String {
        let base: String
        switch self {
        case .monthly30: base = "30-Day Khatmah"
        case .steady60: base = "60-Day Khatmah"
        case .yearRound120: base = "120-Day Khatmah"
        case .twoPagesDaily, .onePageDaily: base = "Gentle Khatmah"
        case .targetDate: base = "Target Khatmah"
        }
        return number > 1 ? "\(base) #\(number)" : base
    }
}

/// One saved reading plan (Android SavedKhatmahPlan).
struct VQKhatmahPlan: Identifiable, Codable, Equatable {
    var id = UUID().uuidString
    var name: String
    var pace: VQKhatmahPace
    var style: VQKhatmahStyle
    var currentPage: Int
    var dayStartPage: Int
    var activeDateKey: String
    var dayCompletedAll = false
    var completedKhatmahCount = 0
    var justCompletedKhatmah = false
    var isPaused = false
    var completedBlockTimestamps: [Int: Date] = [:]
    var createdAt = Date()
    var completedAt: Date?
    var targetEndDateKey = ""
    /// Gentle paces after each Salah: the Salahs the user reads after. Optional so plans saved
    /// before it decode; nil keeps their original Fajr (& Dhuhr).
    var salahs: [VQPrayerSlot]?
    /// Days (date keys) the whole day's portion was read at the current pace; reset when the pace
    /// changes. Drives the gentle "try a bit more" step-up on Today. Optional so older plans decode.
    var paceFullDays: [String]?
    /// A step up accepted on Today: the next ladder pace, applied when the next day starts.
    var pendingPace: VQKhatmahPace?
    /// "Not now" on the step-up: ask again on or after this date key.
    var stepUpSnoozedUntil: String?

    /// The Salah each block of the day is read after, in order.
    var readingSalahs: [VQPrayerSlot] {
        pace.resolveSalahs(salahs ?? Array(VQPrayerSlot.allCases.prefix(pace.pagesPerDay)))
    }

    /// Block `index`'s Salah; nil for the single daily block.
    func salah(forBlock index: Int) -> VQPrayerSlot? {
        style == .fiveSalah ? readingSalahs[safe: index] : nil
    }
}

/// Prayer & reminder timing shared across plans (also used by Before Sleep).
struct VQPrayerSettings: Codable, Equatable {
    var prayerTimesEnabled = true
    var postSalahRemindersEnabled = false
    var cityName = "Riyadh"
    var latitude = 24.7136
    var longitude = 46.6753
    var timeZoneId = "Asia/Riyadh"
    var method: VQCalcMethod = .ummAlQura
    var madhab: VQAsrMadhab = .shafi
    var iqamah: [VQPrayerSlot: Int] = Dictionary(uniqueKeysWithValues: VQPrayerSlot.allCases.map { ($0, $0 == .maghrib ? 10 : 20) })
    var salahBufferMinutes = 10
    var dailyReminderHour = 20
    var dailyReminderMinute = 0
    /// "1 Daily Block" read after this Salah (reminder after its Iqamah); nil = the fixed daily time.
    var dailyAnchor: VQPrayerSlot?

    var timeZone: TimeZone { TimeZone(identifier: timeZoneId) ?? .current }

    func schedule(for date: Date) -> VQDailyPrayerSchedule {
        VQPrayerTimes.schedule(for: date, latitude: latitude, longitude: longitude, timeZone: .current, method: method, madhab: madhab)
    }

    func iqamahMinutes(_ slot: VQPrayerSlot) -> Int { iqamah[slot] ?? (slot == .maghrib ? 10 : 20) }

    /// When the single daily block is due: after the anchor Salah's Iqamah, or the fixed time.
    func dailyBlockMinutes(_ schedule: VQDailyPrayerSchedule) -> Int {
        guard let dailyAnchor else { return dailyReminderHour * 60 + dailyReminderMinute }
        return VQKhatmahEngine.reminderMinute(adhan: schedule.minutes(for: dailyAnchor), iqamah: iqamahMinutes(dailyAnchor), buffer: salahBufferMinutes)
    }
}

struct VQKhatmahBlock: Identifiable, Equatable {
    let slotIndex: Int
    let prayer: VQPrayerSlot?
    let startPage: Int
    let endPage: Int
    let isCompleted: Bool
    let adhanMinutes: Int?
    let reminderMinutes: Int?
    let surahSpan: String
    let resumePage: Int
    let completedAt: Date?

    var id: Int { slotIndex }
    var pageCount: Int { max(1, endPage - startPage + 1) }
    var pagesLabel: String { startPage == endPage ? "Page \(startPage)" : "Pages \(startPage)–\(endPage)" }
    var readLabel: String { startPage == endPage ? "Read p. \(startPage)" : "Read p. \(startPage)–\(endPage)" }
    var title: String { prayer.map { "After \($0.title)" } ?? "Daily Block" }
    /// "Fajr", "Daily Block": used in toasts, confirmations and the reader.
    var shortName: String { prayer?.title ?? "Daily Block" }
    /// Ticking this block reaches page 604 and completes the Khatmah.
    var finishesKhatmah: Bool { endPage >= VQKhatmahEngine.totalPages }
    func contains(page: Int) -> Bool { (startPage ... endPage).contains(page) }
}

struct VQKhatmahDay {
    let plan: VQKhatmahPlan
    let blocks: [VQKhatmahBlock]
    let completedPages: Int
    let progress: Double
    let currentJuz: Int
    let completedBlocksToday: Int
    let nextPending: VQKhatmahBlock?
    let isAllTodayDone: Bool
    let isNextReadyNow: Bool
    let estimatedDaysRemaining: Int
    let tomorrowFajrReminderMinutes: Int?
    let effectivePagesPerDay: Int
    let tentativeFinishLabel: String
    let intenseDailyPages: Int?
}

// MARK: - Engine

enum VQKhatmahEngine {
    static let totalPages = 604
    static let targetSoftCap = 30
    private static let tailFold = 4

    static func dateKey(_ date: Date = Date()) -> String {
        VQDayKey.key(date) // same key the widgets compute
    }

    static func date(fromKey key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func addDays(_ key: String, _ days: Int) -> String {
        guard let date = date(fromKey: key), let shifted = Calendar.current.date(byAdding: .day, value: days, to: date) else { return key }
        return dateKey(shifted)
    }

    static func daysBetween(_ start: String, _ end: String) -> Int {
        guard let a = date(fromKey: start), let b = date(fromKey: end) else { return 0 }
        return Calendar.current.dateComponents([.day], from: a, to: b).day ?? 0
    }

    /// "~14 Ramadan (Mar 15)" — Umm al-Qura Hijri day with the Gregorian date.
    static func finishLabel(_ key: String) -> String {
        guard let date = date(fromKey: key) else { return "" }
        let hijri = DateFormatter()
        hijri.calendar = Calendar(identifier: .islamicUmmAlQura)
        hijri.locale = Locale(identifier: "en")
        hijri.dateFormat = "d MMMM"
        let greg = DateFormatter()
        greg.locale = Locale(identifier: "en")
        greg.dateFormat = "MMM d"
        return "~\(hijri.string(from: date)) (\(greg.string(from: date)))"
    }

    /// The 29th of the next (or current) Ramadan, for the "End of Ramadan" target shortcut.
    static func nextEndOfRamadanKey(now: Date = Date()) -> String {
        let cal = Calendar(identifier: .islamicUmmAlQura)
        let h = cal.dateComponents([.year, .month, .day], from: now)
        let year = (h.month! < 9 || (h.month! == 9 && h.day! <= 29)) ? h.year! : h.year! + 1
        guard let date = cal.date(from: DateComponents(year: year, month: 9, day: 29)) else { return addDays(dateKey(now), 29) }
        return dateKey(date)
    }

    static func dailyQuota(dayStartPage: Int, pace: VQKhatmahPace, referenceKey: String, targetKey: String) -> (pages: Int, intense: Int?) {
        guard pace == .targetDate, !targetKey.isEmpty, !referenceKey.isEmpty else { return (pace.pagesPerDay, nil) }
        let remaining = max(1, totalPages - min(max(dayStartPage, 1), totalPages) + 1)
        let days = max(1, daysBetween(referenceKey, targetKey) + 1)
        let required = max(1, Int((Double(remaining) / Double(days)).rounded(.up)))
        return (required, required > targetSoftCap ? required : nil)
    }

    static func pageRanges(dayStartPage: Int, pace: VQKhatmahPace, style: VQKhatmahStyle, override: Int?) -> [(Int, Int)] {
        let start = min(max(dayStartPage, 1), totalPages)
        let daily = max(1, override ?? pace.pagesPerDay)
        if style == .singleDaily {
            let rawEnd = min(start + daily - 1, totalPages)
            let end = (1 ... tailFold).contains(totalPages - rawEnd) ? totalPages : rawEnd
            return [(start, end)]
        }
        let base = daily / 5
        let extra = daily % 5
        var result: [(Int, Int)] = []
        var cursor = start
        for slot in 0 ..< 5 {
            guard cursor <= totalPages else { break }
            let slotPages = (pace == .targetDate || override != nil || pace.pagesPerSalah == 0) ? base + (slot < extra ? 1 : 0) : pace.pagesPerSalah
            guard slotPages > 0 else { continue }
            var end = min(cursor + slotPages - 1, totalPages)
            let isLast = slot == 4 || (base == 0 && slot == extra - 1)
            if isLast, (1 ... tailFold).contains(totalPages - end) { end = totalPages }
            result.append((cursor, end))
            cursor = end + 1
        }
        return result
    }

    static func normalize(_ plan: VQKhatmahPlan, today: String) -> VQKhatmahPlan {
        guard !plan.isPaused, plan.activeDateKey != today else { return plan }
        var next = plan
        next.activeDateKey = today
        next.dayStartPage = min(max(plan.currentPage, 1), totalPages)
        next.dayCompletedAll = false
        next.completedBlockTimestamps = [:]
        if let pending = next.pendingPace {
            if pending.isGentle { next.salahs = pending.resolveSalahs(next.salahs ?? []) }
            next.pace = pending
            next.pendingPace = nil
            next.paceFullDays = []
        }
        return next
    }

    private static func ranges(for plan: VQKhatmahPlan, today: String) -> [(Int, Int)] {
        let quota = dailyQuota(dayStartPage: plan.dayStartPage, pace: plan.pace, referenceKey: plan.activeDateKey.isEmpty ? today : plan.activeDateKey, targetKey: plan.targetEndDateKey)
        return pageRanges(dayStartPage: plan.dayStartPage, pace: plan.pace, style: plan.style, override: plan.pace == .targetDate ? quota.pages : nil)
    }

    /// Advances progress through `endPage`; wraps to page 1 after 604. Returns whether a Khatmah just completed.
    static func markCompleted(_ plan: VQKhatmahPlan, through endPage: Int, today: String, at date: Date = Date()) -> (VQKhatmahPlan, Bool) {
        guard !plan.isPaused else { return (plan, false) }
        var next = normalize(plan, today: today)
        guard !next.justCompletedKhatmah else { return (next, false) }
        let end = min(max(endPage, 1), totalPages)
        if end < next.currentPage, !next.dayCompletedAll { return (next, false) }
        let dayRanges = ranges(for: next, today: today)
        for (index, range) in dayRanges.enumerated() where range.1 <= end && next.completedBlockTimestamps[index] == nil {
            next.completedBlockTimestamps[index] = date
        }
        if end >= totalPages {
            next.currentPage = 1
            next.dayCompletedAll = true
            next.completedKhatmahCount += 1
            next.justCompletedKhatmah = true
            next.completedAt = date
            return (next, true)
        }
        next.currentPage = max(end + 1, next.currentPage)
        next.dayCompletedAll = !dayRanges.isEmpty && end >= dayRanges.last!.1
        if next.dayCompletedAll, !(next.paceFullDays ?? []).contains(today) {
            next.paceFullDays = Array(((next.paceFullDays ?? []) + [today]).suffix(60))
        }
        return (next, false)
    }

    /// Un-ticks a block of today: it and every later block become pending again and the plan
    /// resumes at the block's first page. Earlier blocks stay done.
    static func reopen(_ plan: VQKhatmahPlan, startPage: Int, slotIndex: Int, today: String) -> VQKhatmahPlan {
        var next = normalize(plan, today: today)
        guard !next.isPaused, !next.justCompletedKhatmah else { return next }
        next.currentPage = min(max(startPage, 1), totalPages)
        next.dayCompletedAll = false
        next.completedBlockTimestamps = next.completedBlockTimestamps.filter { $0.key < slotIndex }
        next.paceFullDays?.removeAll { $0 == today }
        return next
    }

    /// Smart Resume: only counts forward 1–2 page moves from the plan's cursor.
    static func sequentialTransition(_ plan: VQKhatmahPlan, from previousPage: Int, to newPage: Int, today: String) -> (VQKhatmahPlan, Bool) {
        guard !plan.isPaused else { return (plan, false) }
        let normalized = normalize(plan, today: today)
        guard !normalized.justCompletedKhatmah,
              (1 ... totalPages).contains(previousPage), (1 ... totalPages).contains(newPage),
              (1 ... 2).contains(newPage - previousPage),
              previousPage >= normalized.currentPage, previousPage <= normalized.currentPage + 1
        else { return (normalized, false) }
        return markCompleted(normalized, through: max(newPage - 1, previousPage), today: today)
    }

    static func reminderMinute(adhan: Int, iqamah: Int, buffer: Int) -> Int { ((adhan + iqamah + buffer) % 1440 + 1440) % 1440 }

    /// Gentle rollover message when a forward page swipe completes a block (or the day / Khatmah).
    static func swipeCompletionMessage(
        before: VQKhatmahPlan,
        after: VQKhatmahPlan,
        completedKhatmah: Bool,
        today: String
    ) -> String? {
        guard after != before else { return nil }
        if completedKhatmah { return "Khatmah completed" }
        let normalizedBefore = normalize(before, today: today)
        let finished = Set(after.completedBlockTimestamps.keys).subtracting(normalizedBefore.completedBlockTimestamps.keys)
        guard let slot = finished.max() else { return nil }
        let nameFor: (Int) -> String = { idx in
            after.style == .fiveSalah ? (after.salah(forBlock: idx)?.title ?? "Block") : "Daily Block"
        }
        let finishedName = nameFor(slot)
        let dayRanges = ranges(for: after, today: today)
        if after.dayCompletedAll {
            return "✓ \(finishedName) done · Today’s plan complete"
        } else if slot + 1 < dayRanges.count {
            let nextRange = dayRanges[slot + 1]
            let nextPages = nextRange.0 == nextRange.1 ? "Page \(nextRange.0)" : "Pages \(nextRange.0)–\(nextRange.1)"
            return "✓ \(finishedName) done · Keep going for \(nameFor(slot + 1)) (\(nextPages))"
        } else {
            return "\(finishedName) marked as read"
        }
    }

    static func day(for raw: VQKhatmahPlan, settings: VQPrayerSettings, now: Date = Date()) -> VQKhatmahDay {
        let today = dateKey(now)
        let plan = normalize(raw, today: today)
        let reference = plan.activeDateKey.isEmpty ? today : plan.activeDateKey
        let quota = dailyQuota(dayStartPage: plan.dayStartPage, pace: plan.pace, referenceKey: reference, targetKey: plan.targetEndDateKey)
        let dayRanges = plan.dayCompletedAll && plan.justCompletedKhatmah ? [] : ranges(for: plan, today: today)
        let schedule = settings.schedule(for: now)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        let tomorrowSchedule = settings.schedule(for: tomorrow)
        let nowMinutes = Calendar.current.component(.hour, from: now) * 60 + Calendar.current.component(.minute, from: now)

        let blocks: [VQKhatmahBlock] = dayRanges.enumerated().map { index, range in
            let prayer = plan.style == .fiveSalah ? plan.salah(forBlock: index) : settings.dailyAnchor
            let adhan = settings.prayerTimesEnabled ? prayer.map { schedule.minutes(for: $0) } : nil
            let reminder: Int? = {
                if let prayer, let adhan { return reminderMinute(adhan: adhan, iqamah: settings.iqamahMinutes(prayer), buffer: settings.salahBufferMinutes) }
                if plan.style == .singleDaily, settings.prayerTimesEnabled { return settings.dailyBlockMinutes(schedule) }
                return nil
            }()
            let completed = plan.dayCompletedAll || plan.currentPage > range.1
            let resume = !completed && (range.0 ... range.1).contains(plan.currentPage) ? plan.currentPage : range.0
            let startName = surahName(page: resume)
            let endName = surahName(page: range.1)
            return VQKhatmahBlock(
                slotIndex: index, prayer: prayer, startPage: range.0, endPage: range.1, isCompleted: completed,
                adhanMinutes: adhan, reminderMinutes: reminder,
                surahSpan: startName == endName ? startName : "\(startName) – \(endName)",
                resumePage: resume, completedAt: completed ? plan.completedBlockTimestamps[index] : nil
            )
        }

        let nextPending = blocks.first { !$0.isCompleted }
        let allDone = plan.dayCompletedAll || (!blocks.isEmpty && nextPending == nil)
        let readyNow = settings.prayerTimesEnabled && (nextPending?.reminderMinutes).map { nowMinutes >= $0 } == true
        let completedPages = plan.dayCompletedAll && plan.justCompletedKhatmah ? totalPages : min(max(plan.currentPage - 1, 0), totalPages)
        let remaining = completedPages >= totalPages ? 0 : totalPages - completedPages
        let estDays = remaining <= 0 ? 0 : max(1, Int((Double(remaining) / Double(max(1, quota.pages))).rounded(.up)))
        let finishKey = remaining <= 0 ? "" : addDays(today, allDone ? estDays : max(0, estDays - 1))
        let juz = min(max((max(min(max(plan.currentPage, 1), totalPages) - 2, 0)) / 20 + 1, 1), 30)
        let firstSalah = plan.readingSalahs.first ?? .fajr
        let tomorrowFajr: Int? = settings.prayerTimesEnabled ? (plan.style == .fiveSalah
            ? reminderMinute(adhan: tomorrowSchedule.minutes(for: firstSalah), iqamah: settings.iqamahMinutes(firstSalah), buffer: settings.salahBufferMinutes)
            : settings.dailyBlockMinutes(tomorrowSchedule)) : nil

        return VQKhatmahDay(
            plan: plan, blocks: blocks, completedPages: completedPages,
            progress: min(max(Double(completedPages) / Double(totalPages), 0), 1), currentJuz: juz,
            completedBlocksToday: blocks.filter(\.isCompleted).count, nextPending: nextPending,
            isAllTodayDone: allDone, isNextReadyNow: readyNow, estimatedDaysRemaining: estDays,
            tomorrowFajrReminderMinutes: tomorrowFajr, effectivePagesPerDay: quota.pages,
            tentativeFinishLabel: finishKey.isEmpty ? "" : finishLabel(finishKey), intenseDailyPages: quota.intense
        )
    }

    static func surahName(page: Int) -> String {
        VQQuranRepository.shared.page(page)?.firstVerse.sura.vqName ?? ""
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}

// MARK: - Store

@MainActor
final class VQKhatmahStore: ObservableObject {
    static let shared = VQKhatmahStore()

    @Published private(set) var plans: [VQKhatmahPlan] = []
    @Published private(set) var activePlanId: String?
    @Published var prayer = VQPrayerSettings() {
        didSet {
            persist()
            scheduleReminders()
            // Before Sleep opens after Isha for this city. Deferred: this can run while `shared` initialises.
            Task { @MainActor in VQNightRecitation.shared.scheduleReminders() }
        }
    }
    /// Set when a block finishes so the UI can celebrate "MashaAllah — Khatmah Complete!".
    @Published var khatmahJustCompleted = false

    private let fileURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("khatmah_plans.json")

    private struct Snapshot: Codable {
        var plans: [VQKhatmahPlan]
        var activePlanId: String?
        var prayer: VQPrayerSettings
        var prayerConfigured: Bool?
    }

    private var prayerConfigured = false

    private init() {
        if let data = try? Data(contentsOf: fileURL), let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) {
            plans = snapshot.plans
            activePlanId = snapshot.activePlanId
            // Before `prayer`: assigning a @Published property in init still runs its didSet, which
            // saves; saving before this flag was read wrote `false` and the next launch reset the city.
            prayerConfigured = snapshot.prayerConfigured ?? true
            prayer = snapshot.prayer
        }
        if !prayerConfigured { applyTimeZoneDefaults() }
    }

    /// First run: pick the nearest preset city for the device time zone (Android findPresetByTimeZone).
    private func applyTimeZoneDefaults() {
        let preset = VQPrayerTimes.presetForTimeZone(TimeZone.current.identifier)
        setCity(preset)
    }

    var activePlan: VQKhatmahPlan? { plans.first { $0.id == activePlanId } }
    var isActive: Bool { activePlan.map { !$0.isPaused } ?? false }

    func today(now: Date = Date()) -> VQKhatmahDay? {
        activePlan.map { VQKhatmahEngine.day(for: $0, settings: prayer, now: now) }
    }

    // MARK: Plans

    func createPlan(pace: VQKhatmahPace, style: VQKhatmahStyle, startPage: Int, name: String, targetEndDateKey: String, salahs: [VQPrayerSlot] = []) {
        let today = VQKhatmahEngine.dateKey()
        let resolvedName = name.trimmingCharacters(in: .whitespaces).isEmpty ? pace.defaultName(number: plans.count + 1) : name
        let start = min(max(startPage, 1), VQKhatmahEngine.totalPages)
        let target = pace == .targetDate && targetEndDateKey.isEmpty ? VQKhatmahEngine.addDays(today, 29) : targetEndDateKey
        let plan = VQKhatmahPlan(
            name: resolvedName, pace: pace, style: style, currentPage: start, dayStartPage: start,
            activeDateKey: today, targetEndDateKey: target, salahs: pace.isGentle ? pace.resolveSalahs(salahs) : nil
        )
        plans = plans.map { var p = $0; p.isPaused = true; return p } + [plan]
        activePlanId = plan.id
        commit()
        VQWidgetBridge.shared.offerAfterPlanCreated()
    }

    func switchTo(_ id: String) {
        let today = VQKhatmahEngine.dateKey()
        plans = plans.map { plan in
            var p = plan
            if plan.id == id {
                p.isPaused = false
                p = VQKhatmahEngine.normalize(p, today: today)
            } else {
                p.isPaused = true
            }
            return p
        }
        activePlanId = id
        commit()
    }

    func delete(_ id: String) {
        plans.removeAll { $0.id == id }
        if activePlanId == id { activePlanId = plans.first?.id }
        commit()
    }

    func pause() { updateActive { $0.isPaused = true } }

    func resume() {
        let today = VQKhatmahEngine.dateKey()
        updateActive {
            $0.isPaused = false
            if $0.activeDateKey.isEmpty { $0.activeDateKey = today }
            $0 = VQKhatmahEngine.normalize($0, today: today)
        }
    }

    func rename(_ name: String) {
        updateActive { plan in
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            plan.name = trimmed.isEmpty ? plan.pace.defaultName(number: 1) : trimmed
        }
    }

    func updatePace(_ pace: VQKhatmahPace, targetEndDateKey: String? = nil) {
        let today = VQKhatmahEngine.dateKey()
        updateActive {
            $0 = VQKhatmahEngine.normalize($0, today: today)
            if pace.isGentle { $0.salahs = pace.resolveSalahs($0.salahs ?? []) }
            if $0.pace != pace { $0.paceFullDays = [] }
            $0.pace = pace
            $0.pendingPace = nil
            $0.dayStartPage = min(max($0.currentPage, 1), VQKhatmahEngine.totalPages)
            $0.dayCompletedAll = false
            $0.completedBlockTimestamps = [:]
            if let targetEndDateKey { $0.targetEndDateKey = targetEndDateKey }
            else if pace == .targetDate, $0.targetEndDateKey.isEmpty { $0.targetEndDateKey = VQKhatmahEngine.addDays(today, 29) }
        }
    }

    // MARK: Step up ("a bit more")

    /// Days at today's pace that make the step-up worth offering.
    static let stepUpAfterDays = 7

    /// The next pace up the survey's ladder, offered on Today once the user has read their whole
    /// portion on `stepUpAfterDays` days at the current pace (any days, not a streak) and has
    /// finished today's. Never for "finish by a date", at the top of the ladder, after a Khatmah,
    /// while one is already scheduled, or within 30 days of "Not now".
    func stepUpOffer(_ day: VQKhatmahDay) -> VQKhatmahPace? {
        let plan = day.plan
        guard !plan.isPaused, !plan.justCompletedKhatmah, plan.pendingPace == nil, day.isAllTodayDone,
              (plan.paceFullDays?.count ?? 0) >= Self.stepUpAfterDays,
              (plan.stepUpSnoozedUntil ?? "") <= VQKhatmahEngine.dateKey(),
              let index = VQPlanSurvey.ladder.firstIndex(of: plan.pace),
              index + 1 < VQPlanSurvey.ladder.count
        else { return nil }
        return VQPlanSurvey.ladder[index + 1]
    }

    /// Today's portion is already read, so the new pace starts with tomorrow's.
    func scheduleStepUp(to pace: VQKhatmahPace) {
        updateActive { $0.pendingPace = pace }
        VQRouter.shared.showToast("From tomorrow: \(VQKhatmahStore.stepUpLabel(pace, style: activePlan?.style ?? .singleDaily))",
                                  action: VQToastAction(title: "Undo") { [weak self] in self?.updateActive { $0.pendingPace = nil } })
    }

    /// "2 pages a day", or "1 page after each Salah" for the fixed after-Salah paces.
    nonisolated static func stepUpLabel(_ pace: VQKhatmahPace, style: VQKhatmahStyle) -> String {
        if style == .fiveSalah, pace.pagesPerSalah > 0 {
            return "\(pace.pagesPerSalah) page\(pace.pagesPerSalah == 1 ? "" : "s") after each Salah"
        }
        return "\(pace.pagesPerDay) page\(pace.pagesPerDay == 1 ? "" : "s") a day"
    }

    func snoozeStepUp(days: Int = 30) {
        updateActive { $0.stepUpSnoozedUntil = VQKhatmahEngine.addDays(VQKhatmahEngine.dateKey(), days) }
    }

    /// Gentle paces: which Salahs to read after. Today's done blocks stay done; only their Salah changes.
    func updateSalahs(_ picks: [VQPrayerSlot]) {
        updateActive { $0.salahs = $0.pace.resolveSalahs(picks) }
    }

    func extendTarget(days: Int) {
        updateActive { plan in
            let base = plan.targetEndDateKey.isEmpty ? VQKhatmahEngine.dateKey() : plan.targetEndDateKey
            plan.targetEndDateKey = VQKhatmahEngine.addDays(base, days)
            plan.dayStartPage = plan.currentPage
            plan.completedBlockTimestamps = [:]
            plan.dayCompletedAll = false
        }
    }

    func updateStyle(_ style: VQKhatmahStyle) {
        let today = VQKhatmahEngine.dateKey()
        updateActive {
            $0 = VQKhatmahEngine.normalize($0, today: today)
            $0.style = style
            $0.dayStartPage = min(max($0.currentPage, 1), VQKhatmahEngine.totalPages)
            $0.dayCompletedAll = false
            $0.completedBlockTimestamps = [:]
        }
    }

    func jump(to page: Int) {
        let today = VQKhatmahEngine.dateKey()
        updateActive {
            let clamped = min(max(page, 1), VQKhatmahEngine.totalPages)
            $0.currentPage = clamped
            $0.dayStartPage = clamped
            $0.activeDateKey = today
            $0.dayCompletedAll = false
            $0.justCompletedKhatmah = false
            $0.completedBlockTimestamps = [:]
            $0.completedAt = nil
        }
    }

    func startNextDayEarly() {
        let today = VQKhatmahEngine.dateKey()
        updateActive {
            guard !$0.isPaused, !$0.justCompletedKhatmah else { return }
            $0.activeDateKey = today
            $0.dayStartPage = $0.currentPage
            $0.dayCompletedAll = false
            $0.completedBlockTimestamps = [:]
        }
    }

    /// Ticks a block (and any earlier pending ones). The plan screen confirms first and offers no
    /// Undo; the reader counts without asking, so it passes `offerUndo` for the "… · Undo" bar.
    func markDone(_ block: VQKhatmahBlock, offerUndo: Bool = false) {
        guard let before = activePlan else { return }
        markCompleted(through: block.endPage)
        guard offerUndo, activePlan != before else { return }
        showUndo(before, message: block.finishesKhatmah ? "Khatmah completed" : "\(block.shortName) marked as read")
    }

    /// "I already read …" in the earlier-blocks sheet: ticks every unread block before the target in
    /// one step, so it offers Undo like the reader ("Dhuhr and Asr marked as read · Undo").
    func markEarlierDone(_ prompt: VQKhatmahEarlierBlocksPrompt) {
        guard let before = activePlan else { return }
        markCompleted(through: prompt.lastUnreadBlock.endPage)
        guard activePlan != before else { return }
        showUndo(before, message: "\(prompt.earlierNames) marked as read")
    }

    /// Un-ticks a block (confirmed on the plan screen): it and later blocks become pending, reading
    /// resumes at its first page.
    func markNotDone(_ block: VQKhatmahBlock) {
        let today = VQKhatmahEngine.dateKey()
        updateActive { $0 = VQKhatmahEngine.reopen($0, startPage: block.startPage, slotIndex: block.slotIndex, today: today) }
    }

    /// Today's pending blocks before `block`: ticking `block` marks these as read too.
    func pendingBlocks(before block: VQKhatmahBlock) -> [VQKhatmahBlock] {
        (today()?.blocks ?? []).filter { $0.slotIndex < block.slotIndex && !$0.isCompleted }
    }

    /// Today's completed blocks after `block`: un-ticking `block` reopens these too.
    func completedBlocks(after block: VQKhatmahBlock) -> [VQKhatmahBlock] {
        (today()?.blocks ?? []).filter { $0.slotIndex > block.slotIndex && $0.isCompleted }
    }

    private func showUndo(_ before: VQKhatmahPlan, message: String) {
        VQRouter.shared.showToast(message, action: VQToastAction(title: "Undo") { [weak self] in
            self?.restore(before)
        })
    }

    /// Puts a plan back exactly as it was (Undo), including a Khatmah count raised by mistake.
    private func restore(_ plan: VQKhatmahPlan) {
        guard plans.contains(where: { $0.id == plan.id }) else { return }
        khatmahJustCompleted = false
        replace(plan)
    }

    /// Reader page swipe hook (Smart Resume).
    func recordPageTransition(from previous: Int, to next: Int) {
        guard let plan = activePlan, !plan.isPaused else { return }
        let today = VQKhatmahEngine.dateKey()
        let (updated, completed) = VQKhatmahEngine.sequentialTransition(plan, from: previous, to: next, today: today)
        guard updated != plan else { return }
        let before = VQKhatmahEngine.normalize(plan, today: today)
        replace(updated)
        if completed { khatmahJustCompleted = true }
        afterReading(before: before, after: updated)
        // Pages inside a block count silently; a swipe that finishes a block was counted by the app,
        // so it gets a gentle encouragement + Undo bar.
        if let message = VQKhatmahEngine.swipeCompletionMessage(before: plan, after: updated, completedKhatmah: completed, today: today) {
            showUndo(plan, message: message)
        }
    }

    func acknowledgeCompletion() {
        let today = VQKhatmahEngine.dateKey()
        khatmahJustCompleted = false
        updateActive {
            $0.justCompletedKhatmah = false
            $0.currentPage = 1
            $0.dayStartPage = 1
            $0.activeDateKey = today
            $0.dayCompletedAll = false
            $0.completedBlockTimestamps = [:]
            $0.completedAt = nil
        }
    }

    private func markCompleted(through page: Int) {
        guard let plan = activePlan else { return }
        let today = VQKhatmahEngine.dateKey()
        let (updated, completed) = VQKhatmahEngine.markCompleted(plan, through: page, today: today)
        replace(updated)
        if completed { khatmahJustCompleted = true }
        afterReading(before: VQKhatmahEngine.normalize(plan, today: today), after: updated)
    }

    /// A finished block makes today a day with the Qur'an; finishing the whole day (not the
    /// Khatmah, which has its own celebration) opens the "Alhamdulillah" sheet.
    private func afterReading(before: VQKhatmahPlan, after: VQKhatmahPlan) {
        guard after.completedBlockTimestamps.count > before.completedBlockTimestamps.count || after.dayCompletedAll else { return }
        VQQuranDays.shared.markToday()
        let readThrough = after.justCompletedKhatmah ? VQKhatmahEngine.totalPages : after.currentPage - 1
        if readThrough >= before.currentPage {
            VQQuranDays.shared.recordPlanPages(before.currentPage ... readThrough)
        }
        guard !before.dayCompletedAll, after.dayCompletedAll, !after.justCompletedKhatmah else { return }
        let lastPage = max(after.dayStartPage, after.currentPage - 1)
        let repository = VQQuranRepository.shared
        let verses = (after.dayStartPage ... lastPage).flatMap { repository.page($0)?.verses ?? [] }
        guard !verses.isEmpty else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600)) // after the "… marked as read" toast or sheet change
            VQRouter.shared.sheet = .dayComplete(verses)
        }
    }

    private func updateActive(_ change: (inout VQKhatmahPlan) -> Void) {
        guard var plan = activePlan else { return }
        change(&plan)
        replace(plan)
    }

    private func replace(_ plan: VQKhatmahPlan) {
        guard let index = plans.firstIndex(where: { $0.id == plan.id }) else { return }
        plans[index] = plan
        commit()
    }

    private func commit() {
        persist()
        scheduleReminders()
    }

    // MARK: Prayer settings

    func setCity(_ preset: VQCityPreset) {
        VQPrayerLocation.shared.cityChosenManually()
        prayerConfigured = true
        var next = prayer
        next.cityName = preset.name
        next.latitude = preset.latitude
        next.longitude = preset.longitude
        next.timeZoneId = preset.timeZoneId
        next.method = preset.method
        next.madhab = preset.madhab
        prayer = next
    }

    func setDetectedLocation(_ location: CLLocation, placeName: String?) {
        prayerConfigured = true
        var next = prayer
        next.cityName = VQPrayerLocation.placeLabel(
            name: placeName, latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        next.latitude = location.coordinate.latitude
        next.longitude = location.coordinate.longitude
        next.timeZoneId = TimeZone.current.identifier
        next.method = VQPrayerTimes.suggestMethod(latitude: next.latitude, longitude: next.longitude, timeZoneId: next.timeZoneId)
        prayer = next
    }

    /// Masjid +20 / Quick +10 / Home +5 (Maghrib gets half, min 3).
    func setIqamahPreset(_ base: Int) {
        let safe = min(max(base, 0), 45)
        let maghrib = safe <= 5 ? safe : min(max(safe / 2, 3), 20)
        prayer.iqamah = Dictionary(uniqueKeysWithValues: VQPrayerSlot.allCases.map { ($0, $0 == .maghrib ? maghrib : safe) })
    }

    var iqamahPreset: Int? {
        let base = prayer.iqamah[.fajr]
        return [20, 10, 5].first { $0 == base }
    }

    private func persist() {
        let snapshot = Snapshot(plans: plans, activePlanId: activePlanId, prayer: prayer, prayerConfigured: prayerConfigured)
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(snapshot).write(to: fileURL, options: .atomic)
    }

    // MARK: Reminders (Android ReelsKhatmahReminderManager)

    static let notificationPrefix = "vq.khatmah."
    private static let reminderPrefix = notificationPrefix

    func setRemindersEnabled(_ enabled: Bool) async -> Bool {
        if enabled {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            guard granted else { return false }
        }
        prayer.postSalahRemindersEnabled = enabled
        if enabled { prayer.prayerTimesEnabled = true }
        return true
    }

    /// Schedules today's remaining and tomorrow's post-Salah cues; skips blocks already read.
    func scheduleReminders(now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        Task {
            let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.reminderPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: pending)
            guard prayer.postSalahRemindersEnabled, let plan = activePlan, !plan.isPaused else { return }

            for dayOffset in 0 ... 1 {
                guard let date = Calendar.current.date(byAdding: .day, value: dayOffset, to: now) else { continue }
                var dayPlan = plan
                if dayOffset == 1 {
                    // Tomorrow starts where today's plan will leave off.
                    dayPlan.activeDateKey = ""
                }
                let day = VQKhatmahEngine.day(for: dayPlan, settings: prayer, now: dayOffset == 0 ? now : Calendar.current.startOfDay(for: date))
                for block in day.blocks where !block.isCompleted {
                    guard let minutes = block.reminderMinutes else { continue }
                    var parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
                    parts.hour = minutes / 60
                    parts.minute = minutes % 60
                    guard let fire = Calendar.current.date(from: parts), fire > now else { continue }
                    let content = UNMutableNotificationContent()
                    content.title = block.prayer.map { "After \($0.title) · \(block.pagesLabel)" } ?? "Daily Reading Block · \(block.pagesLabel)"
                    content.body = "\(block.surahSpan) · Juz' \(day.currentJuz) · Page \(block.resumePage) of 604"
                    if dayOffset == 0, let milestone = VQMilestones.line(for: day) { content.body += "\n\(milestone)" }
                    let showHasanat = UserDefaults.standard.object(forKey: VQHasanat.showKey) as? Bool ?? true
                    content.body += "\n" + VQMotivation.reminderLine(for: block, day: day, showHasanat: showHasanat)
                    content.sound = .default
                    content.userInfo = ["vqPage": block.resumePage]
                    let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                    try? await center.add(UNNotificationRequest(identifier: "\(Self.reminderPrefix)\(dayOffset)-\(block.slotIndex)", content: content, trigger: trigger))
                }
            }
        }
    }
}
