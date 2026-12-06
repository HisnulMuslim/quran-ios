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

    @Published private(set) var status: UNAuthorizationStatus = .authorized
    @Published private(set) var dismissed = UserDefaults.standard.bool(forKey: dismissedKey)

    /// Shown while banners are not allowed yet and the person has not said no.
    var shouldAsk: Bool {
        !dismissed && (status == .notDetermined || status == .provisional)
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

    func dismiss() {
        dismissed = true
        UserDefaults.standard.set(true, forKey: Self.dismissedKey)
        VQFirebase.logEvent("notification_ask", ["result": "not_now"])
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
