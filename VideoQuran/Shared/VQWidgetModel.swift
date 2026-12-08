//
//  VQWidgetModel.swift
//  VideoQuran + VideoQuranWidgets
//
//  What the Home Screen / Lock Screen widgets show, shared by the app and the widget extension.
//  The app writes a small snapshot of its state (prayer location, today's and tomorrow's reading
//  blocks, Before Sleep settings, last-read page) to the App Group; the widget computes prayer
//  times and the Before Sleep window itself, so it stays right at every hour without the app.
//  Android: ReelsTodayWidget.
//

import Foundation

enum VQWidgetShared {
    static let appGroup = "group.com.quran.video"
    static let todayKind = "VQTodayWidget"
    static let prayerKind = "VQNextPrayerWidget"
    static let prayerTimesKind = "VQPrayerTimesWidget"
    static let recitationsKind = "VQRecitationsWidget"
    static let dailyAyahKind = "VQDailyAyahWidget"
    static let journeyKind = "VQJourneyWidget"
    private static let snapshotKey = "vq.widget.snapshot"

    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func load() -> VQWidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(VQWidgetSnapshot.self, from: data)
    }

    /// Stores the snapshot; returns true when it changed (so the widgets need a reload).
    @discardableResult
    static func save(_ snapshot: VQWidgetSnapshot) -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(snapshot), let defaults else { return false }
        if defaults.data(forKey: snapshotKey) == data { return false }
        defaults.set(data, forKey: snapshotKey)
        return true
    }
}

/// Links the widgets open (handled by VQWidgetBridge.open in the app).
enum VQWidgetLink {
    static let scheme = "videoquran"
    static let plan = URL(string: "videoquran://plan")!
    static let night = URL(string: "videoquran://night")!
    static let prayers = URL(string: "videoquran://prayers")!
    static let journey = URL(string: "videoquran://journey")!
    static func dailyAyah(sura: Int, startAyah: Int, endAyah: Int) -> URL {
        URL(string: "videoquran://daily-ayah?sura=\(sura)&start=\(startAyah)&end=\(endAyah)")!
    }
    static func read(page: Int) -> URL { URL(string: "videoquran://read?page=\(page)")! }
    static func protection(morning: Bool) -> URL { URL(string: "videoquran://protection?period=\(morning ? "morning" : "evening")")! }
    /// Plays a recitation routine: night, protection, ruqyah, or a My routines id.
    static func recite(_ id: String) -> URL {
        var parts = URLComponents()
        parts.scheme = scheme
        parts.host = "recite"
        parts.queryItems = [URLQueryItem(name: "id", value: id)]
        return parts.url ?? night
    }
}

enum VQDayKey {
    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    static func minutes(_ date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    /// `minutes` after the start of `day` (may run past midnight).
    static func date(on day: Date, minutes: Int, calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: day).addingTimeInterval(TimeInterval(minutes * 60))
    }

    static func adding(days: Int, to date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date.addingTimeInterval(TimeInterval(days * 86_400))
    }
}

/// The Before Sleep window (shared with VQNightRecitation so app and widget agree).
enum VQNightWindow {
    static let fallbackIsha = 20 * 60
    static let fallbackFajr = 5 * 60

    /// The night (keyed by its evening's date) that `minutes` falls in, or nil outside the window.
    static func nightKey(minutes: Int, opensAt: Int, fajr: Int, today: String, yesterday: String) -> String? {
        if opensAt >= fajr {
            if minutes >= opensAt { return today }
            return minutes < fajr ? yesterday : nil
        }
        // Opens after midnight: the night still belongs to the previous evening.
        return minutes >= opensAt && minutes < fajr ? yesterday : nil
    }
}

struct VQWidgetSnapshot: Codable, Equatable {
    struct Prayer: Codable, Equatable {
        var cityName: String
        var latitude: Double
        var longitude: Double
        var method: VQCalcMethod
        var madhab: VQAsrMadhab
    }

