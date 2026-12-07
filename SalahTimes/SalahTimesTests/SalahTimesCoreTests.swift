//
//  SalahTimesCoreTests.swift
//  SalahTimesTests
//

import XCTest
@testable import SalahTimes

final class SalahTimesCoreTests: XCTestCase {

    func testRiyadhDecemberPrayerTimesAreOrderedAndReasonable() {
        let schedule = PrayerTimeCalculator.calculateDailySchedule(
            year: 2026,
            month1Based: 12,
            dayOfMonth: 7,
            latitude: 24.7136,
            longitude: 46.6753,
            timeZoneOffsetHours: 3.0,
            method: .ummAlQura,
            madhab: .shafi
        )

        XCTAssertLessThan(schedule.fajrMinutes, schedule.sunriseMinutes)
        XCTAssertLessThan(schedule.sunriseMinutes, schedule.dhuhrMinutes)
        XCTAssertLessThan(schedule.dhuhrMinutes, schedule.asrMinutes)
        XCTAssertLessThan(schedule.asrMinutes, schedule.maghribMinutes)
        XCTAssertLessThan(schedule.maghribMinutes, schedule.ishaMinutes)

        // Umm Al-Qura Isha is 90 minutes after Maghrib
        XCTAssertEqual(schedule.ishaMinutes - schedule.maghribMinutes, 90)

        // Sanity check around Riyadh winter times
        XCTAssertTrue((290 ... 315).contains(schedule.fajrMinutes))
        XCTAssertTrue((695 ... 715).contains(schedule.dhuhrMinutes))
        XCTAssertTrue((1015 ... 1035).contains(schedule.maghribMinutes))
    }

    func testHanafiAsrIsLaterThanShafiAsr() {
        let shafi = PrayerTimeCalculator.calculateDailySchedule(
            year: 2026, month1Based: 6, dayOfMonth: 15,
            latitude: 24.7136, longitude: 46.6753, timeZoneOffsetHours: 3.0,
            method: .ummAlQura, madhab: .shafi
        )
        let hanafi = PrayerTimeCalculator.calculateDailySchedule(
            year: 2026, month1Based: 6, dayOfMonth: 15,
            latitude: 24.7136, longitude: 46.6753, timeZoneOffsetHours: 3.0,
            method: .ummAlQura, madhab: .hanafi
        )
        XCTAssertGreaterThan(hanafi.asrMinutes, shafi.asrMinutes + 30)
    }

    func testBuildRowCountdownsMarksNextUpcomingPrayer() {
        let schedule = DailyPrayerSchedule(
            fajrMinutes: 300,
            sunriseMinutes: 380,
            dhuhrMinutes: 705,
            asrMinutes: 885,
            maghribMinutes: 1025,
            ishaMinutes: 1115
        )
        let rows = PrayerTimeCalculator.buildRowCountdowns(today: schedule, tomorrow: schedule, nowMinutesOfDay: 85)
        XCTAssertEqual(rows.first(where: \.isNext)?.slot, .fajr)
        XCTAssertEqual(rows.first(where: { $0.slot == .fajr })?.minutesUntil, 215)
    }

    func testQiblaBearingsFromRiyadhAndNewYork() {
        let riyadh = QiblaCalculator.bearingDegrees(latitude: 24.7136, longitude: 46.6753)
        XCTAssertLessThan(abs(riyadh - 244.0), 2.5)

        let nyc = QiblaCalculator.bearingDegrees(latitude: 40.7128, longitude: -74.0060)
        XCTAssertLessThan(abs(nyc - 58.5), 2.0)
    }

    func testHijriConversionOffsetAndFullRamadanLabel() {
        let base = HijriCalendarHelper.gregorianToHijri(year: 2026, month1Based: 12, day: 7, offsetDays: 0)
        let shifted = HijriCalendarHelper.gregorianToHijri(year: 2026, month1Based: 12, day: 7, offsetDays: 1)

        XCTAssertEqual(base.year, 1448)
        XCTAssertTrue((1 ... 12).contains(base.month1Based))
        XCTAssertTrue((1 ... 30).contains(base.day))
        XCTAssertNotEqual(shifted, base)

        // Never abbreviate Ramadan to "Ram"
        let ramadanLabel = HijriCalendarHelper.hijriCalendarCellMonthName(9, locale: Locale(identifier: "en"))
        XCTAssertEqual(ramadanLabel, "Ramadan")
    }

    func testNotificationSchedulerRespectsMuteAndCapsAtMaxRequests() {
        let baseSettings = PrayerSettings(
            cityName: "Riyadh",
            latitude: 24.7136,
            longitude: 46.6753,
            timeZoneId: "Asia/Riyadh",
            isFromDevice: false,
            autoUpdateLocation: false,
            calcMethod: .ummAlQura,
            asrMadhab: .shafi,
            hijriOffsetDays: 0,
            notificationsEnabled: true,
            mutedPrayers: [],
            iqamaEnabled: true,
            iqamaMinutes: Dictionary(uniqueKeysWithValues: PrayerSlot.obligatorySlots.map { ($0, $0.defaultIqamaMinutes) }),
            soundEnabled: true,
            language: .english,
            themeMode: .dark
        )

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Riyadh")!
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 1, minute: 25))!

        let events = PrayerNotificationScheduler.buildUpcomingEvents(settings: baseSettings, now: now, days: 10)
        XCTAssertLessThanOrEqual(events.count, PrayerNotificationScheduler.maxScheduledRequests)
        XCTAssertEqual(events.first?.slot, .fajr)
        XCTAssertEqual(events.first?.isIqama, false)

        // Muting Fajr skips straight to Dhuhr
        var mutedSettings = baseSettings
        mutedSettings.mutedPrayers = [.fajr]
        let mutedEvents = PrayerNotificationScheduler.buildUpcomingEvents(settings: mutedSettings, now: now, days: 5)
        XCTAssertEqual(mutedEvents.first?.slot, .dhuhr)
        XCTAssertFalse(mutedEvents.contains(where: { $0.slot == .fajr }))
    }
}
