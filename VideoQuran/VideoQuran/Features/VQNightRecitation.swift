//
//  VQNightRecitation.swift
//  VideoQuran
//
//  Before Sleep recitations (Android ReelsNightRecitation + NightRecitationHomeCard): a Home card
//  from Isha (+ buffer) or a set time until Fajr that plays the selected Sunnah recitations in Video Mode, in a
//  fixed order, with the three Quls repeated three times.
//

import QuranKit
import SwiftUI
import UserNotifications

struct VQNightSegment: Equatable {
    let sura: Int
    let startAyah: Int
    let endAyah: Int

    var verses: [AyahNumber] { VQQuranRepository.shared.verses(sura: sura, from: startAyah, to: endAyah) }
}

enum VQNightItem: String, CaseIterable, Identifiable {
    case sajdah, mulk, kursi, baqarahEnd = "baqarah_end", quls

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sajdah: "As-Sajdah"
        case .mulk: "Al-Mulk"
        case .kursi: "Ayat al-Kursi"
        case .baqarahEnd: "Al-Baqarah 285–286"
        case .quls: "Al-Ikhlas, Al-Falaq & An-Nas (×3)"
        }
    }

    var reference: String {
        switch self {
        case .sajdah, .mulk: "The Prophet ﷺ would not sleep until he recited As-Sajdah and Al-Mulk (Tirmidhi 2892)"
        case .kursi: "A protector from Allah stays with you until morning (Bukhari 2311)"
        case .baqarahEnd: "Whoever recites them at night, they will suffice him (Bukhari 5009, Muslim 807)"
        case .quls: "Recited, then blowing into the hands and wiping, three times (Bukhari 5017)"
        }
    }

    var approxMinutes: Int {
        switch self {
        case .sajdah, .mulk: 6
        case .kursi: 1
        case .baqarahEnd: 2
        case .quls: 3
        }
    }

    var segments: [VQNightSegment] {
        switch self {
        case .sajdah: [VQNightSegment(sura: 32, startAyah: 1, endAyah: 30)]
        case .mulk: [VQNightSegment(sura: 67, startAyah: 1, endAyah: 30)]
        case .kursi: [VQNightSegment(sura: 2, startAyah: 255, endAyah: 255)]
        case .baqarahEnd: [VQNightSegment(sura: 2, startAyah: 285, endAyah: 286)]
        case .quls: [
                VQNightSegment(sura: 112, startAyah: 1, endAyah: 4),
                VQNightSegment(sura: 113, startAyah: 1, endAyah: 5),
                VQNightSegment(sura: 114, startAyah: 1, endAyah: 6),
            ]
        }
    }

    var passes: Int { self == .quls ? 3 : 1 }
}

struct VQNightStep: Equatable {
    let segment: VQNightSegment
    /// Breather before the step (before each repeat pass of the Quls).
    let pauseBefore: TimeInterval
    let item: VQNightItem
    /// 0-based round (the Quls are recited three times).
    let pass: Int
}

/// The playlist Video Mode follows; ends when the user plays something else.
final class VQNightSession {
    let steps: [VQNightStep]
    let nightKey: String?
    var index = 0

    init(steps: [VQNightStep], nightKey: String?) {
        self.steps = steps
        self.nightKey = nightKey
    }

    /// "Before Sleep · 3 of 5 · Ayat al-Kursi · Round 2 of 3" (Android ReelsNightRecitation.stepTitle).
    func title(at index: Int) -> String? {
        guard steps.indices.contains(index) else { return nil }
        let step = steps[index]
        var items: [VQNightItem] = []
        for s in steps where !items.contains(s.item) { items.append(s.item) }
        var parts = ["Before Sleep", "\((items.firstIndex(of: step.item) ?? 0) + 1) of \(items.count)"]
        if step.item.passes > 1 {
            parts += ["The three Quls", "Round \(step.pass + 1) of \(step.item.passes)"]
        } else {
            parts.append(step.item.title)
        }
        return parts.joined(separator: " · ")
    }
}

enum VQNightSchedule: String, CaseIterable, Identifiable {
    case afterIsha = "after_isha", fixedTime = "fixed_time"
    var id: String { rawValue }
    var title: String { self == .afterIsha ? "After Isha" : "Set Time" }
}

@MainActor
final class VQNightRecitation: ObservableObject {
    static let shared = VQNightRecitation()

