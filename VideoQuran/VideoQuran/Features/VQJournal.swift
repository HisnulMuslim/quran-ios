//
//  VQJournal.swift
//  VideoQuran
//
//  My Qur'an Journal (Android RecitationMilestoneTracker journal + ReelsReadingJournalSheet):
//  a private on-device log of active time. As on Android it is the same clock as the studio's
//  watermark tiers: time counts while the app is in use (a touch within 60 s) or recitation plays.
//

import Combine
import QuranViewFeature
import SwiftUI
import UIKit

/// The journal's data now lives in the shared RecitationMilestoneTracker (one clock for the Journal
/// and the studio's watermark tiers, as on Android). This keeps the formatting and the one-time import
/// of the journal Video Quran kept in its own file before.
@MainActor
enum VQJournal {
    private static var legacyFileURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("reading_journal.json")
    }

    private struct LegacySnapshot: Decodable {
        var daily: [String: Int]
        var total: Int
        var friday: Int
        var goal: Int
    }

    static func importLegacyFileIfNeeded() {
        let url = legacyFileURL
        guard let data = try? Data(contentsOf: url) else { return }
        if let legacy = try? JSONDecoder().decode(LegacySnapshot.self, from: data) {
            RecitationMilestoneTracker.shared.importLegacyJournal(
                daily: legacy.daily, total: legacy.total, friday: legacy.friday, goalMinutes: legacy.goal
            )
        }
        try? FileManager.default.removeItem(at: url)
    }

    static func format(_ seconds: Int) -> String {
        let minutes = seconds / 60
        if minutes < 1 { return seconds > 0 ? "<1m" : "0m" }
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }
}

// MARK: - My Qur'an Journey

/// The Journal as a journey, not a statistics page: a short story of the week, days with the
/// Qur'an (never resets), the Khatmah path, the surah map, hasanat (Tirmidhi 2910) and time.
struct VQJournalSheet: View {
    var asPage: Bool = false
    @ObservedObject private var journal = RecitationMilestoneTracker.shared
    @ObservedObject private var khatmah = VQKhatmahStore.shared
    @ObservedObject private var days = VQQuranDays.shared
    @ObservedObject private var hasanat = VQHasanat.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false
    @State private var selectedSura: Int?
    @AppStorage(VQHasanat.showKey) private var showHasanat = true

    private var accent: Color { vq.isDark ? hex(0x6FD3B8) : vq.accent }
    private var hasJourney: Bool {
        journal.journalTotalSeconds > 0 || days.totalDays > 0 || !days.surahsEver.isEmpty
    }