    struct Block: Codable, Equatable {
        var slotIndex: Int
        var prayer: VQPrayerSlot?
        var startPage: Int
        var endPage: Int
        var resumePage: Int
        var surahSpan: String
        var isCompleted: Bool
        /// When the block is due (after the Salah + iqamah + buffer), minutes of day.
        var reminderMinutes: Int?

        var title: String { prayer.map { "After \($0.title)" } ?? "Daily Block" }
        var pagesLabel: String { startPage == endPage ? "Page \(startPage)" : "Pages \(startPage)–\(endPage)" }
        var shortPages: String { startPage == endPage ? "p. \(startPage)" : "p. \(startPage)–\(endPage)" }
    }

    struct PlanDay: Codable, Equatable {
        var dateKey: String
        var blocks: [Block]
        var allDone: Bool
    }

    struct Plan: Codable, Equatable {
        var name: String
        var currentPage: Int
        var currentJuz: Int
        var completedPages: Int
        var isPaused: Bool
        /// Today and tomorrow (tomorrow assumes nothing more is read today).
        var days: [PlanDay]
    }

    struct Night: Codable, Equatable {
        var enabled: Bool
        var afterIsha: Bool
        var bufferMinutes: Int
        var fixedMinutes: Int
        var completedNightKey: String?
        var hiddenNightKey: String?
        var recitationCount: Int
        var totalMinutes: Int
    }

    /// Morning & Evening Protection (VQProtection): the widget works out Fajr–Dhuhr and Asr–Isha itself.
    struct Protection: Codable, Equatable {
        var enabled: Bool
        /// "2026-12-06:morning" keys recited (the app keeps the last few).
        var completedKeys: [String]
        var hiddenKey: String?
        /// "Ayat al-Kursi & the three Quls".
        var summary: String
        var totalMinutes: Int

        /// The same fallback times as VQProtection, for a location without prayer times.
        static let fallback = (fajr: 5 * 60, dhuhr: 12 * 60, asr: 15 * 60 + 30, isha: 20 * 60)
    }

    /// A row of the Recitations widget (the app's Recitations card: My routines, then the presets).
    struct Recitation: Codable, Equatable, Identifiable {
        enum Kind: String, Codable { case night, protection, ruqyah, custom }
        /// "night", "protection", "ruqyah", or a My routines id.
        var id: String
        var kind: Kind
        var title: String
        /// "3 recitations · ~6 min".
        var detail: String
        var minutes: Int

        var icon: String {
            switch kind {
            case .night: "moon.stars.fill"
            case .protection: "sunrise.fill"
            case .ruqyah: "hands.sparkles.fill"
            case .custom: "list.bullet.rectangle.fill"
            }
        }
    }

    struct LastRead: Codable, Equatable {
        var page: Int
        var surahName: String
    }

    struct DailyAyah: Codable, Equatable {
        var sura: Int
        var startAyah: Int
        var endAyah: Int
        var surahName: String
        var reference: String
        var arabic: String
        var translation: String
    }

    struct Journey: Codable, Equatable {
        var totalDays: Int
        var todayMinutes: Int
        var dailyGoalMinutes: Int
        var weekActive: [Bool]
        var weekLabels: [String]
        var surahsCount: Int
        var milestoneLine: String?
        var todayIndex: Int? = nil
        var totalMinutes: Int? = nil
        var khatmahCompletedPages: Int? = nil
        var khatmahTotalPages: Int? = nil
        var khatmahJuz: Int? = nil
    }

    var prayer: Prayer
    var plan: Plan?
    var night: Night
    var lastRead: LastRead?
    /// Hijri date shift in days (nil in snapshots written before it existed).
    var hijriOffset: Int? = nil
    /// Morning & Evening (nil in snapshots written before it existed).
    var protection: Protection? = nil
    /// Recitations widget rows (nil in snapshots written before it existed).
    var recitations: [Recitation]? = nil
    /// Today's Daily Ayah (nil in snapshots written before it existed).
    var dailyAyah: DailyAyah? = nil
    /// My Qur'an Journey summary (nil in snapshots written before it existed).
    var journey: Journey? = nil

