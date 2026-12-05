//
//  VQFriday.swift
//  VideoQuran
//
//  Jumu'ah card: Surah Al-Kahf from Thursday Maghrib until Friday Maghrib (the night and day of
//  Friday), recited along in Video Mode and marked done when it reaches the last ayah. Same
//  pattern as Before Sleep: first on Home while pending, a quiet line once done.
//

import QuranKit
import SwiftUI
import UserNotifications

@MainActor
final class VQFriday: ObservableObject {
    static let shared = VQFriday()

    static let kahf = 18
    static let reminderPrefix = "vq.friday.reminder."
    static let kahfVirtue = "“Whoever reads Surah Al-Kahf on Friday, a light will shine for him between the two Fridays.” · Sahih al-Jami’ 6470"
    static let salawatLine = "Send abundant salawat upon the Prophet ﷺ on Friday · Abu Dawud 1047"
    static let duaHourLine = "The last hour before Maghrib on Friday is a time when du’a is answered · Abu Dawud 1048"

    private let defaults = UserDefaults.standard

    @Published var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: "vq.friday.enabled"); scheduleReminders() }
    }
    @Published private(set) var reminderEnabled: Bool {
        didSet { defaults.set(reminderEnabled, forKey: "vq.friday.reminder"); scheduleReminders() }
    }
    @Published private(set) var completedFridayKey: String?
    @Published private(set) var hiddenFridayKey: String?

    private init() {
        isEnabled = defaults.object(forKey: "vq.friday.enabled") as? Bool ?? true
        reminderEnabled = defaults.bool(forKey: "vq.friday.reminder")
        completedFridayKey = defaults.string(forKey: "vq.friday.completed")
        hiddenFridayKey = defaults.string(forKey: "vq.friday.hidden")
    }

    // MARK: Window

    /// The Friday (date key) whose night or day `now` falls in: Thursday after Maghrib until Friday
    /// Maghrib. Nil outside it.
    func currentFridayKey(now: Date = Date()) -> String? {
        guard isEnabled else { return nil }
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: now) // 5 = Thursday, 6 = Friday
        let minutes = VQDayKey.minutes(now)
        let maghrib = VQKhatmahStore.shared.prayer.schedule(for: now).maghrib
        let sunset = maghrib > 0 ? maghrib : 18 * 60
        switch weekday {
        case 5 where minutes >= sunset:
            return VQKhatmahEngine.addDays(VQKhatmahEngine.dateKey(now), 1)
        case 6 where minutes < sunset:
            return VQKhatmahEngine.dateKey(now)
        default:
            return nil
        }
    }

    func visibleFridayKey(now: Date = Date()) -> String? {
        guard let key = currentFridayKey(now: now), key != hiddenFridayKey else { return nil }
        return key
    }

    /// Friday after Asr: the du'a hour line replaces the salawat line.
    func isDuaHour(now: Date = Date()) -> Bool {
        guard Calendar.current.component(.weekday, from: now) == 6 else { return false }
        let schedule = VQKhatmahStore.shared.prayer.schedule(for: now)
        let minutes = VQDayKey.minutes(now)
        return schedule.asr > 0 && minutes >= schedule.asr && minutes < schedule.maghrib
    }

    func isDone(_ key: String) -> Bool { completedFridayKey == key }

    func markCompleted(_ key: String?) {
        guard let key else { return }
        completedFridayKey = key
        defaults.set(key, forKey: "vq.friday.completed")
        VQQuranDays.shared.markToday()
        scheduleReminders()
    }

    func hideThisFriday() {
        guard let key = currentFridayKey() else { return }
        hiddenFridayKey = key
        defaults.set(key, forKey: "vq.friday.hidden")
        scheduleReminders()
    }

    func unhide() {
        hiddenFridayKey = nil
        defaults.removeObject(forKey: "vq.friday.hidden")
        scheduleReminders()
    }

    // MARK: Recite

    var verses: [AyahNumber] {
        guard let sura = VQQuranRepository.shared.quran.suras.first(where: { $0.suraNumber == Self.kahf }) else { return [] }
        return sura.verses
    }

    func start(router: VQRouter) {
        let verses = verses
        guard let first = verses.first else { return }
        let key = currentFridayKey()
        router.openVideoMode(VQVideoModeRequest(start: first, range: verses, onReachEnd: { [weak self] in
            self?.markCompleted(key)
            VQCommunity.shared.recordKahfComplete()
            VQRouter.shared.showToast("Al-Kahf complete this Friday · MashaAllah")
        }))
    }

    // MARK: Reminder

    func setReminderEnabled(_ enabled: Bool) async -> String? {
        guard enabled else {
            reminderEnabled = false
            return nil
        }
        guard await VQDailyReminder.requestAuthorization() else {
            return "Allow notifications for Video Quran in Settings to get the Friday reminder"
        }
        reminderEnabled = true
        return nil
    }

    /// One notification on each of the next four Fridays, after Fajr's Iqamah; skips a Friday
    /// already recited or hidden.
    func scheduleReminders(now: Date = Date()) {
        let enabled = isEnabled && reminderEnabled
        let skipped = Set([completedFridayKey, hiddenFridayKey].compactMap { $0 })
        let prayer = VQKhatmahStore.shared.prayer
        let calendar = Calendar.current
        var fridays: [(key: String, fire: DateComponents)] = []
        if enabled {
            for offset in 0 ..< 35 where fridays.count < 4 {
                guard let date = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                      calendar.component(.weekday, from: date) == 6 else { continue }
                let key = VQKhatmahEngine.dateKey(date)
                guard !skipped.contains(key) else { continue }
                let fajr = prayer.schedule(for: date).fajr
                let minutes = VQKhatmahEngine.reminderMinute(adhan: fajr > 0 ? fajr : 5 * 60, iqamah: prayer.iqamahMinutes(.fajr), buffer: prayer.salahBufferMinutes)
                var parts = calendar.dateComponents([.year, .month, .day], from: date)
                parts.hour = minutes / 60
                parts.minute = minutes % 60
                if let fire = calendar.date(from: parts), fire > now { fridays.append((key, parts)) }
            }
        }
        Task {
            let center = UNUserNotificationCenter.current()
            let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.reminderPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: pending)
            for friday in fridays {
                let content = UNMutableNotificationContent()
                content.title = "Jumu’ah Mubarak · Surah Al-Kahf"
                content.body = "A light between the two Fridays. Recite along in Video Quran."
                content.sound = .default
                content.userInfo = ["vqFridayKahf": true]
                let trigger = UNCalendarNotificationTrigger(dateMatching: friday.fire, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: Self.reminderPrefix + friday.key, content: content, trigger: trigger))
            }
        }
    }
}

