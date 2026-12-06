//
//  VQProtection.swift
//  VideoQuran
//
//  Morning & Evening Protection (Android ReelsProtection): Ayat al-Kursi and the three Quls ×3,
//  a Today card from Fajr until Dhuhr and from Asr until Isha. A preset on the recitation engine
//  (VQRecitation): same Quls as Before Sleep, recited without blowing (Abu Dawud 5082 says recite).
//

import QuranKit
import SwiftUI
import UserNotifications

enum VQProtectionPeriod: String, CaseIterable, Identifiable {
    case morning, evening
    var id: String { rawValue }

    var title: String { self == .morning ? "Morning Protection" : "Evening Protection" }
    var label: String { self == .morning ? "MORNING PROTECTION" : "EVENING PROTECTION" }
    var icon: String { self == .morning ? "sunrise.fill" : "sunset.fill" }
    var headline: String { self == .morning ? "Recite for protection this morning" : "Recite for protection this evening" }
    var doneLine: String { self == .morning ? "Done this morning" : "Done this evening" }
    var until: String { self == .morning ? "until Dhuhr" : "until Isha" }
}

enum VQProtectionItem: String, CaseIterable, Identifiable {
    case kursi, quls
    var id: String { rawValue }

    var title: String {
        switch self {
        case .kursi: "Ayat al-Kursi"
        case .quls: "Al-Ikhlas, Al-Falaq & An-Nas (×3)"
        }
    }

    var reference: String {
        switch self {
        case .kursi: "Recited in the morning, protected from the jinn until evening; in the evening, until morning (an-Nasa’i in al-Kubra, al-Hakim; sahih per al-Albani)"
        case .quls: "Three times, morning and evening: they will suffice you against everything (Abu Dawud 5082, Tirmidhi 3575)"
        }
    }

    var approxMinutes: Int { self == .kursi ? 1 : 3 }

    /// "Ayat al-Kursi" / "the three Quls", for one-line summaries.
    var shortTitle: String { self == .kursi ? "Ayat al-Kursi" : "the three Quls" }

    /// Recited straight through: no blowing between rounds in the morning and evening.
    var recitationItem: VQRecitationItem {
        switch self {
        case .kursi:
            VQRecitationItem(id: rawValue, title: title, reference: reference, approxMinutes: approxMinutes,
                             segments: [VQRecitationSegment(sura: 2, startAyah: 255, endAyah: 255)])
        case .quls:
            VQRecitationItem(
                id: rawValue, title: title, roundTitle: "The three Quls", reference: reference, approxMinutes: approxMinutes,
                segments: [
                    VQRecitationSegment(sura: 112, startAyah: 1, endAyah: 4),
                    VQRecitationSegment(sura: 113, startAyah: 1, endAyah: 5),
                    VQRecitationSegment(sura: 114, startAyah: 1, endAyah: 6),
                ],
                repeats: 3
            )
        }
    }
}

/// The period in progress: which one and its key ("2026-12-06:morning").
struct VQProtectionWindow: Hashable {
    let period: VQProtectionPeriod
    let key: String
    /// Minutes of day the window closes (Dhuhr or Isha).
    let closesAt: Int
}

@MainActor
final class VQProtection: ObservableObject {
    static let shared = VQProtection()

    static let reminderPrefix = "vq.protection.reminder."
    static let completionLine = "“They will suffice you against everything.” · Abu Dawud 5082"
    private static let fallback = (fajr: 5 * 60, dhuhr: 12 * 60, asr: 15 * 60 + 30, isha: 20 * 60)

    private let defaults = UserDefaults.standard

