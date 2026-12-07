//
//  VQKhatmahViews.swift
//  VideoQuran
//
//  Reading Plan UI (Android ReelsKhatmahSheet): Home card, Today / My Plans,
//  new-plan setup and Schedule & Prayer settings — native presentation, Android rules.
//

import CoreLocation
import QuranKit
import SwiftUI

// MARK: - Home card

struct VQKhatmahHomeCard: View {
    @ObservedObject private var store = VQKhatmahStore.shared
    @ObservedObject private var hasanat = VQHasanat.shared
    @AppStorage(VQHasanat.showKey) private var showHasanat = true
    @EnvironmentObject private var router: VQRouter
    @EnvironmentObject private var player: VQAudioPlayer
    @Environment(\.vq) private var vq
    @State private var earlierBlocksPrompt: VQKhatmahEarlierBlocksPrompt?

    var body: some View {
        TimelineView(.everyMinute) { context in
            if let day = store.today(now: context.date) {
                content(day, now: context.date)
            }
        }
    }

    @ViewBuilder
    private func content(_ day: VQKhatmahDay, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("READING PLAN").font(.system(size: 10, weight: .bold)).tracking(0.4).foregroundStyle(vq.textSecondary)
                Text("· Juz' \(day.currentJuz) · \(day.completedPages + (day.plan.justCompletedKhatmah ? 0 : 1)) / 604")
                    .font(.caption.weight(.semibold)).foregroundStyle(vq.textPrimary)
                Spacer()
                Button { router.sheet = .khatmah } label: {
                    HStack(spacing: 2) { Text("Manage"); Image(systemName: "chevron.right").font(.caption2.weight(.bold)) }
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(vq.textSecondary)
            }

            HStack(alignment: .center) {
                VQWeekDots(compact: true)
                Spacer(minLength: 6)
                Text(daysLine).font(.caption2.weight(.semibold)).foregroundStyle(vq.textSecondary)
                    .multilineTextAlignment(.trailing).lineLimit(2)
            }

            if day.plan.isPaused {
                Text("Plan Paused · Page \(day.plan.currentPage) of 604").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                VQPill(filled: true, action: { VQKhatmahStore.shared.resume() }) { Label("Resume Plan", systemImage: "play.fill") }
            } else if day.plan.justCompletedKhatmah {
                Text("MashaAllah — Khatmah Complete!").font(.subheadline.weight(.bold)).foregroundStyle(vqGold)
                VQPill(filled: true, action: { VQKhatmahStore.shared.acknowledgeCompletion() }) { Text("Begin New Khatmah") }
            } else if let block = day.nextPending {
                HStack(spacing: 6) {
                    Circle().fill(day.isNextReadyNow ? hex(0x1C9C7B) : vq.textSecondary.opacity(0.5)).frame(width: 7, height: 7)
                    Text(statusLine(block, day)).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary).lineLimit(1).minimumScaleFactor(0.8)
                }
                if day.plan.style == .fiveSalah {
                    HStack(spacing: 6) {
                        ForEach(day.blocks) { b in
                            Button {
                                if let prompt = VQKhatmahEarlierBlocksPrompt.resolve(b, in: day.blocks) {
                                    earlierBlocksPrompt = prompt
                                } else {
                                    router.openReader(VQReaderTarget(page: b.resumePage))
                                }
                            } label: {
                                Text(b.prayer?.title ?? "")
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity).padding(.vertical, 7)
                                    .foregroundStyle(b.isCompleted ? vq.onAccentFill : vq.textPrimary)
                                    .background(b.isCompleted ? vq.accentFill : (b.id == block.id ? vq.pillBg : .clear), in: RoundedRectangle(cornerRadius: 8))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(b.id == block.id ? vq.activeBorder : vq.stroke, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                HStack(spacing: 10) {
                    VQPill(filled: true, action: { router.openReader(VQReaderTarget(page: block.resumePage)) }) {
                        Label(block.readLabel, systemImage: "book")
                    }
                    VQPill(action: { listen(block) }) { Label("Listen", systemImage: "headphones") }
                        .frame(maxWidth: 120)
                }
                motivation(day, now: now)
            } else {
                Text("Today complete").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                if let minutes = day.tomorrowFajrReminderMinutes {
                    Text("Next \(nextSlotName(day)) (\(VQPrayerTimes.format12h(minutes)))").font(.caption).foregroundStyle(vq.textSecondary)
                }
                motivation(day, now: now)
            }
        }
        .padding(16)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(vq.stroke, lineWidth: 1))
        .sheet(item: $earlierBlocksPrompt) { prompt in
            VQKhatmahEarlierBlocksSheet(
                prompt: prompt,
                onStartFromFirstUnread: { first in
                    earlierBlocksPrompt = nil
                    router.openReader(VQReaderTarget(page: first.resumePage))
                },
                onMarkEarlierAndReadTarget: { prompt in
                    store.markEarlierDone(prompt)
                    earlierBlocksPrompt = nil
                    router.openReader(VQReaderTarget(page: prompt.targetBlock.startPage))
                },
                onJustOpenTarget: { target in
                    earlierBlocksPrompt = nil
                    router.openReader(VQReaderTarget(page: target.startPage))
                }
            )
        }
    }

    /// The next landmark and one line of plan math (Tirmidhi / Bukhari references included).
    @ViewBuilder
    private func motivation(_ day: VQKhatmahDay, now: Date) -> some View {
        let _ = hasanat.isReady // refresh once letter counts load
        VStack(alignment: .leading, spacing: 4) {
            if let intention = VQPlanIntention.get(store.activePlanId) {
                Text("“\(intention)” · your intention")
                    .font(.caption).italic().foregroundStyle(vq.textSecondary).lineLimit(2)
            }
            if let milestone = VQMilestones.line(for: day) {
                Label(milestone, systemImage: "flag.checkered")
                    .font(.caption.weight(.semibold)).foregroundStyle(vq.isDark ? vqGold : hex(0x8A6A1F))
            }
            if let line = VQMotivation.line(for: day, showHasanat: showHasanat, now: now) {
                Text(line).font(.caption).foregroundStyle(vq.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            VQCommunityLine().padding(.top, 2)
        }
    }

    private var daysLine: String {
        let count = VQQuranDays.shared.daysThisMonth
        return count == 1 ? "1 day with the Qur’an\nthis month" : "\(count) days with the Qur’an\nthis month"
    }

    private func nextSlotName(_ day: VQKhatmahDay) -> String {
        if day.plan.style == .fiveSalah { return "after \((day.plan.readingSalahs.first ?? .fajr).title)" }
        return store.prayer.dailyAnchor.map { "after \($0.title)" } ?? "daily block"
    }

    private func statusLine(_ block: VQKhatmahBlock, _ day: VQKhatmahDay) -> String {
        let timing = day.isNextReadyNow ? "Ready now" : block.reminderMinutes.map { VQPrayerTimes.format12h($0) } ?? ""
        let parts = [block.title, timing, "\(block.pagesLabel) (\(block.surahSpan))"].filter { !$0.isEmpty }
        return parts.joined(separator: " · ")
    }

    private func listen(_ block: VQKhatmahBlock) {
        guard let first = VQQuranRepository.shared.page(block.resumePage)?.firstVerse,
              let last = VQQuranRepository.shared.page(block.endPage)?.lastVerse else { return }
        player.play(first.array(to: last))
    }
}

// MARK: - Sheet

struct VQKhatmahSheet: View {
    @ObservedObject private var store = VQKhatmahStore.shared
    @EnvironmentObject private var router: VQRouter
    @EnvironmentObject private var player: VQAudioPlayer
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    private enum Tab: String, CaseIterable { case today = "Today", plans = "My Plans" }
    @State private var tab: Tab = .today
    @State private var path: [Route] = []
    @State private var pendingToggle: VQKhatmahToggleRequest?
    @State private var earlierBlocksPrompt: VQKhatmahEarlierBlocksPrompt?

    enum Route: Hashable { case newPlan, settings }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if store.plans.isEmpty {
                    VQNewPlanFlow(isFirst: true) { path = [] }
                } else {
                    List {
                        Section {
                            Picker("View", selection: $tab) {
                                ForEach(Tab.allCases, id: \.self) { item in
                                    Text(item == .plans ? "My Plans (\(store.plans.count))" : item.rawValue).tag(item)
                                }
                            }
                            .pickerStyle(.segmented)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                        }
                        switch tab {
                        case .today:
                            VQKhatmahTodaySections(
                                onRead: read,
                                onListen: listen,
                                pendingToggle: $pendingToggle,
                                earlierBlocksPrompt: $earlierBlocksPrompt
                            )
                        case .plans: VQKhatmahPlansSections()
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(vq.background)
                    .alert(
                        pendingToggle?.title ?? "",
                        isPresented: Binding(get: { pendingToggle != nil }, set: { if !$0 { pendingToggle = nil } }),
                        presenting: pendingToggle
                    ) { request in
                        Button(request.confirmLabel) { request.confirm(store) }
                        Button("Cancel", role: .cancel) {}
                    } message: { request in
                        Text(request.message)
                    }
                    #if DEBUG
                    .task {
                        if let index = ProcessInfo.processInfo.environment["VQ_KHATMAH_TICK"].flatMap(Int.init),
                           let block = store.today()?.blocks[safe: index] {
                            try? await Task.sleep(for: .seconds(1))
                            pendingToggle = VQKhatmahToggleRequest.resolve(block, store: store)
                        }
                    }
                    #endif
                }
            }
            .navigationTitle("Reading Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                if !store.plans.isEmpty {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button { path.append(.newPlan) } label: { Image(systemName: "plus") }
                            .accessibilityLabel("New Plan")
                        Button { path.append(.settings) } label: { Image(systemName: "gearshape") }
                            .accessibilityLabel("Reading Plan Settings")
                    }
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .newPlan:
                    VQNewPlanFlow(isFirst: false) {
                        path = []
                        tab = .today
                    }
                case .settings: VQKhatmahSettingsForm()
                }
            }
            .alert("MashaAllah — Khatmah Complete!", isPresented: $store.khatmahJustCompleted) {
                Button("Begin New Khatmah") { store.acknowledgeCompletion() }
            } message: {
                Text("You reached Page 604 of the Noble Qur’an. May Allah accept it from you.")
            }
            .sheet(item: $earlierBlocksPrompt) { prompt in
                VQKhatmahEarlierBlocksSheet(
                    prompt: prompt,
                    onStartFromFirstUnread: { first in
                        earlierBlocksPrompt = nil
                        read(first.resumePage)
                    },
                    onMarkEarlierAndReadTarget: { prompt in
                        store.markEarlierDone(prompt)
                        earlierBlocksPrompt = nil
                        read(prompt.targetBlock.startPage)
                    },
                    onJustOpenTarget: { target in
                        earlierBlocksPrompt = nil
                        read(target.startPage)
                    }
                )
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.large])
        #if DEBUG
        // Simulator hook: VQ_KHATMAH_NEW=1 opens New Plan (the survey) even when plans exist.
        .onAppear {
            if ProcessInfo.processInfo.environment["VQ_KHATMAH_NEW"] != nil, !store.plans.isEmpty { path = [.newPlan] }
        }
        #endif
    }