    static let fallbackDailyAyah = DailyAyah(
        sura: 94,
        startAyah: 5,
        endAyah: 6,
        surahName: "Ash-Sharh",
        reference: "94:5–6",
        arabic: "فَإِنَّ مَعَ ٱلْعُسْرِ يُسْرًا ۝ إِنَّ مَعَ ٱلْعُسْرِ يُسْرًا",
        translation: "For indeed, with hardship will be ease."
    )

    static let fallbackJourney = Journey(
        totalDays: 0,
        todayMinutes: 0,
        dailyGoalMinutes: 15,
        weekActive: [false, false, false, false, false, false, false],
        weekLabels: ["M", "T", "W", "T", "F", "S", "S"],
        surahsCount: 0,
        milestoneLine: nil
    )

    /// Before the app has written them: the three presets with their default sizes.
    static let fallbackRecitations: [Recitation] = [
        Recitation(id: "night", kind: .night, title: "Before Sleep", detail: "5 recitations · ~18 min", minutes: 18),
        Recitation(id: "protection", kind: .protection, title: "Morning & Evening", detail: "Kursi & Quls · ~4 min", minutes: 4),
        Recitation(id: "ruqyah", kind: .ruqyah, title: "Ruqyah", detail: "4 recitations · ~8 min", minutes: 8),
    ]

    /// Before the app has written anything: the city the app would pick for this time zone.
    static var fallback: VQWidgetSnapshot {
        let preset = VQPrayerTimes.presetForTimeZone(TimeZone.current.identifier)
        return VQWidgetSnapshot(
            prayer: Prayer(cityName: preset.name, latitude: preset.latitude, longitude: preset.longitude, method: preset.method, madhab: preset.madhab),
            plan: nil,
            night: Night(enabled: true, afterIsha: true, bufferMinutes: 60, fixedMinutes: 22 * 60, completedNightKey: nil, hiddenNightKey: nil, recitationCount: 5, totalMinutes: 18),
            lastRead: nil
        )
    }

    /// Widget gallery preview: a plan in progress.
    static var preview: VQWidgetSnapshot {
        var snapshot = fallback
        let today = VQDayKey.key(Date())
        snapshot.plan = Plan(
            name: "30-Day Khatmah", currentPage: 13, currentJuz: 1, completedPages: 12, isPaused: false,
            days: [PlanDay(dateKey: today, blocks: [
                Block(slotIndex: 0, prayer: .fajr, startPage: 5, endPage: 8, resumePage: 5, surahSpan: "Al-Baqarah", isCompleted: true, reminderMinutes: 5 * 60 + 30),
                Block(slotIndex: 1, prayer: .dhuhr, startPage: 9, endPage: 12, resumePage: 9, surahSpan: "Al-Baqarah", isCompleted: true, reminderMinutes: 12 * 60 + 30),
                Block(slotIndex: 2, prayer: .asr, startPage: 13, endPage: 16, resumePage: 13, surahSpan: "Al-Baqarah", isCompleted: false, reminderMinutes: nil),
                Block(slotIndex: 3, prayer: .maghrib, startPage: 17, endPage: 20, resumePage: 17, surahSpan: "Al-Baqarah", isCompleted: false, reminderMinutes: 18 * 60 + 15),
                Block(slotIndex: 4, prayer: .isha, startPage: 21, endPage: 24, resumePage: 21, surahSpan: "Al-Baqarah", isCompleted: false, reminderMinutes: 20 * 60),
            ], allDone: false)]
        )
        return snapshot
    }
}

// MARK: - What to show at a moment