    static let bufferOptions = [30, 60, 90, 120]
    /// Time to blow into the hands and wipe over the body; shown with a countdown and "Continue".
    static let qulsPassPause: TimeInterval = 8
    static let reminderPrefix = "vq.night.reminder."
    static let defaultFixedMinutes = 22 * 60
    private static let fallbackIsha = VQNightWindow.fallbackIsha
    private static let fallbackFajr = VQNightWindow.fallbackFajr

    private let defaults = UserDefaults.standard

    @Published var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: "vq.night.enabled"); scheduleReminders() }
    }
    @Published var schedule: VQNightSchedule {
        didSet { defaults.set(schedule.rawValue, forKey: "vq.night.schedule"); scheduleReminders() }
    }
    @Published var bufferMinutes: Int {
        didSet { defaults.set(bufferMinutes, forKey: "vq.night.buffer"); scheduleReminders() }
    }
    /// "Set Time" start, minutes after midnight (may be after midnight, e.g. 00:30).
    @Published var fixedMinutes: Int {
        didSet { defaults.set(fixedMinutes, forKey: "vq.night.fixedMinutes"); scheduleReminders() }
    }
    /// One notification when the card opens (off by default).
    @Published private(set) var reminderEnabled: Bool {
        didSet { defaults.set(reminderEnabled, forKey: "vq.night.reminder"); scheduleReminders() }
    }
    @Published private(set) var selected: [VQNightItem]
    @Published private(set) var completedNightKey: String?
    /// "Hide for tonight": the night the card was dismissed for.
    @Published private(set) var hiddenNightKey: String?

    private init() {
        isEnabled = defaults.object(forKey: "vq.night.enabled") as? Bool ?? true
        schedule = VQNightSchedule(rawValue: defaults.string(forKey: "vq.night.schedule") ?? "") ?? .afterIsha
        let buffer = defaults.integer(forKey: "vq.night.buffer")
        bufferMinutes = Self.bufferOptions.contains(buffer) ? buffer : 60
        let fixed = defaults.object(forKey: "vq.night.fixedMinutes") as? Int ?? Self.defaultFixedMinutes
        fixedMinutes = min(max(fixed, 0), 24 * 60 - 1)
        reminderEnabled = defaults.bool(forKey: "vq.night.reminder")
        let keys = Set((defaults.string(forKey: "vq.night.items") ?? "").split(separator: ",").map(String.init))
        let parsed = VQNightItem.allCases.filter { keys.contains($0.rawValue) }
        selected = parsed.isEmpty ? VQNightItem.allCases : parsed
        completedNightKey = defaults.string(forKey: "vq.night.completed")
        hiddenNightKey = defaults.string(forKey: "vq.night.hidden")
    }

    /// Toggles an item; returns false when it would leave the selection empty.
    @discardableResult
    func toggle(_ item: VQNightItem) -> Bool {
        var set = Set(selected)
        if set.contains(item) { set.remove(item) } else { set.insert(item) }
        guard !set.isEmpty else { return false }
        selected = VQNightItem.allCases.filter { set.contains($0) }
        defaults.set(selected.map(\.rawValue).joined(separator: ","), forKey: "vq.night.items")
        scheduleReminders() // the reminder lists what will be recited
        return true
    }

    var totalMinutes: Int { selected.reduce(0) { $0 + $1.approxMinutes } }

    func isDone(nightKey: String) -> Bool { completedNightKey == nightKey }

    func markCompleted(_ nightKey: String?) {
        guard let nightKey else { return }
        completedNightKey = nightKey
        defaults.set(nightKey, forKey: "vq.night.completed")
        VQQuranDays.shared.markToday()
        scheduleReminders() // no reminder for a night already recited
    }

    // MARK: Hide for tonight

    func hideForTonight() {
        guard let key = currentNightKey() else { return }
        hiddenNightKey = key
        defaults.set(key, forKey: "vq.night.hidden")
        scheduleReminders()
    }

    func unhide() {
        hiddenNightKey = nil
        defaults.removeObject(forKey: "vq.night.hidden")
        scheduleReminders()
    }

    // MARK: Window

    /// When the card opens on the evening of `date` and the Fajr that closes it (minutes of day).
    /// A set time before Fajr (e.g. 00:30) opens after midnight.
    func window(on date: Date) -> (opensAt: Int, fajr: Int) {
        let prayerSchedule = VQKhatmahStore.shared.prayer.schedule(for: date)
        let isha = prayerSchedule.isha > 0 ? prayerSchedule.isha : Self.fallbackIsha
        let fajr = prayerSchedule.fajr > 0 ? prayerSchedule.fajr : Self.fallbackFajr
        let opensAt = schedule == .afterIsha ? min(isha + bufferMinutes, 24 * 60 - 1) : fixedMinutes
        return (opensAt, fajr)
    }

    /// The night (keyed by its evening's date) that `minutes` falls in, or nil outside the window.
    nonisolated static func nightKey(minutes: Int, opensAt: Int, fajr: Int, today: String, yesterday: String) -> String? {
        VQNightWindow.nightKey(minutes: minutes, opensAt: opensAt, fajr: fajr, today: today, yesterday: yesterday)
    }

    /// The date key of the night in progress, or nil outside it (or when the card is off).
    func currentNightKey(now: Date = Date()) -> String? {
        guard isEnabled else { return nil }
        let (opensAt, fajr) = window(on: now)
        let components = Calendar.current.dateComponents([.hour, .minute], from: now)
        let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        let today = VQKhatmahEngine.dateKey(now)
        return Self.nightKey(minutes: minutes, opensAt: opensAt, fajr: fajr, today: today, yesterday: VQKhatmahEngine.addDays(today, -1))
    }

    /// The night the Home card shows for: the current one unless hidden for tonight.
    func visibleNightKey(now: Date = Date()) -> String? {
        guard let key = currentNightKey(now: now), key != hiddenNightKey else { return nil }
        return key
    }

    /// "From Isha + 60 min until Fajr" / "From 10:30 PM until Fajr".
    var scheduleSummary: String {
        schedule == .afterIsha
            ? "From Isha + \(bufferMinutes) min until Fajr"
            : "From \(VQPrayerTimes.format12h(fixedMinutes)) until Fajr"
    }

    /// "Tonight: 9:47 PM until Fajr (5:02 AM)".
    func tonightSummary(now: Date = Date()) -> String {
        let (opensAt, fajr) = window(on: now)
        return "Tonight: \(VQPrayerTimes.format12h(opensAt)) until Fajr (\(VQPrayerTimes.format12h(fajr)))"
    }

    // MARK: Reminder

    /// Turns the reminder on (asking for notification permission) or off. Returns a message when it
    /// could not be turned on.
    func setReminderEnabled(_ enabled: Bool) async -> String? {
        guard enabled else {
            reminderEnabled = false
            return nil
        }
        guard await VQDailyReminder.requestAuthorization() else {
            reminderEnabled = false
            return "Allow notifications for Video Quran in Settings to get the Before Sleep reminder"
        }
        reminderEnabled = true
        return nil
    }

    /// One notification at the start of each of the next 7 nights. Isha moves every day, so each
    /// night is scheduled on its own; nights already recited or hidden are skipped.
    func scheduleReminders(now: Date = Date()) {
        let enabled = isEnabled && reminderEnabled
        let body = selected.map(\.title).joined(separator: " · ")
        let skipped: Set<String> = Set([completedNightKey, hiddenNightKey].compactMap { $0 })
        let nights: [(key: String, fire: DateComponents)] = enabled ? (0 ..< 7).compactMap { offset in
            let calendar = Calendar.current
            guard let evening = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { return nil }
            let key = VQKhatmahEngine.dateKey(evening)
            guard !skipped.contains(key) else { return nil }
            let (opensAt, fajr) = window(on: evening)
            let fireDay = opensAt < fajr ? calendar.date(byAdding: .day, value: 1, to: evening) ?? evening : evening
            var parts = calendar.dateComponents([.year, .month, .day], from: fireDay)
            parts.hour = opensAt / 60
            parts.minute = opensAt % 60
            guard let fireDate = calendar.date(from: parts), fireDate > now else { return nil }
            return (key, parts)
        } : []
        Task {
            let center = UNUserNotificationCenter.current()
            let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.reminderPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: pending)
            for night in nights {
                let content = UNMutableNotificationContent()
                content.title = "Before Sleep"
                content.body = "Recite before you sleep: \(body)"
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: night.fire, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: Self.reminderPrefix + night.key, content: content, trigger: trigger))
            }
        }
    }

    static func buildPlaylist(_ items: [VQNightItem]) -> [VQNightStep] {
        VQNightItem.allCases.filter(items.contains).flatMap { item in
            (0 ..< item.passes).flatMap { pass in
                item.segments.enumerated().map { index, segment in
                    VQNightStep(segment: segment, pauseBefore: pass > 0 && index == 0 ? qulsPassPause : 0, item: item, pass: pass)
                }
            }
        }
    }

    func start(router: VQRouter) {
        let steps = Self.buildPlaylist(selected)
        guard let first = steps.first?.segment.verses.first else { return }
        let session = VQNightSession(steps: steps, nightKey: currentNightKey())
        router.openVideoMode(VQVideoModeRequest(start: first, range: steps[0].segment.verses, night: session))
    }
}