    private func read(_ page: Int) {
        dismiss()
        router.openReader(VQReaderTarget(page: page))
    }

    private func listen(_ block: VQKhatmahBlock) {
        guard let first = VQQuranRepository.shared.page(block.resumePage)?.firstVerse,
              let last = VQQuranRepository.shared.page(block.endPage)?.lastVerse else { return }
        dismiss()
        player.play(first.array(to: last))
    }
}

/// A tick or un-tick on the plan screen. Both always ask first and apply only on confirmation, so
/// there is nothing to undo (the reader is where Undo lives: there the app counts without asking).
struct VQKhatmahToggleRequest: Identifiable {
    enum Kind {
        case mark
        case markWithEarlier([VQKhatmahBlock])
        case finishKhatmah
        case reopen
        case reopenWithLater([VQKhatmahBlock])
    }

    let block: VQKhatmahBlock
    let kind: Kind
    var id: Int { block.id }

    @MainActor
    static func resolve(_ block: VQKhatmahBlock, store: VQKhatmahStore) -> VQKhatmahToggleRequest {
        if block.isCompleted {
            let later = store.completedBlocks(after: block)
            return VQKhatmahToggleRequest(block: block, kind: later.isEmpty ? .reopen : .reopenWithLater(later))
        }
        if block.finishesKhatmah { return VQKhatmahToggleRequest(block: block, kind: .finishKhatmah) }
        let earlier = store.pendingBlocks(before: block)
        return VQKhatmahToggleRequest(block: block, kind: earlier.isEmpty ? .mark : .markWithEarlier(earlier))
    }

