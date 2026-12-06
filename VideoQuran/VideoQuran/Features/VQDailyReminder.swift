//
//  VQDailyReminder.swift
//  VideoQuran
//
//  Daily Verse Reminder (Android ReelsDailyNotification) and Clear Cache (ReelsCacheManager).
//
//  iOS cannot run code when a local notification fires, so the next week of reminders is
//  scheduled ahead with each day's verse text already in the content, and refreshed on launch.
//

import QuranKit
import QuranViewFeature
import SwiftUI
import UserNotifications

@MainActor
final class VQDailyReminder: ObservableObject {
    static let shared = VQDailyReminder()

    static let category = "vq.dailyVerse"
    static let identifierPrefix = "vq.daily."
    static let actionVideo = "vq.daily.video"
    static let actionImage = "vq.daily.image"
    private static let daysAhead = 7

    private let defaults = UserDefaults.standard

    @Published private(set) var isEnabled: Bool
    @Published var hour: Int { didSet { defaults.set(hour, forKey: "vq.dailyNotif.hour"); rescheduleIfEnabled() } }
    @Published var minute: Int { didSet { defaults.set(minute, forKey: "vq.dailyNotif.minute"); rescheduleIfEnabled() } }

    private init() {
        isEnabled = defaults.bool(forKey: "vq.dailyNotif.enabled")
        hour = defaults.object(forKey: "vq.dailyNotif.hour") as? Int ?? 8
        minute = defaults.object(forKey: "vq.dailyNotif.minute") as? Int ?? 0
    }

    var timeLabel: String { VQPrayerTimes.format12h(hour * 60 + minute) }

    var time: Date {
        get { Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date() }
        set {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            hour = parts.hour ?? 8
            minute = parts.minute ?? 0
        }
    }

    /// Returns the toast to show.
    func setEnabled(_ enabled: Bool) async -> String {
        if enabled {
            guard await Self.requestAuthorization() else {
                isEnabled = false
                defaults.set(false, forKey: "vq.dailyNotif.enabled")
                return "Allow notification permission to enable daily verse reminders"
            }
        }
        isEnabled = enabled
        defaults.set(enabled, forKey: "vq.dailyNotif.enabled")
        VQFirebase.logEvent("daily_reminder_toggled", ["enabled": String(enabled)])
        await reschedule()
        return enabled ? "Daily verse reminder set for \(timeLabel)" : "Daily verse reminder turned off"
    }

    /// Posts today's reminder in a few seconds (Android "Preview Reminder").
    func sendPreview() async -> String {
        guard await Self.requestAuthorization() else { return "Allow notification permission to enable daily verse reminders" }
        guard let entry = VQDailyVerseFeed.shared.verse(for: Date()) else { return "Daily verse unavailable" }
        let content = await Self.content(for: entry, date: Date())
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: Self.identifierPrefix + "preview", content: content, trigger: trigger)
        )
        return "Sample Daily Verse reminder sent"
    }

    private func rescheduleIfEnabled() {
        guard isEnabled else { return }
        Task { await reschedule() }
    }

    func reschedule() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(Self.identifierPrefix) })
        guard isEnabled else { return }
        Self.registerCategories()

        let calendar = Calendar.current
        for offset in 0 ..< Self.daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: Date()),
                  let fire = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  fire > Date(),
                  let entry = VQDailyVerseFeed.shared.verse(for: day) else { continue }
            let content = await Self.content(for: entry, date: day)
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire),
                repeats: false
            )
            try? await center.add(UNNotificationRequest(
                identifier: Self.identifierPrefix + VQKhatmahEngine.dateKey(day),
                content: content,
                trigger: trigger
            ))
        }
    }

    private static func content(for entry: VQVerseEntry, date: Date) async -> UNMutableNotificationContent {
        let repo = VQQuranRepository.shared
        let verses = repo.verses(sura: entry.sura, from: entry.startAyah, to: entry.endAyah)
        let ayahs = (try? await repo.ayahs(verses, translationId: VQSettings.shared.activeTranslationId)) ?? []
        let arabic = ayahs.map(\.arabic).joined(separator: " ")
        let translation = ayahs.compactMap(\.translation).joined(separator: " ")
        let isFriday = entry.tag == "friday" || Calendar.current.component(.weekday, from: date) == 6
        let surahName = verses.first?.sura.vqName ?? ""

        let content = UNMutableNotificationContent()
        content.title = "\(isFriday ? "Friday Reminder" : "Daily Verse") • \(surahName) \(entry.reference)"
        content.body = [arabic, translation].filter { !$0.isEmpty }.joined(separator: "\n\n")
        content.sound = .default
        content.categoryIdentifier = category
        content.threadIdentifier = category
        content.userInfo = ["sura": entry.sura, "start": entry.startAyah, "end": entry.endAyah, "bg": entry.backgroundId ?? "", "qari": entry.qariId ?? -1, "tag": entry.tag ?? ""]
        return content
    }

    static func registerCategories() {
        let daily = UNNotificationCategory(
            identifier: category,
            actions: [
                UNNotificationAction(identifier: actionVideo, title: "Share as Video", options: [.foreground]),
                UNNotificationAction(identifier: actionImage, title: "Share as Image", options: [.foreground]),
            ],
            intentIdentifiers: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([daily])
    }

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .ephemeral: return true
        case .denied: return false
        // Never asked, or only quiet (provisional, VQNotificationAsk): the system prompt for banners.
        default: return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }
}