    @Published var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: "vq.protection.enabled"); scheduleReminders() }
    }
    /// One notification at Fajr and at Asr (off by default).
    @Published private(set) var reminderEnabled: Bool {
        didSet { defaults.set(reminderEnabled, forKey: "vq.protection.reminder"); scheduleReminders() }
    }
    @Published private(set) var selected: [VQProtectionItem]
    /// Keys of periods recited (only the last few are kept).
    @Published private(set) var completedKeys: [String]
    @Published private(set) var hiddenKey: String?

    private init() {
        isEnabled = defaults.object(forKey: "vq.protection.enabled") as? Bool ?? true
        reminderEnabled = defaults.bool(forKey: "vq.protection.reminder")
        let keys = Set((defaults.string(forKey: "vq.protection.items") ?? "").split(separator: ",").map(String.init))
        let parsed = VQProtectionItem.allCases.filter { keys.contains($0.rawValue) }
        selected = parsed.isEmpty ? VQProtectionItem.allCases : parsed
        completedKeys = defaults.stringArray(forKey: "vq.protection.completed") ?? []
        hiddenKey = defaults.string(forKey: "vq.protection.hidden")
    }

    /// Toggles an item; returns false when it would leave the selection empty.
    @discardableResult
    func toggle(_ item: VQProtectionItem) -> Bool {
        var set = Set(selected)
        if set.contains(item) { set.remove(item) } else { set.insert(item) }
        guard !set.isEmpty else { return false }
        selected = VQProtectionItem.allCases.filter { set.contains($0) }
        defaults.set(selected.map(\.rawValue).joined(separator: ","), forKey: "vq.protection.items")
        return true
    }

    var totalMinutes: Int { selected.reduce(0) { $0 + $1.approxMinutes } }

    // MARK: Window

    /// Fajr–Dhuhr and Asr–Isha on `date` (minutes of day), from the Reading Plan's prayer location.
    func windows(on date: Date) -> [(period: VQProtectionPeriod, opensAt: Int, closesAt: Int)] {
        let s = VQKhatmahStore.shared.prayer.schedule(for: date)
        let fajr = s.fajr > 0 ? s.fajr : Self.fallback.fajr
        let dhuhr = s.dhuhr > 0 ? s.dhuhr : Self.fallback.dhuhr
        let asr = s.asr > 0 ? s.asr : Self.fallback.asr
        let isha = s.isha > 0 ? s.isha : Self.fallback.isha
        return [(.morning, fajr, dhuhr), (.evening, asr, isha)]
    }

    nonisolated static func key(_ dateKey: String, _ period: VQProtectionPeriod) -> String { "\(dateKey):\(period.rawValue)" }

    /// The period in progress, or nil outside both windows (or when the card is off).
    func currentWindow(now: Date = Date()) -> VQProtectionWindow? {
        guard isEnabled else { return nil }
        #if DEBUG
        if let demo = ProcessInfo.processInfo.environment["VQ_PROTECTION_DEMO"], let period = VQProtectionPeriod(rawValue: demo) {
            return VQProtectionWindow(period: period, key: Self.key(VQKhatmahEngine.dateKey(now), period), closesAt: 24 * 60 - 1)
        }
        #endif
        let minutes = VQDayKey.minutes(now)
        guard let window = windows(on: now).first(where: { minutes >= $0.opensAt && minutes < $0.closesAt }) else { return nil }
        return VQProtectionWindow(period: window.period, key: Self.key(VQKhatmahEngine.dateKey(now), window.period), closesAt: window.closesAt)
    }

    /// The window the Today card shows for: the current one unless hidden.
    func visibleWindow(now: Date = Date()) -> VQProtectionWindow? {
        guard let window = currentWindow(now: now), window.key != hiddenKey else { return nil }
        return window
    }

    func isDone(_ key: String) -> Bool { completedKeys.contains(key) }

    func markCompleted(_ key: String?) {
        guard let key, !completedKeys.contains(key) else { return }
        completedKeys = Array((completedKeys + [key]).suffix(4))
        defaults.set(completedKeys, forKey: "vq.protection.completed")
        VQQuranDays.shared.markToday()
        scheduleReminders()
    }

    func hideCurrent() {
        guard let key = currentWindow()?.key else { return }
        hiddenKey = key
        defaults.set(key, forKey: "vq.protection.hidden")
        scheduleReminders()
    }

    func unhide() {
        hiddenKey = nil
        defaults.removeObject(forKey: "vq.protection.hidden")
        scheduleReminders()
    }

    /// "Morning: Fajr 5:02 AM until Dhuhr 11:58 AM · Evening: Asr 3:10 PM until Isha 6:45 PM".
    func todaySummary(now: Date = Date()) -> String {
        windows(on: now).map {
            let (start, end) = $0.period == .morning ? ("Fajr", "Dhuhr") : ("Asr", "Isha")
            return "\($0.period == .morning ? "Morning" : "Evening"): \(start) \(VQPrayerTimes.format12h($0.opensAt)) until \(end) \(VQPrayerTimes.format12h($0.closesAt))"
        }.joined(separator: " · ")
    }

    // MARK: Recite

    func routine(_ period: VQProtectionPeriod) -> VQRecitationRoutine {
        VQRecitationRoutine(
            name: period.title, icon: period.icon,
            items: VQProtectionItem.allCases.filter(selected.contains).map(\.recitationItem),
            completion: .line(Self.completionLine)
        )
    }

    /// Recites the period in progress (or `period` outside its window, e.g. from a late notification).
    func start(_ period: VQProtectionPeriod? = nil, router: VQRouter) {
        let window = currentWindow()
        let period = period ?? window?.period ?? (VQDayKey.minutes(Date()) < 14 * 60 ? .morning : .evening)
        let key = window?.period == period ? window?.key : nil
        let session = VQRecitationSession(routine: routine(period), settingsSheet: .protection) {
            VQProtection.shared.markCompleted(key)
        }
        guard let first = session.steps.first?.segment.verses.first else { return }
        router.openVideoMode(VQVideoModeRequest(start: first, range: session.steps[0].segment.verses, recitation: session))
    }

    // MARK: Reminder

    func setReminderEnabled(_ enabled: Bool) async -> String? {
        guard enabled else {
            reminderEnabled = false
            return nil
        }
        guard await VQDailyReminder.requestAuthorization() else {
            reminderEnabled = false
            return "Allow notifications for Video Quran in Settings to get the Morning & Evening reminder"
        }
        reminderEnabled = true
        return nil
    }

    /// One notification at Fajr and one at Asr for each of the next 7 days, skipping periods already
    /// recited or hidden. Prayer times move daily, so each is scheduled on its own.
    func scheduleReminders(now: Date = Date()) {
        let enabled = isEnabled && reminderEnabled
        let skipped = Set(completedKeys + [hiddenKey].compactMap { $0 })
        let calendar = Calendar.current
        let fires: [(id: String, period: VQProtectionPeriod, parts: DateComponents)] = enabled ? (0 ..< 7).flatMap { offset -> [(id: String, period: VQProtectionPeriod, parts: DateComponents)] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { return [] }
            let dateKey = VQKhatmahEngine.dateKey(day)
            return windows(on: day).compactMap { window in
                let key = Self.key(dateKey, window.period)
                guard !skipped.contains(key) else { return nil }
                var parts = calendar.dateComponents([.year, .month, .day], from: day)
                parts.hour = window.opensAt / 60
                parts.minute = window.opensAt % 60
                guard let date = calendar.date(from: parts), date > now else { return nil }
                return (Self.reminderPrefix + "\(window.period.rawValue)." + key, window.period, parts)
            }
        } : []
        let body = selected.map(\.title).joined(separator: " · ")
        Task {
            let center = UNUserNotificationCenter.current()
            let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.reminderPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: pending)
            for fire in fires {
                let content = UNMutableNotificationContent()
                content.title = fire.period.title
                content.body = "Recite for protection: \(body)"
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: fire.parts, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: fire.id, content: content, trigger: trigger))
            }
        }
    }

    /// The period a reminder notification was for.
    nonisolated static func period(fromReminderId id: String) -> VQProtectionPeriod? {
        guard id.hasPrefix(reminderPrefix) else { return nil }
        return VQProtectionPeriod(rawValue: String(id.dropFirst(reminderPrefix.count).prefix { $0 != "." }))
    }
}