// MARK: - Home card

struct VQNightRecitationCard: View {
    let nightKey: String
    @ObservedObject private var store = VQNightRecitation.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq

    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }

    var body: some View {
        Group {
            if store.isDone(nightKey: nightKey) {
                // Done tonight: one quiet line, so it stops pushing Home down.
                HStack(spacing: 8) {
                    Image(systemName: "moon.stars.fill").font(.footnote).foregroundStyle(gold)
                    Text("Before Sleep").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                    Image(systemName: "checkmark.circle.fill").font(.footnote).foregroundStyle(hex(0x1C9C7B))
                    Text("Done tonight").font(.subheadline).foregroundStyle(vq.textSecondary)
                    Spacer(minLength: 4)
                    Button { router.sheet = .nightCustomize } label: {
                        Image(systemName: "slider.horizontal.3").font(.footnote).foregroundStyle(vq.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Customize Before Sleep")
                    Button("Play again") { store.start(router: router) }
                        .font(.caption.weight(.semibold)).foregroundStyle(gold).buttonStyle(.plain)
                }
                .padding(.horizontal, 14).padding(.vertical, 11)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "moon.stars.fill").font(.footnote).foregroundStyle(gold)
                        Text("BEFORE SLEEP").font(.system(size: 10.5, weight: .bold)).tracking(0.8).foregroundStyle(gold)
                        Spacer()
                        // Settings in plain sight (what to recite, when, the reminder); "⋯" keeps Hide.
                        Button { router.sheet = .nightCustomize } label: {
                            Label("Customize", systemImage: "slider.horizontal.3")
                                .font(.caption.weight(.semibold)).foregroundStyle(gold)
                        }
                        .buttonStyle(.plain)
                        optionsMenu
                    }
                    Text("Recite before you sleep").font(.headline).foregroundStyle(vq.textPrimary)
                    Text(store.selected.map(\.title).joined(separator: " · "))
                        .font(.caption).foregroundStyle(vq.textSecondary).lineLimit(2)
                    HStack {
                        Text(store.selected.count == 1
                            ? "1 recitation · ~\(store.totalMinutes) min"
                            : "\(store.selected.count) recitations · ~\(store.totalMinutes) min")
                            .font(.caption.weight(.medium)).foregroundStyle(vq.textSecondary)
                        Spacer()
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
                store.hideForTonight()
                router.showToast("Before Sleep hidden for tonight", action: VQToastAction(title: "Undo") {
                    VQNightRecitation.shared.unhide()
                })
            } label: { Label("Hide for Tonight", systemImage: "eye.slash") }
        } label: {
            Image(systemName: "ellipsis")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(vq.textSecondary)
                .frame(width: 32, height: 24)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Before Sleep options")
    }
}

// MARK: - Customize sheet

struct VQNightCustomizeSheet: View {
    @ObservedObject private var store = VQNightRecitation.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss
    @State private var minOneWarning = false

    private var fixedTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: store.fixedMinutes / 60, minute: store.fixedMinutes % 60, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                store.fixedMinutes = (parts.hour ?? 22) * 60 + (parts.minute ?? 0)
            }
        )
    }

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
        NavigationStack {
            Form {
                Section {
                    Toggle(isOn: $store.isEnabled) {
                        Label("Show Before Sleep card", systemImage: "moon.stars")
                    }
                } footer: {
                    Text("One-tap recite-along on Home, from the time below until Fajr.")
                }
                .listRowBackground(vq.card)

                if store.isEnabled {
                    Section {
                        Picker("When to show", selection: $store.schedule) {
                            ForEach(VQNightSchedule.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        if store.schedule == .afterIsha {
                            Picker("After Isha", selection: $store.bufferMinutes) {
                                ForEach(VQNightRecitation.bufferOptions, id: \.self) { Text("+\($0) min").tag($0) }
                            }
                            .pickerStyle(.segmented)
                        } else {
                            DatePicker("Show from", selection: fixedTime, displayedComponents: .hourAndMinute)
                        }
                    } header: {
                        Text("When to show")
                    } footer: {
                        Text(store.schedule == .afterIsha
                            ? "\(store.tonightSummary()). Isha follows the city in Reading Plan settings."
                            : "\(store.tonightSummary()).")
                    }
                    .listRowBackground(vq.card)

                    Section {
                        Toggle(isOn: reminder) {
                            Label("Bedtime reminder", systemImage: "bell")
                        }
                    } footer: {
                        Text("One notification when the card opens. None on nights you have already recited or hidden.")
                    }
                    .listRowBackground(vq.card)

                    Section {
                        ForEach(VQNightItem.allCases) { item in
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
                    } footer: {
                        Text("After the three Quls: blow into your hands and wipe over your body, three times.")
                            .foregroundStyle(vq.isDark ? vqGold : hex(0x8A6A1F))
                    }
                    .listRowBackground(vq.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle("Before Sleep")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert("Keep at least one recitation, or turn the card off.", isPresented: $minOneWarning) {
                Button("OK", role: .cancel) {}
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.large])
    }
}

// MARK: - Video Mode: pause between Quls rounds, completion

/// Between rounds of the three Quls: the Sunnah action and a countdown, so the silence never looks
/// like the end. Android: NightQulsPauseCard.
struct VQNightPauseCard: View {
    let round: Int
    let rounds: Int
    let endsAt: Date
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "moon.fill").font(.title2).foregroundStyle(vqGold).accessibilityHidden(true)
            Text("Blow into your hands and wipe over your body")
                .font(.headline).multilineTextAlignment(.center)
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                let seconds = max(0, Int(ceil(endsAt.timeIntervalSince(context.date))))
                Text("Round \(round) of \(rounds) starts in \(seconds)")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.75)).monospacedDigit()
            }
            Button("Continue", action: onContinue)
                .font(.subheadline.weight(.bold)).foregroundStyle(vqGold)
                .padding(.top, 4)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 22).padding(.vertical, 20)
        .frame(maxWidth: 420)
        .background(hex(0x0B2A23), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(vqGold.opacity(0.35), lineWidth: 1))
        .padding(.horizontal, 28)
    }
}

