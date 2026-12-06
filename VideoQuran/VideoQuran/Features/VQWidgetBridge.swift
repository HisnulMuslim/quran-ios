//
//  VQWidgetBridge.swift
//  VideoQuran
//
//  Keeps the widgets in step with the app (writes VQWidgetSnapshot to the App Group and reloads
//  them), opens the widgets' links, and offers the "Add widget" guide: iOS has no API for an app
//  to place a widget, so the guide shows live previews and the three steps.
//  Android: ReelsTodayWidget + AppWidgetManager.requestPinAppWidget.
//

import Combine
import SwiftUI
import UIKit
import WidgetKit

@MainActor
final class VQWidgetBridge {
    static let shared = VQWidgetBridge()

    private var cancellables: Set<AnyCancellable> = []
    private static let planTipKey = "vq.widget.planTipShown"

    func start() {
        guard cancellables.isEmpty else { return }
        Publishers.MergeMany(
            VQKhatmahStore.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            VQNightRecitation.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            VQSettings.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            // The Recitations widget's rows.
            VQProtection.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            VQRuqyah.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            VQCustomRoutines.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher()
        )
        // objectWillChange fires before the change lands; settle first (page swipes come in bursts).
        .debounce(for: .seconds(1), scheduler: RunLoop.main)
        .sink { [weak self] _ in self?.refresh() }
        .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
        refresh()
    }