struct VQWidgetState {
    struct PrayerTime: Identifiable {
        let slot: VQPrayerSlot
        let date: Date
        var id: VQPrayerSlot { slot }
    }

    enum Focus {
        /// Before Sleep window is open and not yet recited or hidden.
        case night(count: Int, minutes: Int)
        /// Morning (Fajr–Dhuhr) or Evening (Asr–Isha) Protection is open and not yet recited or hidden.
        case protection(morning: Bool, summary: String, minutes: Int)
        /// The next reading block; `readyAt` is nil when it is due now.
        case block(VQWidgetSnapshot.Block, readyAt: Date?)
        case planDone(pagesToday: Int)
        /// The app hasn't been opened for days: continue the plan from its page.
        case planContinue(page: Int)
        case continueReading(VQWidgetSnapshot.LastRead)
        case startPlan
    }

    let date: Date
    let cityName: String
    let times: [PrayerTime]
    let next: PrayerTime
    let previous: Date
    let focus: Focus
    let juz: Int?
    let completedPages: Int?

    var link: URL {
        switch focus {
        case .night: VQWidgetLink.night
        case .protection(let morning, _, _): VQWidgetLink.protection(morning: morning)
        case .block, .planDone, .planContinue, .startPlan: VQWidgetLink.plan
        case .continueReading(let last): VQWidgetLink.read(page: last.page)
        }
    }

    static func make(_ snapshot: VQWidgetSnapshot, at date: Date, calendar: Calendar = .current) -> VQWidgetState {
        let prayer = snapshot.prayer
        func schedule(_ day: Date) -> VQDailyPrayerSchedule {
            VQPrayerTimes.schedule(
                for: day, latitude: prayer.latitude, longitude: prayer.longitude, timeZone: calendar.timeZone,
                method: prayer.method, madhab: prayer.madhab
            )
        }
        func times(_ day: Date) -> [PrayerTime] {
            let s = schedule(day)
            return VQPrayerSlot.allCases.map { PrayerTime(slot: $0, date: VQDayKey.date(on: day, minutes: s.minutes(for: $0), calendar: calendar)) }
        }
        let today = times(date)
        let tomorrow = times(VQDayKey.adding(days: 1, to: date, calendar: calendar))
        let yesterday = times(VQDayKey.adding(days: -1, to: date, calendar: calendar))
        let next = (today + tomorrow).first { $0.date > date } ?? tomorrow[0]
        let previous = (yesterday + today).last { $0.date <= date }?.date ?? date.addingTimeInterval(-3600)

        let todaySchedule = schedule(date)
        let minutes = VQDayKey.minutes(date, calendar: calendar)
        let todayKey = VQDayKey.key(date, calendar: calendar)

        // Before Sleep comes first while it is open (it is time-bound, like on Home).
        let night = snapshot.night
        if night.enabled {
            let isha = todaySchedule.isha > 0 ? todaySchedule.isha : VQNightWindow.fallbackIsha
            let fajr = todaySchedule.fajr > 0 ? todaySchedule.fajr : VQNightWindow.fallbackFajr
            let opensAt = night.afterIsha ? min(isha + night.bufferMinutes, 24 * 60 - 1) : night.fixedMinutes
            let key = VQNightWindow.nightKey(
                minutes: minutes, opensAt: opensAt, fajr: fajr, today: todayKey,
                yesterday: VQDayKey.key(VQDayKey.adding(days: -1, to: date, calendar: calendar), calendar: calendar)
            )
            if let key, key != night.completedNightKey, key != night.hiddenNightKey {
                return VQWidgetState(
                    date: date, cityName: prayer.cityName, times: today, next: next, previous: previous,
                    focus: .night(count: night.recitationCount, minutes: night.totalMinutes),
                    juz: snapshot.plan?.currentJuz, completedPages: snapshot.plan?.completedPages
                )
            }
        }

        // Then Morning & Evening Protection while its window is open (time-bound too; the two never
        // overlap Before Sleep, which opens after Isha and closes at Fajr).
        if let protection = snapshot.protection, protection.enabled {
            let fallback = VQWidgetSnapshot.Protection.fallback
            let fajr = todaySchedule.fajr > 0 ? todaySchedule.fajr : fallback.fajr
            let dhuhr = todaySchedule.dhuhr > 0 ? todaySchedule.dhuhr : fallback.dhuhr
            let asr = todaySchedule.asr > 0 ? todaySchedule.asr : fallback.asr
            let isha = todaySchedule.isha > 0 ? todaySchedule.isha : fallback.isha
            let morning: Bool? = minutes >= fajr && minutes < dhuhr ? true : minutes >= asr && minutes < isha ? false : nil
            if let morning {
                let key = "\(todayKey):\(morning ? "morning" : "evening")"
                if !protection.completedKeys.contains(key), key != protection.hiddenKey {
                    return VQWidgetState(
                        date: date, cityName: prayer.cityName, times: today, next: next, previous: previous,
                        focus: .protection(morning: morning, summary: protection.summary, minutes: protection.totalMinutes),
                        juz: snapshot.plan?.currentJuz, completedPages: snapshot.plan?.completedPages
                    )
                }
            }
        }

        let focus: Focus
        if let plan = snapshot.plan, !plan.isPaused {
            if let day = plan.days.first(where: { $0.dateKey == todayKey }) {
                if day.allDone || day.blocks.allSatisfy(\.isCompleted) {
                    focus = .planDone(pagesToday: day.blocks.reduce(0) { $0 + $1.endPage - $1.startPage + 1 })
                } else {
                    let block = day.blocks.first { !$0.isCompleted }!
                    let readyAt = block.reminderMinutes.map { VQDayKey.date(on: date, minutes: $0, calendar: calendar) }
                    focus = .block(block, readyAt: readyAt.flatMap { $0 > date ? $0 : nil })
                }
            } else {
                focus = .planContinue(page: plan.currentPage)
            }
        } else if let last = snapshot.lastRead {
            focus = .continueReading(last)
        } else {
            focus = .startPlan
        }
        return VQWidgetState(
            date: date, cityName: prayer.cityName, times: today, next: next, previous: previous, focus: focus,
            juz: snapshot.plan?.currentJuz, completedPages: snapshot.plan?.completedPages
        )
    }