// MARK: - Today card

struct VQProtectionCard: View {
    let window: VQProtectionWindow
    @ObservedObject private var store = VQProtection.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq

    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }
    private var period: VQProtectionPeriod { window.period }

    var body: some View {
        Group {
            if store.isDone(window.key) {
                // Done: one quiet line, so it stops pushing Today down.
                HStack(spacing: 8) {
                    Image(systemName: period.icon).font(.footnote).foregroundStyle(gold)
                    Text(period.title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                    Image(systemName: "checkmark.circle.fill").font(.footnote).foregroundStyle(hex(0x1C9C7B))
                    Text(period.doneLine).font(.subheadline).foregroundStyle(vq.textSecondary).lineLimit(1)
                    Spacer(minLength: 4)
                    Button("Play again") { store.start(period, router: router) }
                        .font(.caption.weight(.semibold)).foregroundStyle(gold).buttonStyle(.plain)
                }
                .padding(.horizontal, 14).padding(.vertical, 11)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: period.icon).font(.footnote).foregroundStyle(gold)
                        Text(period.label).font(.system(size: 10.5, weight: .bold)).tracking(0.8).foregroundStyle(gold)
                        Spacer()
                        Button { router.openRecitations(.settings(.protection)) } label: {
                            Label("Customize", systemImage: "slider.horizontal.3")
                                .font(.caption.weight(.semibold)).foregroundStyle(gold)
                        }
                        .buttonStyle(.plain)
                        optionsMenu
                    }
                    Text(period.headline).font(.headline).foregroundStyle(vq.textPrimary)
                    Text(store.selected.map(\.title).joined(separator: " · "))
                        .font(.caption).foregroundStyle(vq.textSecondary).lineLimit(2)
                    HStack {
                        Text("~\(store.totalMinutes) min · \(period.until)")
                            .font(.caption.weight(.medium)).foregroundStyle(vq.textSecondary)
                        Spacer()
                        Button { store.start(period, router: router) } label: {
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
                store.hideCurrent()
                router.showToast("\(period.title) hidden", action: VQToastAction(title: "Undo") {
                    VQProtection.shared.unhide()
                })
            } label: { Label(period == .morning ? "Hide This Morning" : "Hide This Evening", systemImage: "eye.slash") }
        } label: {
            Image(systemName: "ellipsis")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(vq.textSecondary)
                .frame(width: 32, height: 24)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("\(period.title) options")
    }
}

/// A Sunnah recitation that is also pending while another card leads Today: one line with Recite.
struct VQSunnahPendingRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let onRecite: () -> Void
    @Environment(\.vq) private var vq

    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.footnote).foregroundStyle(gold)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
            Text(subtitle).font(.subheadline).foregroundStyle(vq.textSecondary).lineLimit(1)
            Spacer(minLength: 4)
            Button("Recite", action: onRecite)
                .font(.caption.weight(.semibold)).foregroundStyle(gold).buttonStyle(.plain)
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(vqGold.opacity(0.35), lineWidth: 0.8))
    }
}