    func refresh() {
        if VQWidgetShared.save(makeSnapshot()) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    func makeSnapshot(now: Date = Date()) -> VQWidgetSnapshot {
        let khatmah = VQKhatmahStore.shared
        let prayer = khatmah.prayer
        let night = VQNightRecitation.shared

        var plan: VQWidgetSnapshot.Plan?
        if let active = khatmah.activePlan {
            let tomorrow = VQDayKey.adding(days: 1, to: now)
            let days = [now, tomorrow].map { date -> VQKhatmahDay in VQKhatmahEngine.day(for: active, settings: prayer, now: date) }
            let today = days[0]
            plan = VQWidgetSnapshot.Plan(
                name: active.name,
                currentPage: today.plan.currentPage,
                currentJuz: today.currentJuz,
                completedPages: today.completedPages,
                isPaused: active.isPaused,
                days: zip([now, tomorrow], days).map { date, day in
                    VQWidgetSnapshot.PlanDay(
                        dateKey: VQDayKey.key(date),
                        blocks: day.blocks.map { block in
                            VQWidgetSnapshot.Block(
                                slotIndex: block.slotIndex, prayer: block.prayer, startPage: block.startPage,
                                endPage: block.endPage, resumePage: block.resumePage, surahSpan: block.surahSpan,
                                isCompleted: block.isCompleted, reminderMinutes: block.reminderMinutes
                            )
                        },
                        allDone: day.isAllTodayDone
                    )
                }
            )
        }

        let lastPage = VQSettings.shared.lastReadPage
        return VQWidgetSnapshot(
            prayer: .init(
                cityName: prayer.cityName, latitude: prayer.latitude, longitude: prayer.longitude,
                method: prayer.method, madhab: prayer.madhab
            ),
            plan: plan,
            night: .init(
                enabled: night.isEnabled, afterIsha: night.schedule == .afterIsha, bufferMinutes: night.bufferMinutes,
                fixedMinutes: night.fixedMinutes, completedNightKey: night.completedNightKey,
                hiddenNightKey: night.hiddenNightKey, recitationCount: night.selected.count, totalMinutes: night.totalMinutes
            ),
            lastRead: lastPage > 1 ? .init(page: lastPage, surahName: VQKhatmahEngine.surahName(page: lastPage)) : nil,
            hijriOffset: VQSettings.shared.hijriOffset,
            protection: .init(
                enabled: VQProtection.shared.isEnabled, completedKeys: VQProtection.shared.completedKeys,
                hiddenKey: VQProtection.shared.hiddenKey,
                // Short, for the widget's narrow card: "Kursi & 3 Quls".
                summary: VQProtection.shared.selected.map { $0 == .kursi ? "Kursi" : "3 Quls" }.joined(separator: " & "),
                totalMinutes: VQProtection.shared.totalMinutes
            ),
            recitations: recitations
        )
    }

    /// The Recitations card's rows, My routines first (the presets have the Today widget and card too).
    private var recitations: [VQWidgetSnapshot.Recitation] {
        func count(_ n: Int) -> String { n == 1 ? "1 recitation" : "\(n) recitations" }
        let night = VQNightRecitation.shared
        let protection = VQProtection.shared
        let ruqyah = VQRuqyah.shared
        let custom = VQCustomRoutines.shared.routines.map {
            VQWidgetSnapshot.Recitation(id: $0.id, kind: .custom, title: $0.name, detail: "\(count($0.items.count)) · ~\($0.minutes) min", minutes: $0.minutes)
        }
        return custom + [
            .init(id: "night", kind: .night, title: "Before Sleep", detail: "\(count(night.selected.count)) · ~\(night.totalMinutes) min", minutes: night.totalMinutes),
            .init(
                id: "protection", kind: .protection, title: "Morning & Evening",
                detail: "\(protection.selected.map(\.shortTitle).joined(separator: " & ")) · ~\(protection.totalMinutes) min",
                minutes: protection.totalMinutes
            ),
            .init(id: "ruqyah", kind: .ruqyah, title: "Ruqyah", detail: "\(count(ruqyah.entries.count)) · ~\(ruqyah.totalMinutes) min", minutes: ruqyah.totalMinutes),
        ]
    }

    // MARK: Links

    func open(_ url: URL) {
        guard url.scheme == VQWidgetLink.scheme else { return }
        let router = VQRouter.shared
        switch url.host {
        case "plan":
            if let block = VQKhatmahStore.shared.isActive ? VQKhatmahStore.shared.today()?.nextPending : nil {
                router.openReader(VQReaderTarget(page: block.resumePage))
            } else {
                router.tab = .home
                router.sheet = .khatmah
            }
        case "night":
            router.tab = .home
            VQNightRecitation.shared.start(router: router)
        case "read":
            let page = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "page" }?.value.flatMap(Int.init) ?? VQSettings.shared.lastReadPage
            router.openReader(VQReaderTarget(page: min(max(page, 1), VQKhatmahEngine.totalPages)))
        case "protection":
            let period = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "period" }?.value.flatMap(VQProtectionPeriod.init(rawValue:))
            router.tab = .home
            VQProtection.shared.start(period, router: router)
        case "recite":
            let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value
            router.tab = .home
            switch id {
            case "night", nil: VQNightRecitation.shared.start(router: router)
            case "protection": VQProtection.shared.start(router: router)
            case "ruqyah": VQRuqyah.shared.start(router: router)
            case let id?:
                if VQCustomRoutines.shared.routine(id) != nil {
                    VQCustomRoutines.shared.start(id, router: router)
                } else {
                    router.showToast("That routine was deleted")
                }
            }
        case "prayers":
            router.openPrayerTimes()
        default:
            break
        }
    }

    /// Once, after the first reading plan is created: point at the widget.
    func offerAfterPlanCreated() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.planTipKey) else { return }
        defaults.set(true, forKey: Self.planTipKey)
        VQRouter.shared.showToast(
            "Plan ready · see it on your Home Screen",
            action: VQToastAction(title: "Add Widget") { VQRouter.shared.sheet = .widgets }
        )
    }
}

// MARK: - Guide