// MARK: - Home card

struct VQFridayCard: View {
    let fridayKey: String
    @ObservedObject private var store = VQFriday.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq

    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }

    var body: some View {
        Group {
            if store.isDone(fridayKey) {
                HStack(spacing: 8) {
                    Image(systemName: "sun.max.fill").font(.footnote).foregroundStyle(gold)
                    Text("Al-Kahf").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                    Image(systemName: "checkmark.circle.fill").font(.footnote).foregroundStyle(hex(0x1C9C7B))
                    Text("Done this Friday").font(.subheadline).foregroundStyle(vq.textSecondary)
                    Spacer(minLength: 4)
                    Button("Play again") { store.start(router: router) }
                        .font(.caption.weight(.semibold)).foregroundStyle(gold).buttonStyle(.plain)
                }
                .padding(.horizontal, 14).padding(.vertical, 11)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "sun.max.fill").font(.footnote).foregroundStyle(gold)
                        Text("JUMU’AH").font(.system(size: 10.5, weight: .bold)).tracking(0.8).foregroundStyle(gold)
                        Spacer()
                        optionsMenu
                    }
                    Text("Surah Al-Kahf").font(.headline).foregroundStyle(vq.textPrimary)
                    Text(VQFriday.kahfVirtue).font(.caption).foregroundStyle(vq.textSecondary).fixedSize(horizontal: false, vertical: true)
                    Text(store.isDuaHour() ? VQFriday.duaHourLine : VQFriday.salawatLine)
                        .font(.caption.weight(.medium)).foregroundStyle(gold).fixedSize(horizontal: false, vertical: true)
                    VQCommunityLine(kahf: true)
                    HStack {
                        Text("110 ayahs · ~25 min").font(.caption.weight(.medium)).foregroundStyle(vq.textSecondary)
                        Spacer()
                        Button { router.openReader(sura: VQFriday.kahf) } label: {
                            Label("Read", systemImage: "book").font(.system(size: 13, weight: .semibold))
                        }
                        .buttonStyle(.plain).foregroundStyle(vq.textPrimary)
                        .padding(.trailing, 6)
                        Button { store.start(router: router) } label: {
                            Label("Recite along", systemImage: "play.fill")
                                .font(.system(size: 13, weight: .bold))
                                .padding(.horizontal, 14).padding(.vertical, 9)
                                .foregroundStyle(vq.onAccentFill)
                                .background(vq.accentFill, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
            }
        }
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(vqGold.opacity(0.35), lineWidth: 0.8))
    }

    private var optionsMenu: some View {
        Menu {
            Button {
                Task {
                    if let message = await store.setReminderEnabled(!store.reminderEnabled) { router.showToast(message) }
                    else { router.showToast(store.reminderEnabled ? "Friday reminder on · after Fajr" : "Friday reminder off") }
                }
            } label: {
                Label(store.reminderEnabled ? "Turn Off Friday Reminder" : "Remind Me Every Friday",
                      systemImage: store.reminderEnabled ? "bell.slash" : "bell")
            }
            Button {
                store.hideThisFriday()
                router.showToast("Al-Kahf hidden this Friday", action: VQToastAction(title: "Undo") {
                    VQFriday.shared.unhide()
                })
            } label: { Label("Hide This Friday", systemImage: "eye.slash") }
        } label: {
            Image(systemName: "ellipsis")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(vq.textSecondary)
                .frame(width: 32, height: 24)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Al-Kahf options")
    }
}