/// After the last recitation: a quiet card with the sleeping dua. Nothing plays and nothing moves
/// on its own; Done closes Video Mode. Android: NightCompletionCard.
struct VQNightCompletionCard: View {
    let onDone: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
                .contentShape(Rectangle()).onTapGesture {}
            VStack(spacing: 0) {
                Image(systemName: "moon.fill").font(.largeTitle).foregroundStyle(vqGold).accessibilityHidden(true)
                Text("Before Sleep complete").font(.title3.weight(.bold)).padding(.top, 10)
                Text("بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا")
                    .font(.system(size: 26)).multilineTextAlignment(.center).padding(.top, 18)
                Text("Bismika Allāhumma amūtu wa aḥyā")
                    .font(.subheadline).italic().foregroundStyle(vqGold).padding(.top, 6)
                Text("In Your name, O Allah, I die and I live.")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center).padding(.top, 4)
                Text("Al-Bukhari 6324").font(.caption2).foregroundStyle(.white.opacity(0.5)).padding(.top, 4)
                Button(action: onDone) {
                    Text("Done").font(.headline).frame(maxWidth: .infinity).frame(height: 48)
                        .background(vqGold, in: RoundedRectangle(cornerRadius: 14))
                        .foregroundStyle(hex(0x07221C))
                }
                .buttonStyle(.plain)
                .padding(.top, 22)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 24).padding(.vertical, 26)
            .frame(maxWidth: 440)
            .background(hex(0x0B2A23), in: RoundedRectangle(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(vqGold.opacity(0.35), lineWidth: 1))
            .padding(.horizontal, 24)
        }
    }
}