struct VQWidgetGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vq) private var vq
    #if DEBUG
    @State private var kind = ProcessInfo.processInfo.environment["VQ_WIDGET_LOCK"] == nil ? 0 : 1
    #else
    @State private var kind = 0
    #endif

    private var state: VQWidgetState {
        VQWidgetState.make(VQWidgetBridge.shared.makeSnapshot(), at: previewDate)
    }

    /// Now; in debug builds VQ_WIDGET_AT=HH:MM previews another time of today.
    private var previewDate: Date {
        #if DEBUG
        if let at = ProcessInfo.processInfo.environment["VQ_WIDGET_AT"]?.split(separator: ":").compactMap({ Int($0) }), at.count == 2 {
            return VQDayKey.date(on: Date(), minutes: at[0] * 60 + at[1])
        }
        #endif
        return Date()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Picker("Where", selection: $kind) {
                        Text("Home Screen").tag(0)
                        Text("Lock Screen").tag(1)
                    }
                    .pickerStyle(.segmented)

                    if kind == 0 { homePreviews } else { lockPreviews }

                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(index + 1)")
                                    .font(.subheadline.weight(.bold))
                                    .frame(width: 28, height: 28)
                                    .background(VQWidgetPalette.mint.opacity(0.25), in: Circle())
                                Text(step).font(.subheadline).foregroundStyle(vq.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(vq.card, in: RoundedRectangle(cornerRadius: 16))

                    Label {
                        Text("Nothing to set up: the widgets follow your city, reading plan, Before Sleep time and routines in the app.")
                    } icon: {
                        Image(systemName: "sparkles")
                    }
                    .font(.footnote)
                    .foregroundStyle(vq.textSecondary)
                }
                .padding(20)
            }
            .background(vq.background)
            .navigationTitle("Add a Widget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private var steps: [LocalizedStringKey] {
        kind == 0
            ? [
                "Go to your Home Screen and **touch and hold** an empty area until the apps jiggle.",
                "Tap **Edit** at the top, then **Add Widget** (on older iPhones tap **+**).",
                "Search **Video Quran**, swipe to **Today**, **Prayer Times** or **Recitations** in the size you like, and tap **Add Widget**.",
            ]
            : [
                "Lock your iPhone, then **touch and hold** the Lock Screen and tap **Customize**.",
                "Choose **Lock Screen**, then tap the area under the clock.",
                "Pick **Video Quran** › **Next Prayer**, then tap **Done**.",
            ]
    }

    private var homePreviews: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                preview(.small, width: 158, height: 158)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Small").font(.subheadline.weight(.semibold))
                    Text("Next prayer and countdown, with your next reading underneath.")
                        .font(.caption).foregroundStyle(vq.textSecondary)
                }
            }
            preview(.medium, width: 338, height: 158)
            Text("Today: medium and large add your plan block, Before Sleep or Morning & Evening, with a Read or Recite button.")
                .font(.caption).foregroundStyle(vq.textSecondary)
            VQPrayerTimesWidgetView(state: VQPrayerTimesState.make(VQWidgetBridge.shared.makeSnapshot(), at: Date()), size: .medium)
                .padding(16)
                .frame(width: 338, height: 158)
                .background(VQWidgetPalette.background)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .environment(\.colorScheme, .dark)
                .accessibilityElement(children: .combine)
                .padding(.top, 6)
            Text("Prayer Times: the day's times with the Hijri date, the next one highlighted.")
                .font(.caption).foregroundStyle(vq.textSecondary)
            VQRecitationsWidgetView(recitations: VQWidgetBridge.shared.makeSnapshot().recitations ?? [], size: .medium, interactive: false)
                .padding(16)
                .frame(width: 338, height: 158)
                .background(VQWidgetPalette.background)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .environment(\.colorScheme, .dark)
                .accessibilityElement(children: .combine)
                .padding(.top, 6)
            Text("Recitations: your routines, Before Sleep, Morning & Evening and Ruqyah, each one tap from reciting along.")
                .font(.caption).foregroundStyle(vq.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var lockPreviews: some View {
        HStack(spacing: 16) {
            preview(.rectangular, width: 170, height: 72, lock: true)
            preview(.circular, width: 72, height: 72, lock: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(
            LinearGradient(colors: [Color(white: 0.25), Color(white: 0.1)], startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: 20)
        )
    }

    private func preview(_ size: VQWidgetSize, width: CGFloat, height: CGFloat, lock: Bool = false) -> some View {
        VQWidgetView(state: state, size: size, interactive: false)
            .padding(lock ? 0 : 16)
            .frame(width: width, height: height)
            .background {
                if !lock { VQWidgetPalette.background }
            }
            .clipShape(RoundedRectangle(cornerRadius: lock ? 0 : 22, style: .continuous))
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
            .accessibilityElement(children: .combine)
    }
}