    /// Moments within `hours` after `start` when what the widget shows changes: each prayer,
    /// each block becoming due, Before Sleep opening, and midnight.
    static func changeDates(_ snapshot: VQWidgetSnapshot, from start: Date, hours: Int = 24, calendar: Calendar = .current) -> [Date] {
        let end = start.addingTimeInterval(TimeInterval(hours * 3600))
        var dates: [Date] = []
        for offset in 0 ... 2 {
            let day = VQDayKey.adding(days: offset, to: start, calendar: calendar)
            let s = VQPrayerTimes.schedule(
                for: day, latitude: snapshot.prayer.latitude, longitude: snapshot.prayer.longitude,
                timeZone: calendar.timeZone, method: snapshot.prayer.method, madhab: snapshot.prayer.madhab
            )
            var minutes = VQPrayerSlot.allCases.map { s.minutes(for: $0) } + [0]
            if snapshot.night.enabled {
                minutes.append(snapshot.night.afterIsha ? min(s.isha + snapshot.night.bufferMinutes, 24 * 60 - 1) : snapshot.night.fixedMinutes)
            }
            let key = VQDayKey.key(day, calendar: calendar)
            if let blocks = snapshot.plan?.days.first(where: { $0.dateKey == key })?.blocks {
                minutes += blocks.compactMap(\.reminderMinutes)
            }
            dates += minutes.map { VQDayKey.date(on: day, minutes: $0, calendar: calendar) }
        }
        return Array(Set(dates.filter { $0 > start && $0 <= end })).sorted()
    }
}