    var body: some View {
        VQSheetStack(asPage: asPage) {
            ScrollViewReader { proxy in
            TimelineView(.periodic(from: .now, by: 5)) { _ in
                List {
                    Section {
                        hero
                        Text(weekStory).font(.subheadline).foregroundStyle(vq.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    } footer: {
                        Label("Private • Stored only on this device", systemImage: "lock.fill")
                    }
                    .listRowBackground(vq.card)

                    Section {
                        VStack(alignment: .leading, spacing: 12) {
                            VQMonthCalendar()
                            HStack {
                                stat("This Month", "\(days.daysThisMonth)")
                                Divider()
                                stat("All Time", "\(days.totalDays)")
                                if let best = days.bestMonth {
                                    Divider()
                                    stat("Best · \(best.label)", "\(best.days)")
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text("Days with the Qur’an")
                    } footer: {
                        Text(VQQuranDays.consistencyHadith)
                    }
                    .listRowBackground(vq.card)

                    VQMonthlyRecapSection()
                        .id("recap")
                        .listRowBackground(vq.card)

                    Section("Khatmah Path") { khatmahPath }
                        .listRowBackground(vq.card)

                    Section {
                        surahMap
                            .id("surahMap")
                    } header: {
                        Text("Surah Map · \(days.surahsEver.count) of 114")
                    } footer: {
                        Text("A surah lights up when you read or listen to it. Tap any surah to open it.")
                    }
                    .listRowBackground(vq.card)

                    if showHasanat {
                        Section {
                            let allHasanat = days.hasanat(lastDays: nil)
                            if allHasanat <= 0 {
                                Text("Complete a Reading Plan block to see your letter-based estimate.")
                                    .font(.subheadline)
                                    .foregroundStyle(vq.textSecondary)
                            } else {
                                HStack {
                                    stat("Today", "≈ \(VQHasanat.format(days.hasanat(lastDays: 1)))")
                                    Divider()
                                    stat("7 Days", "≈ \(VQHasanat.format(days.hasanat(lastDays: 7)))")
                                    Divider()
                                    stat("All", "≈ \(VQHasanat.format(allHasanat))")
                                }
                            }
                        } header: {
                            Text("Hasanat · Reading Plan pages")
                        } footer: {
                            Text("\(VQHasanat.hadithText) · \(VQHasanat.hadithReference). An estimate (≈) from the letters you read; the reward is Allah’s, and He multiplies it for whom He wills.")
                        }
                        .listRowBackground(vq.card)
                    }

                    Section("Time · Last 7 Days") {
                        weekStrip
                        HStack {
                            stat("Total Time", VQJournal.format(journal.journalTotalSeconds))
                            Divider()
                            stat("Jumu’ah Time", VQJournal.format(journal.journalFridaySeconds))
                        }
                    }
                    .listRowBackground(vq.card)
                }
                .scrollContentBackground(.hidden)
                .background(vq.background)
            }
            #if DEBUG
            // `-vqJournalScroll recap|surahMap` (launch argument) scrolls there, for screenshots.
            .task {
                guard let target = UserDefaults.standard.string(forKey: "vqJournalScroll") else { return }
                try? await Task.sleep(for: .seconds(1.5))
                withAnimation { proxy.scrollTo(target, anchor: .top) }
            }
            #endif
            }
            .navigationTitle("My Qur’an Journey")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(asPage ? .hidden : .automatic, for: .tabBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Menu("Daily Goal (\(journal.dailyGoalMinutes)m)") {
                            Picker("Daily Goal", selection: Binding(get: { journal.dailyGoalMinutes }, set: { journal.setDailyGoalMinutes($0) })) {
                                ForEach(RecitationMilestoneTracker.dailyGoalOptions, id: \.self) { Text("\($0) minutes").tag($0) }
                            }
                        }
                        Toggle("Show Hasanat Estimate", isOn: $showHasanat)
                        Divider()
                        Button("Clear Journey History", role: .destructive) { confirmClear = true }
                            .disabled(!hasJourney)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("Journey options")
                }
                if !asPage {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
            }
            .confirmationDialog("Clear Your Journey?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear", role: .destructive) {
                    journal.clearReadingJournal()
                    days.clearJourney()
                    router.showToast("Journey cleared")
                }
            } message: {
                Text("This clears your private time log, days with the Qur’an, surah map and hasanat on this device.")
            }
        }
        .tint(accent)
    }

    /// "In the last 7 days you spent 42m with the Qur'an on 5 days, with Al-Mulk, Al-Kahf and 3 more."
    private var weekStory: String {
        let dayCount = days.daysInLast(7)
        let seconds = journal.last7Days.reduce(0) { $0 + $1.seconds }
        guard dayCount > 0 || seconds > 0 else {
            return "Your journey starts with a single ayah. Open the Qur’an today, even for a minute."
        }
        let effectiveDays = (dayCount == 0 && seconds > 0) ? 1 : dayCount
        var story = "In the last 7 days you spent \(VQJournal.format(seconds)) with the Qur’an on \(effectiveDays) day\(effectiveDays == 1 ? "" : "s")"
        let names = days.surahs(lastDays: 7).map { VQSurahNames.english($0) }
        if !names.isEmpty {
            let shown = names.prefix(3).joined(separator: ", ")
            story += names.count > 3 ? ", with \(shown) and \(names.count - 3) more" : ", with \(shown)"
        }
        story += "."
        if showHasanat, days.hasanat(lastDays: 7) > 0 {
            story += " About \(VQHasanat.format(days.hasanat(lastDays: 7))) hasanat from your plan pages, in sha Allah."
        }
        return story
    }

    @ViewBuilder
    private var khatmahPath: some View {
        if let day = khatmah.today() {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 2) {
                    ForEach(1 ... 30, id: \.self) { juz in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(juz < day.currentJuz ? vqGold : (juz == day.currentJuz ? accent : vq.pillBg))
                            .frame(height: juz == day.currentJuz ? 14 : 10)
                    }
                }
                Text("Juz’ \(day.currentJuz) of 30 · Page \(day.plan.currentPage) of 604").font(.subheadline.weight(.semibold))
                if let milestone = VQMilestones.line(for: day) {
                    Label(milestone, systemImage: "flag.checkered").font(.caption.weight(.semibold)).foregroundStyle(vq.isDark ? vqGold : hex(0x8A6A1F))
                }
                if day.plan.completedKhatmahCount > 0 {
                    Text("Khatmahs completed: \(day.plan.completedKhatmahCount) · MashaAllah").font(.caption).foregroundStyle(vq.textSecondary)
                }
                Button { router.sheet = .khatmah } label: { Text("Open Reading Plan").font(.subheadline.weight(.semibold)) }
            }
            .padding(.vertical, 4)
        } else {
            Button { router.sheet = .khatmah } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Start a Reading Plan").foregroundStyle(vq.textPrimary)
                    Text("Even 1 page a day finishes the Qur’an in under two years").font(.caption).foregroundStyle(vq.textSecondary)
                }
            }
        }
    }

    /// A plain Grid: a lazy grid inside a List row loops its self-sizing (and crashes).
    private var surahMap: some View {
        VStack(spacing: 8) {
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                ForEach(0 ..< 12, id: \.self) { row in
                    GridRow {
                        ForEach(1 ... 10, id: \.self) { column in
                            let sura = row * 10 + column
                            if sura <= 114 {
                                let lit = days.surahsEver.contains(sura)
                                let isSelected = selectedSura == sura
                                Button {
                                    selectedSura = isSelected ? nil : sura
                                } label: {
                                    Text("\(sura)")
                                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                        .frame(maxWidth: .infinity, minHeight: 24)
                                        .foregroundStyle(lit ? hex(0x07221C) : vq.textSecondary)
                                        .background(lit ? vqGold : vq.pillBg, in: RoundedRectangle(cornerRadius: 5))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 5)
                                                .stroke(isSelected ? accent : .clear, lineWidth: 1.5)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(VQSurahNames.english(sura)): \(lit ? "read" : "not yet")")
                            } else {
                                Color.clear.frame(height: 24)
                            }
                        }
                    }
                }
            }
            if let num = selectedSura {
                let lit = days.surahsEver.contains(num)
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(num) · \(VQSurahNames.english(num))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(vq.textPrimary)
                        Text(lit ? "Read" : "Not yet")
                            .font(.caption)
                            .foregroundStyle(vq.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Button {
                        router.openReader(sura: num)
                    } label: {
                        Text("Open")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(vq.isDark ? hex(0x07221C) : .white)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(vq.pillBg, in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(.vertical, 4)
    }

    private var hero: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle().stroke(vq.pillBg, lineWidth: 8)
                Circle().trim(from: 0, to: journal.todayGoalProgress)
                    .stroke(journal.isTodayGoalMet ? vqGold : accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: journal.isTodayGoalMet ? "checkmark" : "book.fill")
                    .foregroundStyle(journal.isTodayGoalMet ? vqGold : accent)
            }
            .frame(width: 64, height: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text("Today").font(.caption.weight(.semibold)).foregroundStyle(vq.textSecondary)
                Text(VQJournal.format(journal.todaySeconds)).font(.title.weight(.bold)).monospacedDigit()
                Text(journal.isTodayGoalMet
                    ? "Daily goal reached — Alhamdulillah"
                    : (journal.todaySeconds <= 0
                        ? "Ready when you are · \(journal.dailyGoalMinutes)m daily goal"
                        : "\(VQJournal.format(journal.todaySeconds)) of \(journal.dailyGoalMinutes)m daily goal"))
                    .font(.caption).foregroundStyle(journal.isTodayGoalMet ? vqGold : vq.textSecondary)
            }
        }
        .padding(.vertical, 6)
    }

    private var weekStrip: some View {
        let goal = Double(max(1, journal.dailyGoalMinutes) * 60)
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(journal.last7Days) { day in
                VStack(spacing: 6) {
                    Text(day.seconds > 0 ? VQJournal.format(day.seconds) : "–")
                        .font(.caption2.monospacedDigit()).foregroundStyle(vq.textSecondary)
                    GeometryReader { proxy in
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Double(day.seconds) >= goal ? vqGold : accent.opacity(day.seconds > 0 ? 0.85 : 0.15))
                                .frame(height: max(4, proxy.size.height * min(Double(day.seconds) / goal, 1)))
                        }
                    }
                    .frame(height: 56)
                    Text(day.date.formatted(.dateTime.weekday(.narrow)))
                        .font(.caption.weight(Calendar.current.isDateInToday(day.date) ? .bold : .regular))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.headline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption).foregroundStyle(vq.textSecondary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Home row

/// The quick way into My Qur'an Journey from Home: days this month and surahs so far, with this
/// week's dots when no Reading Plan card is already showing them.
struct VQJourneyHomeRow: View {
    var showWeek: Bool
    @ObservedObject private var days = VQQuranDays.shared
    @ObservedObject private var journal = RecitationMilestoneTracker.shared
    @Environment(\.vq) private var vq

    private var subtitle: String {
        let count = days.daysThisMonth
        let surahs = days.surahsEver.count
        if count == 0, surahs == 0 { return "Your journey starts with a single ayah" }
        let daysText = "\(count) day\(count == 1 ? "" : "s") this month"
        return surahs > 0 ? "\(daysText) · \(surahs) of 114 surahs" : daysText
    }

    var body: some View {
        let _ = journal.journalDailySeconds.count // a minute of Journal time adds today
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "map.fill").foregroundStyle(vq.isDark ? vqGold : hex(0x8A6A1F))
                VStack(alignment: .leading, spacing: 2) {
                    Text("My Qur’an Journey").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                    Text(subtitle).font(.caption).foregroundStyle(vq.textSecondary).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    .foregroundStyle(vq.textSecondary).accessibilityHidden(true)
            }
            if showWeek { VQWeekDots(compact: true) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Below the Journey row on Today when there is no Reading Plan: the way into the plan survey.
struct VQPlanPromptRow: View {
    @Environment(\.vq) private var vq

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "calendar.badge.plus").foregroundStyle(vq.isDark ? vqGold : vq.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text("Make a Reading Plan").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                Text("4 quick questions to find your pace").font(.caption).foregroundStyle(vq.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                .foregroundStyle(vq.textSecondary).accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}