    @MainActor
    func confirm(_ store: VQKhatmahStore) {
        switch kind {
        case .reopen, .reopenWithLater: store.markNotDone(block)
        case .mark, .markWithEarlier, .finishKhatmah: store.markDone(block)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    var title: String {
        switch kind {
        case .mark: "Mark \(block.shortName) as read?"
        case .markWithEarlier(let earlier): "Also mark \(Self.names(earlier)) as read?"
        case .finishKhatmah: "Complete your Khatmah?"
        case .reopen: "Mark \(block.shortName) as unread?"
        case .reopenWithLater(let later): "Also mark \(Self.names(later)) as unread?"
        }
    }

    var message: String {
        switch kind {
        case .mark:
            "\(block.pagesLabel) · \(block.surahSpan)"
        case .markWithEarlier:
            "Your plan reads in order, so marking \(block.shortName) as read also marks the blocks before it."
        case .finishKhatmah:
            "\(block.pagesLabel) reaches the end of the Qur’an. This completes your Khatmah."
        case .reopen:
            "Reading resumes from Page \(block.startPage)."
        case .reopenWithLater:
            "Your plan reads in order, so reading resumes from Page \(block.startPage) and the blocks after it open again."
        }
    }

    var confirmLabel: String {
        switch kind {
        case .mark: "Mark as Read"
        case .markWithEarlier: "Mark All as Read"
        case .finishKhatmah: "Complete Khatmah"
        case .reopen, .reopenWithLater: "Mark as Unread"
        }
    }

    private static func names(_ blocks: [VQKhatmahBlock]) -> String {
        let list = blocks.map(\.shortName)
        guard list.count > 1 else { return list.first ?? "" }
        return list.dropLast().joined(separator: ", ") + " and " + list.last!
    }
}

struct VQKhatmahEarlierBlocksPrompt: Identifiable {
    let targetBlock: VQKhatmahBlock
    let earlierBlocks: [VQKhatmahBlock]

    var id: Int { targetBlock.id }
    var firstUnreadBlock: VQKhatmahBlock { earlierBlocks.first! }
    var lastUnreadBlock: VQKhatmahBlock { earlierBlocks.last! }
    var unreadStartPage: Int { firstUnreadBlock.resumePage }
    var unreadEndPage: Int { lastUnreadBlock.endPage }
    var isSingleUnreadPage: Bool { unreadStartPage == unreadEndPage }
    var unreadPagesLabel: String {
        isSingleUnreadPage ? "Page \(unreadStartPage)" : "Pages \(unreadStartPage)–\(unreadEndPage)"
    }

    var title: String {
        isSingleUnreadPage ? "\(unreadPagesLabel) comes first" : "\(unreadPagesLabel) come first"
    }

    var subtitle: String {
        "Your plan counts pages in order, starting from Page \(unreadStartPage)."
    }

    var startBody: String {
        if earlierBlocks.count == 1, targetBlock.slotIndex == lastUnreadBlock.slotIndex + 1 {
            return "Read \(firstUnreadBlock.shortName) first — \(targetBlock.shortName) follows right after."
        }
        return "Read \(firstUnreadBlock.shortName) first — later blocks follow right after."
    }

    /// "Dhuhr", "Dhuhr and Asr", "Fajr, Dhuhr and Asr".
    var earlierNames: String {
        let list = earlierBlocks.map(\.shortName)
        return list.count > 1 ? list.dropLast().joined(separator: ", ") + " and " + list.last! : (list.first ?? "")
    }

    var alreadyReadBody: String {
        "Mark \(earlierNames) done and read \(targetBlock.shortName) (\(targetBlock.pagesLabel))."
    }

    static func resolve(_ targetBlock: VQKhatmahBlock, in blocks: [VQKhatmahBlock]) -> VQKhatmahEarlierBlocksPrompt? {
        guard !targetBlock.isCompleted else { return nil }
        let earlier = blocks.filter { $0.slotIndex < targetBlock.slotIndex && !$0.isCompleted }
        guard !earlier.isEmpty else { return nil }
        return VQKhatmahEarlierBlocksPrompt(targetBlock: targetBlock, earlierBlocks: earlier)
    }
}

struct VQKhatmahEarlierBlocksSheet: View {
    let prompt: VQKhatmahEarlierBlocksPrompt
    let onStartFromFirstUnread: (VQKhatmahBlock) -> Void
    let onMarkEarlierAndReadTarget: (VQKhatmahEarlierBlocksPrompt) -> Void
    let onJustOpenTarget: (VQKhatmahBlock) -> Void

    @Environment(\.vq) private var vq

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(prompt.title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(vq.textPrimary)
                Text(prompt.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(vq.textSecondary)
            }
            .padding(.bottom, 2)

            Button { onStartFromFirstUnread(prompt.firstUnreadBlock) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Start from Page \(prompt.unreadStartPage)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(vq.onAccentFill)
                    Text(prompt.startBody)
                        .font(.caption)
                        .foregroundStyle(vq.onAccentFill.opacity(0.85))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(vq.accentFill, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)

            Button { onMarkEarlierAndReadTarget(prompt) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("I already read \(prompt.unreadPagesLabel)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(vq.textPrimary)
                    Text(prompt.alreadyReadBody)
                        .font(.caption)
                        .foregroundStyle(vq.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(vq.card, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(vq.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button { onJustOpenTarget(prompt.targetBlock) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Just open Page \(prompt.targetBlock.startPage)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(vq.textPrimary)
                    Text("Won’t count toward your plan progress.")
                        .font(.caption)
                        .foregroundStyle(vq.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(vq.background)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

private struct VQKhatmahTodaySections: View {
    let onRead: (Int) -> Void
    let onListen: (VQKhatmahBlock) -> Void
    @ObservedObject private var store = VQKhatmahStore.shared
    @Environment(\.vq) private var vq
    /// Shown by the sheet (an alert on a lazily loaded List section may never present).
    @Binding var pendingToggle: VQKhatmahToggleRequest?
    @Binding var earlierBlocksPrompt: VQKhatmahEarlierBlocksPrompt?

    var body: some View {
        if let day = store.today() {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(day.plan.name).font(.headline)
                        Spacer()
                        if day.plan.completedKhatmahCount > 0 {
                            Text("\(day.plan.completedKhatmahCount) Khatmah completed")
                                .font(.caption2.weight(.bold)).foregroundStyle(.black)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(vqGold, in: Capsule())
                        }
                    }
                    ProgressView(value: day.progress).tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
                    HStack {
                        Text("Juz' \(day.currentJuz) · Page \(min(day.plan.currentPage, 604)) / 604")
                        Spacer()
                        if day.estimatedDaysRemaining > 0 {
                            Text("~\(day.estimatedDaysRemaining) days left")
                        }
                    }
                    .font(.caption).foregroundStyle(vq.textSecondary)
                    if !day.tentativeFinishLabel.isEmpty {
                        Text("Est. \(day.tentativeFinishLabel)").font(.caption).foregroundStyle(vq.textSecondary)
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(vq.card)

            if let intense = day.intenseDailyPages {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Intense daily pace (\(intense) pages/day)").font(.subheadline.weight(.semibold))
                        Text("You can extend your target date anytime for a lighter pace.").font(.caption).foregroundStyle(vq.textSecondary)
                    }
                    Button("Extend +7 Days") { store.extendTarget(days: 7) }
                    Button("30-Day Pace") { store.updatePace(.monthly30) }
                }
                .listRowBackground(vq.card)
            }

            if day.plan.isPaused {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Plan Paused").font(.headline)
                        Text("Paused at Page \(day.plan.currentPage) of 604 · \(day.completedBlocksToday)/\(day.blocks.count) blocks done for this session. Reminders stay muted until you resume.")
                            .font(.caption).foregroundStyle(vq.textSecondary)
                    }
                    Button("Resume Plan") { store.resume() }.fontWeight(.semibold)
                }
                .listRowBackground(vq.card)
            } else {
                Section("Today’s Blocks") {
                    ForEach(day.blocks) { block in
                        blockRow(
                            block,
                            isNext: !block.isCompleted && block.id == day.nextPending?.id,
                            day: day
                        )
                    }
                    if day.isAllTodayDone, !day.plan.justCompletedKhatmah {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Today’s quota complete — MashaAllah!").font(.subheadline.weight(.semibold))
                            let next = VQKhatmahEngine.pageRanges(dayStartPage: day.plan.currentPage, pace: day.plan.pace, style: day.plan.style, override: day.plan.pace == .targetDate ? day.effectivePagesPerDay : nil)
                            if let first = next.first, let last = next.last {
                                Button(first.0 == last.1 ? "Start Next Day Early (Page \(first.0))" : "Start Next Day Early (Pages \(first.0)–\(last.1))") {
                                    store.startNextDayEarly()
                                }
                            }
                        }
                    }
                }
                .listRowBackground(vq.card)
            }

            Section {
                if !day.plan.isPaused {
                    Button("Pause Plan") { store.pause() }
                }
            } footer: {
                Text("Approximate Salah times for post-prayer reading cues — follow your local masjid for Adhan and fasting.")
            }
            .listRowBackground(vq.card)
        }
    }

    // MARK: Tick / un-tick

    private func toggle(_ block: VQKhatmahBlock) {
        UISelectionFeedbackGenerator().selectionChanged()
        pendingToggle = VQKhatmahToggleRequest.resolve(block, store: store)
    }

    private func blockRow(_ block: VQKhatmahBlock, isNext: Bool, day: VQKhatmahDay) -> some View {
        HStack(spacing: 12) {
            // The circle is the tick (Android): tap to mark read, tap again to mark unread.
            Button { toggle(block) } label: {
                Image(systemName: block.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(block.isCompleted ? hex(0x1C9C7B) : vq.textSecondary)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(block.isCompleted ? "\(block.shortName), read" : "\(block.shortName), not read")
            .accessibilityHint(block.isCompleted ? "Marks this block as unread" : "Marks this block as read")

            Button {
                if let prompt = VQKhatmahEarlierBlocksPrompt.resolve(block, in: day.blocks) {
                    earlierBlocksPrompt = prompt
                } else {
                    onRead(block.resumePage)
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(block.title) · \(block.pagesLabel)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(block.isCompleted ? vq.textSecondary : vq.textPrimary)
                    Text(block.surahSpan).font(.caption).foregroundStyle(vq.textSecondary)
                    if block.isCompleted, let at = block.completedAt {
                        Text("Done · \(at.formatted(date: .omitted, time: .shortened))").font(.caption2).foregroundStyle(vq.textSecondary)
                    } else if let adhan = block.adhanMinutes, let target = block.reminderMinutes {
                        Text("~\(VQPrayerTimes.format12h(adhan)) · Target \(VQPrayerTimes.format12h(target))").font(.caption2).foregroundStyle(vq.textSecondary)
                    } else if let target = block.reminderMinutes {
                        Text("Target \(VQPrayerTimes.format12h(target))").font(.caption2).foregroundStyle(vq.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)

            HStack(spacing: 8) {
                if isNext, !day.plan.isPaused {
                    Button("Read") { onRead(block.resumePage) }
                        .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.small)
                }
                Button { onListen(block) } label: {
                    Image(systemName: "headphones")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(vq.textPrimary)
                        .frame(width: 30, height: 28)
                        .background(vq.pillBg, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(vq.stroke, lineWidth: 1))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Listen")
                // No Read button here: the chevron shows the row itself opens (or asks first).
                if !isNext, !day.plan.isPaused {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(vq.textSecondary.opacity(0.6))
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

private struct VQKhatmahPlansSections: View {
    @ObservedObject private var store = VQKhatmahStore.shared
    @Environment(\.vq) private var vq
    @State private var deleting: VQKhatmahPlan?

    var body: some View {
        Section {
            ForEach(store.plans) { plan in
                Button { store.switchTo(plan.id) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(plan.name).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                            Text("\(plan.pace.title) · \(plan.style.title) · Page \(plan.currentPage) / 604")
                                .font(.caption).foregroundStyle(vq.textSecondary)
                        }
                        Spacer()
                        badge(for: plan)
                    }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { deleting = plan }
                }
            }
        } header: {
            Text("My Reading Plans")
        } footer: {
            Text("Only one plan stays active on your Home screen and prayer reminders. Tap a plan to set it active.")
        }
        .listRowBackground(vq.card)
        .confirmationDialog("Delete Reading Plan?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible, presenting: deleting) { plan in
            Button("Delete", role: .destructive) { store.delete(plan.id) }
        } message: { plan in
            Text("Permanently remove \"\(plan.name)\" and its saved progress?")
        }
    }

    @ViewBuilder
    private func badge(for plan: VQKhatmahPlan) -> some View {
        let isActive = plan.id == store.activePlanId && !plan.isPaused
        let text = plan.justCompletedKhatmah ? "Completed" : isActive ? "Active" : "Paused"
        Text(text).font(.caption2.weight(.bold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .foregroundStyle(isActive ? vq.onAccentFill : vq.textSecondary)
            .background(isActive ? vq.accentFill : vq.pillBg, in: Capsule())
    }
}

// MARK: - New plan

struct VQKhatmahSetupForm: View {
    let isFirst: Bool
    /// The survey's suggestion ("Adjust details"); nil for "Set it up myself".
    var prefill: VQPlanSurveyResult?
    /// The intention written in the survey, saved with the plan.
    var intention = ""
    let onCreated: () -> Void

    @ObservedObject private var store = VQKhatmahStore.shared
    @EnvironmentObject private var settings: VQSettings
    @Environment(\.vq) private var vq

    @State private var name = ""
    @State private var pace: VQKhatmahPace = .monthly30
    @State private var style: VQKhatmahStyle = .fiveSalah
    @State private var startPage = 1
    /// Gentle paces: the Salahs picked, in tap order (VQKhatmahPace.resolveSalahs keeps the latest).
    @State private var salahPicks: [VQPrayerSlot] = []
    @State private var target = Calendar.current.date(byAdding: .day, value: 29, to: Date()) ?? Date()
    @State private var hijri = false

    private var targetKey: String { VQKhatmahEngine.dateKey(target) }

    /// "4 pages after each Salah = 1 Juz' a day = the whole Qur'an in a month".
    private var paceLine: String {
        let quota = VQKhatmahEngine.dailyQuota(dayStartPage: startPage, pace: pace, referenceKey: VQKhatmahEngine.dateKey(), targetKey: targetKey)
        let finish = pace == .targetDate ? VQKhatmahEngine.finishLabel(targetKey) : ""
        return VQMotivation.paceLine(pace: pace, style: style, pagesPerDay: quota.pages, finishLabel: finish)
    }

    var body: some View {
        Form {
            if isFirst {
                Section {
                    Text("Finish the Noble Qur’an in calm, bite-sized blocks timed right after your five daily prayers or in one daily session.")
                        .font(.subheadline).foregroundStyle(vq.textSecondary)
                }
                .listRowBackground(Color.clear)
            }
            Section("Plan Name (optional)") {
                TextField("e.g. Ramadan Khatmah, Slow Reflection…", text: $name)
            }
            .listRowBackground(vq.card)

            Section("Reading Pace") {
                ForEach(VQKhatmahPace.allCases) { option in
                    Button { pace = option } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.title).foregroundStyle(vq.textPrimary)
                                Text(option.subtitle(style, salahs: salahPicks)).font(.caption).foregroundStyle(vq.textSecondary)
                            }
                            Spacer()
                            if pace == option { Image(systemName: "checkmark").fontWeight(.semibold) }
                        }
                    }
                }
                if pace == .targetDate {
                    Picker("Calendar", selection: $hijri) {
                        Text("Gregorian").tag(false)
                        Text("Hijri (Umm al-Qura)").tag(true)
                    }
                    .pickerStyle(.segmented)
                    DatePicker("Target Finish Date", selection: $target, in: Date()..., displayedComponents: .date)
                        .environment(\.calendar, hijri ? Calendar(identifier: .islamicUmmAlQura) : Calendar(identifier: .gregorian))
                    Button("End of Ramadan") {
                        if let date = VQKhatmahEngine.date(fromKey: VQKhatmahEngine.nextEndOfRamadanKey()) { target = date }
                    }
                    let quota = VQKhatmahEngine.dailyQuota(dayStartPage: startPage, pace: .targetDate, referenceKey: VQKhatmahEngine.dateKey(), targetKey: targetKey)
                    LabeledContent("Pace", value: "~\(quota.pages) pages/day")
                    if quota.intense != nil {
                        Text("Intense pace (>30 pages/day)").font(.caption).foregroundStyle(.orange)
                    }
                }
            }
            .listRowBackground(vq.card)

            Section {
                Picker("Schedule Style", selection: $style) {
                    ForEach(VQKhatmahStyle.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                if style == .singleDaily {
                    VQDailyAnchorPicker()
                } else if pace.isGentle {
                    VQGentleSalahPicker(pace: pace, selected: pace.resolveSalahs(salahPicks)) { salahPicks = $0 }
                }
            } header: {
                Text("Schedule Style")
            } footer: {
                Label(paceLine, systemImage: "sparkles").font(.footnote.weight(.semibold)).foregroundStyle(vqGold)
            }
            .listRowBackground(vq.card)

            Section("Starting Page") {
                Stepper(value: $startPage, in: 1 ... 604) {
                    LabeledContent("Page \(startPage)", value: VQKhatmahEngine.surahName(page: startPage))
                }
                Button("Use Last Read (Page \(settings.lastReadPage))") { startPage = settings.lastReadPage }
            }
            .listRowBackground(vq.card)

            Section {
                Button {
                    store.createPlan(pace: pace, style: style, startPage: startPage, name: name, targetEndDateKey: pace == .targetDate ? targetKey : "", salahs: salahPicks)
                    VQPlanIntention.set(store.activePlanId, intention)
                    onCreated()
                } label: {
                    Text("Start Reading Plan").fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .navigationTitle(isFirst ? "Reading Plan" : "New Reading Plan")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard let prefill else { return }
            pace = prefill.pace
            style = prefill.style
            salahPicks = prefill.salahs
            if prefill.pace == .targetDate, let date = VQKhatmahEngine.date(fromKey: prefill.targetEndDateKey) { target = date }
        }
    }
}

// MARK: - Schedule & prayer settings

struct VQKhatmahSettingsForm: View {
    @ObservedObject private var store = VQKhatmahStore.shared
    @Environment(\.vq) private var vq
    @ObservedObject private var locator = VQPrayerLocation.shared
    @State private var planName = ""
    @State private var jumpPage = 1
    @State private var reminderDenied = false

    private var reminderTime: Binding<Date> {
        Binding(
            get: { Calendar.current.date(from: DateComponents(hour: store.prayer.dailyReminderHour, minute: store.prayer.dailyReminderMinute)) ?? Date() },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                store.prayer.dailyReminderHour = parts.hour ?? 20
                store.prayer.dailyReminderMinute = parts.minute ?? 0
            }
        )
    }

    var body: some View {
        Form {
            if let plan = store.activePlan {
                Section("Plan") {
                    TextField("Plan Name", text: $planName).onSubmit { store.rename(planName) }
                    Picker("Reading Pace", selection: Binding(get: { plan.pace }, set: { store.updatePace($0) })) {
                        ForEach(VQKhatmahPace.allCases) { Text("\($0.title) · \($0.subtitle(plan.style, salahs: plan.salahs))").tag($0) }
                    }
                    Picker("Schedule Style", selection: Binding(get: { plan.style }, set: { store.updateStyle($0) })) {
                        ForEach(VQKhatmahStyle.allCases) { Text($0.title).tag($0) }
                    }
                    if plan.style == .fiveSalah, plan.pace.isGentle {
                        VQGentleSalahPicker(pace: plan.pace, selected: plan.readingSalahs) { store.updateSalahs($0) }
                    }
                    if plan.pace == .targetDate {
                        DatePicker("Target Finish Date", selection: Binding(
                            get: { VQKhatmahEngine.date(fromKey: plan.targetEndDateKey) ?? Date() },
                            set: { store.updatePace(.targetDate, targetEndDateKey: VQKhatmahEngine.dateKey($0)) }
                        ), in: Date()..., displayedComponents: .date)
                    }
                    Stepper("Current Page \(jumpPage)", value: $jumpPage, in: 1 ... 604)
                    if jumpPage != plan.currentPage {
                        Button("Move Plan to Page \(jumpPage)") { store.jump(to: jumpPage) }
                    }
                }
                .listRowBackground(vq.card)
                .onAppear {
                    planName = plan.name
                    jumpPage = plan.currentPage
                }
            }

            Section {
                NavigationLink {
                    VQCityPicker()
                } label: {
                    LabeledContent("City", value: store.prayer.cityName)
                }
                Button {
                    Task {
                        if let label = await locator.detect() { VQRouter.shared.showToast("Prayer times updated for \(label)") }
                    }
                } label: {
                    HStack {
                        Label("Detect", systemImage: "location")
                        if locator.isWorking { Spacer(); ProgressView() }
                    }
                }
                if locator.failed {
                    Text("Could not get your location. Check Location Services, or pick a city.").font(.caption).foregroundStyle(.orange)
                }
                Picker("Calculation Method", selection: $store.prayer.method) {
                    ForEach(VQCalcMethod.allCases) { Text($0.displayName).tag($0) }
                }
                Picker("Asr Juristic", selection: $store.prayer.madhab) {
                    ForEach(VQAsrMadhab.allCases) { Text($0.title).tag($0) }
                }
            } header: {
                Text("City & Iqamah Timing")
            } footer: {
                Text("Prayer & Reminder Timing (shared across plans)")
            }
            .listRowBackground(vq.card)

            Section("Iqamah After Adhan") {
                Picker("Iqamah", selection: Binding(get: { store.iqamahPreset ?? 20 }, set: { store.setIqamahPreset($0) })) {
                    Text("Masjid +20m").tag(20)
                    Text("Quick +10m").tag(10)
                    Text("Home +5m").tag(5)
                }
                .pickerStyle(.segmented)
                Stepper("Salah Duration Buffer +\(store.prayer.salahBufferMinutes)m", value: $store.prayer.salahBufferMinutes, in: 0 ... 45, step: 5)
            }
            .listRowBackground(vq.card)

            Section {
                Toggle("Show Salah & Read Times", isOn: $store.prayer.prayerTimesEnabled)
                Toggle(isOn: Binding(
                    get: { store.prayer.postSalahRemindersEnabled },
                    set: { enabled in Task { reminderDenied = !(await store.setRemindersEnabled(enabled)) && enabled } }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Post-Salah Reminders")
                        Text("Notify right after Salah finishes; skips quietly if already read").font(.caption).foregroundStyle(vq.textSecondary)
                    }
                }
                if store.activePlan?.style == .singleDaily {
                    VQDailyAnchorPicker()
                    if store.prayer.dailyAnchor == nil {
                        DatePicker("Daily Reminder", selection: reminderTime, displayedComponents: .hourAndMinute)
                    }
                }
            } footer: {
                if reminderDenied {
                    Text("Allow notifications in Settings to receive reading reminders.").foregroundStyle(.orange)
                }
            }
            .listRowBackground(vq.card)

            Section("Today’s Salah Times") {
                let schedule = store.prayer.schedule(for: Date())
                ForEach(VQPrayerSlot.allCases) { slot in
                    LabeledContent(slot.title, value: VQPrayerTimes.format12h(schedule.minutes(for: slot)))
                }
            }
            .listRowBackground(vq.card)
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .navigationTitle("Schedule & Prayer Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Gentle paces after each Salah: pick which Salah(s) to read 1 page after. Tap a Salah to add
/// or remove it; the choice is saved once the count matches pages a day. Tapping another Salah
/// when the count is full swaps out the one picked longest ago (a plain choice for 1 page a day).
struct VQGentleSalahPicker: View {
    let pace: VQKhatmahPace
    let selected: [VQPrayerSlot]
    let onChange: ([VQPrayerSlot]) -> Void
    @Environment(\.vq) private var vq
    /// Picks in tap order while choosing; nil shows `selected`.
    @State private var picks: [VQPrayerSlot]?

    private var current: [VQPrayerSlot] { picks ?? selected }
    private var needed: Int { pace.pagesPerDay }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(hint).font(.subheadline).foregroundStyle(current.count < needed ? vq.textSecondary : vq.textPrimary)
            HStack(spacing: 6) {
                ForEach(VQPrayerSlot.allCases) { slot in
                    let on = current.contains(slot)
                    Button { tap(slot) } label: {
                        Text(slot.title).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity).padding(.vertical, 9)
                            .foregroundStyle(on ? vq.onAccentFill : vq.textPrimary)
                            .background(on ? vq.accentFill : vq.card, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(vq.stroke, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 4)
        .onChange(of: selected) { _, _ in picks = nil }
        .onChange(of: pace) { _, _ in picks = nil }
    }

    private var hint: String {
        let missing = needed - current.count
        if missing > 0 { return "Pick \(missing) more Salah" }
        return needed == 1 ? "Read 1 page after" : "Read 1 page after each of these \(needed)"
    }

    private func tap(_ slot: VQPrayerSlot) {
        var next = current
        if let index = next.firstIndex(of: slot) {
            if needed == 1 { return } // 1 page: always one Salah; tap another to switch
            next.remove(at: index)
        } else {
            if next.count >= needed { next.removeFirst() }
            next.append(slot)
        }
        if next.count == needed {
            picks = nil
            onChange(next)
        } else {
            picks = next
        }
    }
}

/// "Read After": a Salah (reminder after its Iqamah, moving with prayer times) or a set time.
struct VQDailyAnchorPicker: View {
    @ObservedObject private var store = VQKhatmahStore.shared

    var body: some View {
        Picker("Read After", selection: $store.prayer.dailyAnchor) {
            ForEach(VQPrayerSlot.allCases) { Text($0.title).tag(VQPrayerSlot?.some($0)) }
            Text("Set Time").tag(VQPrayerSlot?.none)
        }
    }
}

private struct VQCityPicker: View {
    @ObservedObject private var store = VQKhatmahStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vq) private var vq
    @State private var query = ""

    private var results: [VQCityPreset] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return VQPrayerTimes.cityPresets }
        return VQPrayerTimes.cityPresets.filter { "\($0.name) \($0.country)".lowercased().contains(needle) }
    }

    var body: some View {
        List(results) { city in
            Button {
                store.setCity(city)
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading) {
                        Text(city.name).foregroundStyle(vq.textPrimary)
                        Text(city.country).font(.caption).foregroundStyle(vq.textSecondary)
                    }
                    Spacer()
                    if store.prayer.cityName == city.name { Image(systemName: "checkmark") }
                }
            }
            .listRowBackground(vq.card)
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .searchable(text: $query, prompt: "Search city or country…")
        .navigationTitle("Change City")
    }
}


/// Today, after the plan card: once the whole portion was read on 7 days at this pace and today's
/// is done, a gentle offer of the next step on the survey's ladder, starting tomorrow. "Not now"
/// waits 30 days. Staying is presented as just as good (Bukhari 6464).
struct VQPlanStepUpCard: View {
    @ObservedObject private var store = VQKhatmahStore.shared
    @Environment(\.vq) private var vq

    var body: some View {
        if let day = store.today(), let next = store.stepUpOffer(day) {
            content(day, next: next)
        }
    }

    private func finishKey(_ day: VQKhatmahDay, pagesPerDay: Int) -> String {
        let remaining = max(1, VQKhatmahEngine.totalPages - day.completedPages)
        let days = Int((Double(remaining) / Double(max(1, pagesPerDay))).rounded(.up))
        return VQKhatmahEngine.addDays(VQKhatmahEngine.dateKey(), days)
    }

    @ViewBuilder
    private func content(_ day: VQKhatmahDay, next: VQKhatmahPace) -> some View {
        let plan = day.plan
        let current = VQKhatmahStore.stepUpLabel(plan.pace, style: plan.style)
        let nextLabel = VQKhatmahStore.stepUpLabel(next, style: plan.style)
        let nowFinish = VQPlanSurvey.monthYear(finishKey(day, pagesPerDay: plan.pace.pagesPerDay))
        let nextFinish = VQPlanSurvey.monthYear(finishKey(day, pagesPerDay: next.pagesPerDay))
        VStack(alignment: .leading, spacing: 8) {
            Text("A BIT MORE?").font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(vqGold)
            Text("\(plan.paceFullDays?.count ?? 0) days on \(current), MashaAllah")
                .font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
            Text(nowFinish == nextFinish
                 ? "Ready for \(nextLabel)? Starts tomorrow."
                 : "Ready for \(nextLabel)? Khatmah by ~\(nextFinish) instead of ~\(nowFinish). Starts tomorrow.")
                .font(.footnote).foregroundStyle(vq.textSecondary)
            Text("Staying at \(current) is good too. Consistency matters most.")
                .font(.caption).italic().foregroundStyle(vq.textSecondary)
            HStack(spacing: 10) {
                Button("Try \(nextLabel)") { store.scheduleStepUp(to: next) }
                    .buttonStyle(.borderedProminent)
                    .tint(vq.accent)
                Button("Not now") { store.snoozeStepUp() }
                    .buttonStyle(.borderless)
                    .foregroundStyle(vq.textSecondary)
            }
            .font(.subheadline.weight(.semibold))
            .controlSize(.small)
            .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(vqGold.opacity(0.45), lineWidth: 1))
    }
}
