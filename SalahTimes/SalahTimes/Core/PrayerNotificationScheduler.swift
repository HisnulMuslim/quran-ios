//
//  PrayerNotificationScheduler.swift
//  SalahTimes
//

import Foundation
import UserNotifications

struct ScheduledPrayerEvent: Equatable {
    let identifier: String
    let slot: PrayerSlot
    let isIqama: Bool
    let fireDate: Date
    let minutesOfDay: Int
}

enum PrayerNotificationScheduler {
    static let maxScheduledRequests = 60
    private static let idPrefix = "salahtimes_"

    /// Builds a rolling multi-day list of upcoming Prayer and (optionally) Iqama events,
    /// respecting muted prayers and capped at `maxScheduledRequests` (safely below iOS's 64 limit).
    static func buildUpcomingEvents(
        settings: PrayerSettings,
        now: Date = Date(),
        days: Int = 5
    ) -> [ScheduledPrayerEvent] {
        guard settings.notificationsEnabled else { return [] }

        let tz = settings.timeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        var events: [ScheduledPrayerEvent] = []
        let startOfToday = cal.startOfDay(for: now)

        for dayOffset in 0 ..< days {
            guard let dayDate = cal.date(byAdding: .day, value: dayOffset, to: startOfToday) else { continue }
            let comps = cal.dateComponents([.year, .month, .day], from: dayDate)
            guard let year = comps.year, let month = comps.month, let day = comps.day else { continue }

            let schedule = PrayerTimeCalculator.calculateForDate(
                year: year,
                month1Based: month,
                dayOfMonth: day,
                latitude: settings.latitude,
                longitude: settings.longitude,
                timeZone: tz,
                method: settings.calcMethod,
                madhab: settings.asrMadhab
            )

            for slot in PrayerSlot.obligatorySlots where !settings.mutedPrayers.contains(slot) {
                let prayerMin = schedule.minutes(for: slot)
                if let fireDate = cal.date(byAdding: .minute, value: prayerMin, to: dayDate),
                   fireDate.timeIntervalSince(now) > 1 {
                    events.append(
                        ScheduledPrayerEvent(
                            identifier: "\(idPrefix)prayer_\(year)-\(month)-\(day)_\(slot.rawValue)",
                            slot: slot,
                            isIqama: false,
                            fireDate: fireDate,
                            minutesOfDay: prayerMin % 1440
                        )
                    )
                }

                if settings.iqamaEnabled {
                    let iqamaMin = prayerMin + settings.iqamaMinutes(for: slot)
                    if let iqamaDate = cal.date(byAdding: .minute, value: iqamaMin, to: dayDate),
                       iqamaDate.timeIntervalSince(now) > 1 {
                        events.append(
                            ScheduledPrayerEvent(
                                identifier: "\(idPrefix)iqama_\(year)-\(month)-\(day)_\(slot.rawValue)",
                                slot: slot,
                                isIqama: true,
                                fireDate: iqamaDate,
                                minutesOfDay: iqamaMin % 1440
                            )
                        )
                    }
                }
            }
        }

        events.sort { $0.fireDate < $1.fireDate }
        if events.count > maxScheduledRequests {
            return Array(events.prefix(maxScheduledRequests))
        }
        return events
    }

    static func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    static func rescheduleAll(store: PrayerSettingsStore, now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let oldIds = pending.map(\.identifier).filter { $0.hasPrefix(idPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: oldIds)

            let settings = store.settings
            guard settings.notificationsEnabled else { return }

            let events = buildUpcomingEvents(settings: settings, now: now)
            let tz = settings.timeZone
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = tz

            let is24Hour = isSystem24Hour()

            for event in events {
                let content = UNMutableNotificationContent()
                let prayerName = store.localized(event.slot.localizationKey)
                let timeText = PrayerTimeCalculator.formatMinutes(event.minutesOfDay, is24Hour: is24Hour)
                if event.isIqama {
                    content.title = store.localizedFormat("notif_iqama_title", prayerName)
                    content.body = store.localizedFormat("notif_iqama_body", prayerName, timeText)
                } else {
                    content.title = store.localizedFormat("notif_prayer_title", prayerName)
                    content.body = store.localizedFormat("notif_prayer_body", prayerName, timeText)
                }
                if settings.soundEnabled {
                    content.sound = .default
                }

                let triggerComps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: event.fireDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComps, repeats: false)
                let request = UNNotificationRequest(identifier: event.identifier, content: content, trigger: trigger)
                center.add(request)
            }
        }
    }

    private static func isSystem24Hour() -> Bool {
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
        return !format.contains("a")
    }
}