// MARK: - Notification taps

final class VQNotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = VQNotificationHandler()

    // Completion-handler forms, not `async`: the async forms hand UIKit its completion off the main
    // thread, and UIKit aborts on a tap (UIApplication _performBlockAfterCATransactionCommitSynchronizes).
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { Self.handleTap(response) }
            completionHandler()
        }
    }

    @MainActor
    private static func handleTap(_ response: UNNotificationResponse) {
        let id = response.notification.request.identifier
        let info = response.notification.request.content.userInfo
        let action = response.actionIdentifier
        let content = response.notification.request.content
        do {
            let router = VQRouter.shared
            if AyahVideoExportCoordinator.shared.handle(response) { return }
            if VQPush.isPush(info) {
                VQFirebase.shared.didOpen(info)
                VQPush.routeWhenReady(info, fallbackTitle: content.title, fallbackBody: content.body)
                return
            }
            VQFirebase.logEvent("notification_opened", ["action": id.components(separatedBy: ".").prefix(2).joined(separator: ".")])
            if id.hasPrefix(VQKhatmahStore.notificationPrefix) {
                router.sheet = .khatmah
                return
            }
            if id.hasPrefix(VQFriday.reminderPrefix) {
                router.tab = .home
                if id.hasPrefix(VQFriday.reminderPrefix + "kahf.") { VQFriday.shared.start(router: router) }
                return
            }
            if let period = VQProtection.period(fromReminderId: id) {
                router.tab = .home
                VQProtection.shared.start(period, router: router)
                return
            }
            if id.hasPrefix(VQNightRecitation.reminderPrefix) {
                VQNightRecitation.shared.start(router: router)
                return
            }
            guard id.hasPrefix(VQDailyReminder.identifierPrefix),
                  let sura = info["sura"] as? Int, let start = info["start"] as? Int, let end = info["end"] as? Int else { return }
            let verses = VQQuranRepository.shared.verses(sura: sura, from: start, to: end)
            guard !verses.isEmpty else { return }
            let qari = (info["qari"] as? Int).flatMap { $0 >= 0 ? $0 : nil }
            let background = (info["bg"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            switch action {
            case VQDailyReminder.actionVideo:
                VQShare.present(verses: verses, asVideo: true, reciterId: qari, backgroundId: background)
            case VQDailyReminder.actionImage:
                VQShare.present(verses: verses, asVideo: false, backgroundId: background)
            default:
                // Android ACTION_PREVIEW: the For You tab on the day's reel.
                let tag = (info["tag"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                router.openInForYou(VQVerseEntry(sura: sura, startAyah: start, endAyah: end, tag: tag, backgroundId: background, qariId: qari))
            }
        }
    }
}

// MARK: - Clear Cache

/// Temporary backgrounds & streamed clips only; My Videos (Documents/MyVideos) and downloaded
/// audio/translations (Documents) are never touched.
enum VQCacheManager {
    private static var roots: [URL] {
        [
            FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0],
            FileManager.default.temporaryDirectory,
        ]
    }

    static func sizeBytes() -> Int64 {
        roots.reduce(0) { $0 + directorySize($1) }
    }

    @discardableResult
    static func clear() -> Int64 {
        let before = sizeBytes()
        URLCache.shared.removeAllCachedResponses()
        for root in roots {
            let children = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
            for child in children { try? FileManager.default.removeItem(at: child) }
        }
        return max(0, before - sizeBytes())
    }

    static func format(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func directorySize(_ url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .isRegularFileKey]) else {
            return 0
        }
        var total: Int64 = 0
        for case let file as URL in enumerator {
            let values = try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .isRegularFileKey])
            if values?.isRegularFile == true { total += Int64(values?.totalFileAllocatedSize ?? 0) }
        }
        return total
    }
}