// MARK: - Customize sheet

struct VQProtectionCustomizeSheet: View {
    /// Pushed as a page (Recitations) rather than presented as a sheet (Video Mode).
    var asPage = false
    @ObservedObject private var store = VQProtection.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss
    @State private var minOneWarning = false

    private var reminder: Binding<Bool> {
        Binding(
            get: { store.reminderEnabled },
            set: { value in
                Task {
                    if let message = await store.setReminderEnabled(value) { router.showToast(message) }
                }
            }
        )
    }

    var body: some View {
        VQSheetStack(asPage: asPage) {
            Form {
                Section {
                    Toggle(isOn: $store.isEnabled) {
                        Label("Show Morning & Evening card", systemImage: "sunrise")
                    }
                } footer: {
                    Text("One-tap recite-along on Today from Fajr until Dhuhr and from Asr until Isha, and in the Recitations card. \(store.todaySummary()). Prayer times follow the city in Reading Plan settings.")
                }
                .listRowBackground(vq.card)

                if store.isEnabled {
                    Section {
                        Toggle(isOn: reminder) {
                            Label("Fajr & Asr reminder", systemImage: "bell")
                        }
                    } footer: {
                        Text("A notification when each window opens. None for a morning or evening already recited or hidden.")
                    }
                    .listRowBackground(vq.card)

                    Section {
                        ForEach(VQProtectionItem.allCases) { item in
                            let checked = store.selected.contains(item)
                            Button {
                                if !store.toggle(item) { minOneWarning = true }
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(checked ? AnyShapeStyle(.tint) : AnyShapeStyle(vq.textSecondary))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                                        Text(item.reference).font(.caption).foregroundStyle(vq.textSecondary)
                                    }
                                    Spacer()
                                    Text("~\(item.approxMinutes) min").font(.caption).foregroundStyle(vq.textSecondary)
                                }
                            }
                            .accessibilityAddTraits(checked ? .isSelected : [])
                        }
                    } header: {
                        Text("Recitations · the order stays fixed")
                    }
                    .listRowBackground(vq.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle("Morning & Evening")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !asPage { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
            .alert("Keep at least one recitation, or turn the card off.", isPresented: $minOneWarning) {
                Button("OK", role: .cancel) {}
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.large])
    }
}
