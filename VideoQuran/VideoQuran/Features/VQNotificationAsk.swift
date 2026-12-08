//
//  VQNotificationAsk.swift
//  VideoQuran
//
//  Reaching people who never turn on a reminder, so Ramadan / Eid / Friday pushes still arrive.
//  1. At launch, provisional permission (no prompt): pushes land quietly in Notification Center,
//     where iOS offers Keep / Turn Off.
//  2. Once the person has had a day with the Qur'an, Today shows one row that leads to the full
//     system prompt (banners and sound). "Not now" hides it for good.
//  Android has no quiet mode, so there the same row asks for POST_NOTIFICATIONS (ReelsNotificationAsk).
//

import SwiftUI
import UserNotifications

@MainActor
final class VQNotificationAsk: ObservableObject {
    static let shared = VQNotificationAsk()

    private static let dismissedKey = "vq.notificationAsk.dismissed"
    private static let snoozeUntilKey = "vq.notificationAsk.snoozeUntil"
    private static let notNowCountKey = "vq.notificationAsk.notNowCount"
    private static let snoozeDays: TimeInterval = 14 * 24 * 60 * 60

    @Published private(set) var status: UNAuthorizationStatus = .authorized
    @Published private(set) var dismissed = UserDefaults.standard.bool(forKey: dismissedKey)
    @Published private(set) var snoozeUntil = UserDefaults.standard.double(forKey: snoozeUntilKey)

    /// Shown while banners are not allowed yet, not permanently dismissed, and not snoozed.
    var shouldAsk: Bool {
        guard !dismissed, (status == .notDetermined || status == .provisional) else { return false }
        return snoozeUntil <= 0 || Date().timeIntervalSince1970 >= snoozeUntil
    }

    /// Launch: quiet permission if never asked, then the current status.
    func requestQuietIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        if await center.notificationSettings().authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge, .provisional])
        }
        await refresh()
    }

    func refresh() async {
        status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    func turnOn() async {
        let granted = await VQDailyReminder.requestAuthorization()
        VQFirebase.logEvent("notification_ask", ["result": granted ? "allowed" : "denied"])
        await refresh()
    }

    /// First "Not now" snoozes for 14 days; second "Not now" hides permanently.
    func dismiss() {
        let defaults = UserDefaults.standard
        let count = defaults.integer(forKey: Self.notNowCountKey) + 1
        defaults.set(count, forKey: Self.notNowCountKey)
        if count >= 2 {
            dismissed = true
            defaults.set(true, forKey: Self.dismissedKey)
        } else {
            let next = Date().timeIntervalSince1970 + Self.snoozeDays
            snoozeUntil = next
            defaults.set(next, forKey: Self.snoozeUntilKey)
        }
        VQFirebase.logEvent("notification_ask", ["result": "not_now", "count": "\(count)"])
    }
}

/// Today row: why notifications help, with Turn On and Not now.
struct VQNotificationAskRow: View {
    @Environment(\.vq) private var vq
    @ObservedObject private var ask = VQNotificationAsk.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "bell.badge.fill").foregroundStyle(vq.isDark ? vqGold : vq.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Stay close to the Qur’an").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                    Text("A gentle nudge for Ramadan, Friday Al-Kahf and new recitations")
                        .font(.caption).foregroundStyle(vq.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 10) {
                Button("Turn On") { Task { await ask.turnOn() } }
                    .buttonStyle(.borderedProminent)
                    .tint(vq.accent)
                Button("Not now") { ask.dismiss() }
                    .buttonStyle(.borderless)
                    .foregroundStyle(vq.textSecondary)
            }
            .font(.subheadline.weight(.semibold))
            .controlSize(.small)
        }
        .padding(.vertical, 4)
    }
}
