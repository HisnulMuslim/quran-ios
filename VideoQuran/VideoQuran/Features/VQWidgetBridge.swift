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
import QuranViewFeature
import SwiftUI
import UIKit
import WidgetKit

@MainActor
final class VQWidgetBridge {
    static let shared = VQWidgetBridge()

    private var cancellables: Set<AnyCancellable> = []
    private static let planTipKey = "vq.widget.planTipShown"
    private var cachedDailyAyah: VQWidgetSnapshot.DailyAyah?
    private var cachedDailyAyahKey: String?

    func start() {
        guard cancellables.isEmpty else { return }
        Publishers.MergeMany(
            VQKhatmahStore.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            VQNightRecitation.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            VQSettings.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            // The Recitations widget's rows.
            VQProtection.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            VQRuqyah.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            VQCustomRoutines.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            // Daily Ayah & Journey widgets.
            VQQuranDays.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            RecitationMilestoneTracker.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            VQDailyVerseFeed.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher()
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
        refreshDailyAyahIfNeeded()
    }

    private func refreshDailyAyahIfNeeded() {
        guard let entry = VQDailyVerseFeed.shared.todaysVerse else { return }
        let translationId = VQSettings.shared.activeTranslationId
        let key = "\(VQDayKey.key(Date()))_\(entry.sura)_\(entry.startAyah)_\(entry.endAyah)_\(translationId ?? -1)"
        guard key != cachedDailyAyahKey else { return }
        cachedDailyAyahKey = key
        Task {
            let verses = VQQuranRepository.shared.verses(sura: entry.sura, from: entry.startAyah, to: entry.endAyah)
            guard !verses.isEmpty,
                  let ayahs = try? await VQQuranRepository.shared.ayahs(verses, translationId: translationId),
                  !ayahs.isEmpty else { return }
            let arabic = ayahs.map(\.arabic).joined(separator: " ")
            let translation = ayahs.compactMap(\.translation).joined(separator: " ")
            let surahName = VQQuranRepository.shared.quran.suras.first { $0.suraNumber == entry.sura }?.localizedName() ?? "Surah \(entry.sura)"
            self.cachedDailyAyah = VQWidgetSnapshot.DailyAyah(
                sura: entry.sura,
                startAyah: entry.startAyah,
                endAyah: entry.endAyah,
                surahName: surahName,
                reference: entry.reference,
                arabic: arabic,
                translation: translation
            )
            if VQWidgetShared.save(self.makeSnapshot()) {
                WidgetCenter.shared.reloadAllTimelines()
            }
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
            recitations: recitations,
            dailyAyah: cachedDailyAyah ?? VQWidgetSnapshot.fallbackDailyAyah,
            journey: makeJourney(now: now)
        )
    }

    private func makeJourney(now: Date) -> VQWidgetSnapshot.Journey {
        let days = VQQuranDays.shared
        let journal = RecitationMilestoneTracker.shared
        let week = days.week(now: now)
        let fmt = DateFormatter()
        fmt.dateFormat = "EEEEE"
        let activeDay: VQKhatmahDay? = if let active = VQKhatmahStore.shared.activePlan, !active.isPaused {
            VQKhatmahEngine.day(for: active, settings: VQKhatmahStore.shared.prayer, now: now)
        } else {
            nil
        }
        return VQWidgetSnapshot.Journey(
            totalDays: days.totalDays,
            todayMinutes: journal.todaySeconds / 60,
            dailyGoalMinutes: journal.dailyGoalMinutes,
            weekActive: week.map(\.counts),
            weekLabels: week.map { fmt.string(from: $0.date) },
            surahsCount: days.surahsEver.count,
            milestoneLine: activeDay.flatMap { VQMilestones.line(for: $0) },
            todayIndex: week.firstIndex(where: \.isToday),
            totalMinutes: journal.journalTotalSeconds / 60,
            khatmahCompletedPages: activeDay?.completedPages,
            khatmahTotalPages: activeDay != nil ? VQKhatmahEngine.totalPages : nil,
            khatmahJuz: activeDay?.currentJuz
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
        case "journey":
            router.tab = .home
            router.showJournal = true
        case "daily-ayah":
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            let sura = items?.first { $0.name == "sura" }?.value.flatMap(Int.init)
            let start = items?.first { $0.name == "start" }?.value.flatMap(Int.init)
            let end = items?.first { $0.name == "end" }?.value.flatMap(Int.init)
            if let sura, let start {
                router.forYouLaunch = VQVerseEntry(
                    sura: sura, startAyah: start, endAyah: end ?? start,
                    tag: nil, backgroundId: nil, qariId: nil
                )
            } else if let todays = VQDailyVerseFeed.shared.todaysVerse {
                router.forYouLaunch = todays
            }
            router.tab = .forYou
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

/// The widgets page (the More menu, the plan toast, the "widgets" link). Same layout as SalahTimes'
/// WidgetsGuideView: one card per widget with a live preview, then how to add one. iOS has no API
/// for an app to place a widget, so the page shows previews and the steps.
struct VQWidgetGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vq) private var vq
    @State private var theme = VQWidgetTheme.saved

    private var mint: Color { vq.isDark ? hex(0x6FD3B8) : hex(0x0E7A5F) }
    private var palette: VQWidgetPalette { VQWidgetPalette(theme: theme) }

    /// Now; in debug builds VQ_WIDGET_AT=HH:MM previews another time of today.
    private func previewDate(_ now: Date) -> Date {
        #if DEBUG
        if let at = ProcessInfo.processInfo.environment["VQ_WIDGET_AT"]?.split(separator: ":").compactMap({ Int($0) }), at.count == 2 {
            return VQDayKey.date(on: now, minutes: at[0] * 60 + at[1])
        }
        #endif
        return now
    }

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 15)) { context in
                let now = previewDate(context.date)
                let snapshot = VQWidgetBridge.shared.makeSnapshot(now: now)
                let today = VQWidgetState.make(snapshot, at: now)
                let prayerTimes = VQPrayerTimesState.make(snapshot, at: now)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        styleSwitcherCard

                        widgetCard(
                            title: "Prayer Times",
                            description: "The day's prayer times with the Hijri date, the next one highlighted with a live countdown."
                        ) {
                            homeTile(height: 328, margins: false) {
                                VQPrayerTimesWidgetView(state: prayerTimes, size: .large)
                            }
                        }

                        widgetCard(
                            title: "Today",
                            description: "Next prayer with a countdown, and what to read now: your plan block, Morning & Evening, or Before Sleep."
                        ) {
                            homeTile(height: 158) {
                                VQWidgetView(state: today, size: .medium, interactive: false)
                            }
                            HStack {
                                Spacer()
                                homeTile(width: 162, height: 162) {
                                    VQWidgetView(state: today, size: .small, interactive: false)
                                }
                                Spacer()
                            }
                        }

                        widgetCard(
                            title: "Recitations",
                            description: "Your routines, Before Sleep, Morning & Evening and Ruqyah: one tap to recite along."
                        ) {
                            homeTile(height: 158) {
                                VQRecitationsWidgetView(recitations: snapshot.recitations ?? [], size: .medium, interactive: false)
                            }
                        }

                        widgetCard(
                            title: "Daily Ayah",
                            description: "Today’s verse with Arabic, translation, and one tap to watch in For You."
                        ) {
                            homeTile(height: 158, margins: false) {
                                VQDailyAyahWidgetView(ayah: snapshot.dailyAyah ?? VQWidgetSnapshot.fallbackDailyAyah, size: .medium)
                            }
                        }

                        widgetCard(
                            title: "My Qur’an Journey",
                            description: "Your days with the Qur’an, 7-day activity dots, daily goal, and next milestone."
                        ) {
                            homeTile(height: 158, margins: false) {
                                VQJourneyWidgetView(journey: snapshot.journey ?? VQWidgetSnapshot.fallbackJourney, size: .medium)
                            }
                        }

                        widgetCard(
                            title: "Next Prayer",
                            description: "The next prayer time and countdown on your Lock Screen."
                        ) {
                            HStack(spacing: 16) {
                                lockTile(width: 170) { VQWidgetView(state: today, size: .rectangular, interactive: false) }
                                lockTile(width: 72) { VQWidgetView(state: today, size: .circular, interactive: false) }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                            .background(
                                LinearGradient(colors: [Color(white: 0.25), Color(white: 0.1)], startPoint: .top, endPoint: .bottom),
                                in: RoundedRectangle(cornerRadius: 16)
                            )
                        }

                        stepsCard(title: "How to add to your Home Screen", steps: homeSteps)
                        stepsCard(title: "How to add to your Lock Screen", steps: lockSteps)

                        Text("Nothing to set up: the widgets follow your city, reading plan, Before Sleep time and routines in the app.")
                            .font(.footnote)
                            .foregroundStyle(vq.textSecondary)
                            .padding(.horizontal, 4)
                    }
                    .padding(16)
                }
            }
            .background(vq.background)
            .navigationTitle("Widgets")
            .navigationBarTitleDisplayMode(.inline)
            .task { VQWidgetBridge.shared.refresh() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    /// Same as SalahTimes' style switcher: a swatch and name per theme; the choice applies to every
    /// Video Quran widget at once.
    private var styleSwitcherCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Widget Style")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(vq.textPrimary)
                .padding(.horizontal, 16)
            ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(VQWidgetTheme.allCases) { item in
                        let itemPalette = VQWidgetPalette(theme: item)
                        let isSelected = item == theme
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { theme = item }
                            VQWidgetTheme.saved = item
                            WidgetCenter.shared.reloadAllTimelines()
                        } label: {
                            HStack(spacing: 7) {
                                HStack(spacing: 0) {
                                    Rectangle().fill(itemPalette.top)
                                    Rectangle().fill(itemPalette.mint)
                                }
                                .frame(width: 16, height: 16)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(vq.textSecondary.opacity(0.5), lineWidth: 1))
                                Text(item.title)
                                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? mint : vq.textPrimary)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(isSelected ? mint.opacity(0.16) : vq.textSecondary.opacity(0.08), in: Capsule())
                            .overlay(
                                Capsule().stroke(isSelected ? mint : vq.textSecondary.opacity(0.25), lineWidth: isSelected ? 1.5 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .id(item)
                    }
                }
                .padding(.horizontal, 16)
            }
            // The saved style may be past the screen edge: start with it in view.
            .onAppear { proxy.scrollTo(theme, anchor: .center) }
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 18))
    }

    private var homeSteps: [LocalizedStringKey] {
        [
            "Touch and hold an empty area on your Home Screen until the apps jiggle.",
            "Tap **Edit** at the top (or **+** on older iPhones), then tap **Add Widget**.",
            "Search **Video Quran**, choose **Prayer Times**, **Today** or **Recitations**, and tap **Add Widget**.",
        ]
    }

    private var lockSteps: [LocalizedStringKey] {
        [
            "Lock your iPhone, then touch and hold the Lock Screen and tap **Customize**.",
            "Choose **Lock Screen**, then tap the area under the clock.",
            "Pick **Video Quran** › **Next Prayer**, then tap **Done**.",
        ]
    }

    private func widgetCard<Preview: View>(
        title: String,
        description: String,
        @ViewBuilder preview: () -> Preview
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(vq.textPrimary)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(vq.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            preview()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 18))
    }

    private func stepsCard(title: String, steps: [LocalizedStringKey]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(vq.textPrimary)
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(mint)
                        .frame(width: 24, height: 24)
                        .background(mint.opacity(0.16), in: Circle())
                    Text(step)
                        .font(.subheadline)
                        .foregroundStyle(vq.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
    }

    /// A Home Screen widget picture: the widget's own background and corner radius. `margins` adds the
    /// system content margins for widgets that keep them (Prayer Times draws edge to edge).
    private func homeTile<Content: View>(
        width: CGFloat? = nil, height: CGFloat, margins: Bool = true, @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .padding(margins ? 16 : 0)
            .frame(maxWidth: width ?? .infinity)
            .frame(width: width, height: height)
            .background(palette.background)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                if let border = palette.border {
                    RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(border, lineWidth: 1)
                }
            }
            .foregroundStyle(palette.text)
            .environment(\.vqWidgetPalette, palette)
            .environment(\.colorScheme, palette.isLight ? .light : .dark)
            .accessibilityElement(children: .combine)
    }

    private func lockTile<Content: View>(width: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(width: width, height: 72)
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
            .accessibilityElement(children: .combine)
    }
}
