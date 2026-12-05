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

// MARK: - Sheet

struct VQJournalSheet: View {
    @ObservedObject private var journal = RecitationMilestoneTracker.shared
    @ObservedObject private var khatmah = VQKhatmahStore.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false
    @AppStorage(VQHasanat.showKey) private var showHasanat = true

    private var accent: Color { vq.isDark ? hex(0x6FD3B8) : vq.accent }

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 5)) { _ in
                List {
                    Section {
                        hero
                    } footer: {
                        Label("Private • Stored only on this device", systemImage: "lock.fill")
                    }
                    .listRowBackground(vq.card)

                    Section("Last 7 Days") { weekStrip }
                        .listRowBackground(vq.card)

                    Section {
                        HStack {
                            stat("Total Time", VQJournal.format(journal.journalTotalSeconds))
                            Divider()
                            stat("Active Days", "\(journal.activeDays)")
                            Divider()
                            stat("Jumu’ah Time", VQJournal.format(journal.journalFridaySeconds))
                        }
                    }
                    .listRowBackground(vq.card)

                    Section("Gentle Daily Goal") {
                        Picker("Daily Goal", selection: Binding(get: { journal.dailyGoalMinutes }, set: { journal.setDailyGoalMinutes($0) })) {
                            ForEach(RecitationMilestoneTracker.dailyGoalOptions, id: \.self) { Text("\($0)m").tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    .listRowBackground(vq.card)

                    Section {
                        Toggle("Show Hasanat Estimate", isOn: $showHasanat)
                    } footer: {
                        Text("\(VQHasanat.hadithText) · \(VQHasanat.hadithReference). Shown as an estimate (≈); the reward is Allah’s, and He multiplies it for whom He wills.")
                    }
                    .listRowBackground(vq.card)

                    Section {
                        Button {
                            dismiss()
                            router.sheet = .khatmah
                        } label: {
                            HStack {
                                Image(systemName: "calendar.badge.checkmark").foregroundStyle(accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Reading Plan").foregroundStyle(vq.textPrimary)
                                    Text(planSubtitle).font(.caption).foregroundStyle(vq.textSecondary)
                                }
                            }
                        }
                    }
                    .listRowBackground(vq.card)

                    Section {
                        Button("Clear Journal History", role: .destructive) { confirmClear = true }
                    }
                    .listRowBackground(vq.card)
                }
                .scrollContentBackground(.hidden)
                .background(vq.background)
            }
            .navigationTitle("My Qur’an Journal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Clear Reading Journal?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear", role: .destructive) {
                    journal.clearReadingJournal()
                    router.showToast("Reading journal cleared")
                }
            } message: {
                Text("This clears your private daily and lifetime reading log on this device.")
            }
        }
        .tint(accent)
        .presentationDetents([.large])
    }

    private var planSubtitle: String {
        guard let day = khatmah.today() else { return "Set a 30/60/120-day Khatmah synced with your 5 prayers" }
        if day.plan.isPaused { return "Paused · Juz’ \(day.currentJuz) · Page \(day.plan.currentPage) / 604" }
        return "Juz’ \(day.currentJuz) · Page \(day.plan.currentPage) / 604 · \(day.completedBlocksToday)/\(day.blocks.count) today"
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
                    : "\(VQJournal.format(journal.todaySeconds)) of \(journal.dailyGoalMinutes)m daily goal")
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
            Text(value).font(.headline.monospacedDigit())
            Text(title).font(.caption).foregroundStyle(vq.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}
