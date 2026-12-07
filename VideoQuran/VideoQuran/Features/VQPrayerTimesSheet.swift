//
//  VQPrayerTimesSheet.swift
//  VideoQuran
//
//  Today's prayer times, each with the reading that follows it: the plan block after each Salah and
//  Before Sleep under Isha. City, method and the Hijri adjustment sit at the bottom with the note
//  that times are calculated. A page pushed on the Quran tab, opened from Home, Settings and both
//  widgets. Android: ReelsPrayerTimesSheet, a full-screen page (same rules, state from VQPrayerTimesState).
//

import SwiftUI

struct VQPrayerTimesPage: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vq) private var vq
    @EnvironmentObject private var settings: VQSettings
    @ObservedObject private var khatmah = VQKhatmahStore.shared
    @ObservedObject private var night = VQNightRecitation.shared
    @ObservedObject private var location = VQPrayerLocation.shared
    @State private var earlierBlocksPrompt: VQKhatmahEarlierBlocksPrompt?

    private var mint: Color { vq.isDark ? hex(0x6FD3B8) : hex(0x0E7A5F) }
    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            content(now: context.date)
        }
        .background(vq.background)
        .navigationTitle("Prayer Times")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 4) {
                    Text("Plan")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(settings.showReadingPlanInPrayerTimes ? mint : vq.textSecondary)
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                settings.showReadingPlanInPrayerTimes.toggle()
                            }
                        }
                    Toggle("Plan", isOn: $settings.showReadingPlanInPrayerTimes.animation(.easeInOut(duration: 0.2)))
                        .labelsHidden()
                        .controlSize(.small)
                        .tint(mint)
                }
            }
        }
        .sheet(item: $earlierBlocksPrompt) { prompt in
            VQKhatmahEarlierBlocksSheet(
                prompt: prompt,
                onStartFromFirstUnread: { first in
                    earlierBlocksPrompt = nil
                    VQRouter.shared.openReader(VQReaderTarget(page: first.resumePage))
                },
                onMarkEarlierAndReadTarget: { prompt in
                    khatmah.markEarlierDone(prompt)
                    earlierBlocksPrompt = nil
                    VQRouter.shared.openReader(VQReaderTarget(page: prompt.targetBlock.startPage))
                },
                onJustOpenTarget: { target in
                    earlierBlocksPrompt = nil
                    VQRouter.shared.openReader(VQReaderTarget(page: target.startPage))
                }
            )
        }
    }

    private func content(now: Date) -> some View {
        let state = VQPrayerTimesState.make(VQWidgetBridge.shared.makeSnapshot(now: now), at: now)
        let day = state.isTomorrow || !khatmah.isActive ? nil : khatmah.today(now: now)
        let blocks = day?.blocks ?? []
        // The green book icon and active highlight sit strictly on the current unread block,
        // never inside the next prayer's card.
        let nextPendingSlot = day?.nextPending?.slotIndex
        let isNextReadyNow = day?.isNextReadyNow == true
        // The night open now (after Isha, or after midnight until Fajr) and the shown day's evening.
        let nightKey = night.currentNightKey(now: now)
        let nightDone = nightKey.map { night.isDone(nightKey: $0) } ?? false
        let eveningKey = VQKhatmahEngine.dateKey(state.day)
        let eveningDone = night.isDone(nightKey: eveningKey)
        // After midnight last night's Before Sleep can still be recited (until Fajr), above today's list.
        let lastNightOpen = !state.isTomorrow && nightKey != nil && nightKey != eveningKey && !nightDone
        let showPlan = settings.showReadingPlanInPrayerTimes
        return List {
            Section {
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.hijri.label).font(.headline).foregroundStyle(gold)
                    Group {
                        if state.isTomorrow {
                            Text("Tomorrow · \(state.day.formatted(.dateTime.weekday(.wide).day().month(.wide))) · \(state.cityName)")
                        } else {
                            Text("\(state.day.formatted(.dateTime.weekday(.wide).day().month(.wide))) · \(state.cityName)")
                        }
                    }
                    .font(.subheadline).foregroundStyle(vq.textSecondary)
                    HStack(spacing: 4) {
                        Text("\(state.next.kind.title) in")
                        Text(timerInterval: now ... max(state.next.date, now), countsDown: true).monospacedDigit()
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(mint)
                    .padding(.top, 6)
                }
                .listRowBackground(Color.clear)

                ForEach(state.rows) { row in
                    let block = showPlan ? blocks.first(where: { $0.prayer != nil && $0.prayer == row.kind.slot }) : nil
                    let isActiveBlock = block != nil && block?.slotIndex == nextPendingSlot
                    prayerRow(
                        row,
                        block: block,
                        isActiveBlock: isActiveBlock,
                        showReadyTag: isActiveBlock && isNextReadyNow,
                        allBlocks: blocks
                    )
                }
                if showPlan {
                    // A one-session plan (no Salah slots): its block under the list.
                    ForEach(blocks.filter { $0.prayer == nil }) { block in
                        let isActiveBlock = block.slotIndex == nextPendingSlot
                        blockLine(
                            block,
                            indent: false,
                            isActive: isActiveBlock,
                            showReadyTag: isActiveBlock && isNextReadyNow,
                            allBlocks: blocks
                        )
                    }
                    if !khatmah.isActive, !state.isTomorrow {
                        readingLine(icon: "book", text: "Start a reading plan after each Salah", completed: false, tint: mint, indent: false) {
                            openSheet(.khatmah)
                        }
                    }
                    // Before Sleep shown once at the bottom (no top/bottom duplicate).
                    if night.isEnabled {
                        let showTonight = state.isTomorrow || lastNightOpen
                        let isDone = showTonight ? nightDone : eveningDone
                        let opens = VQPrayerTimes.format12h(night.window(on: now).opensAt)
                        let label = isDone
                            ? "Before Sleep · done tonight"
                            : (showTonight ? "Before Sleep · tonight" : "Before Sleep · from \(opens)")
                        Divider()
                            .overlay(vq.textSecondary.opacity(0.2))
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 4, trailing: 16))
                        nightLine(done: isDone, label: label, indent: false)
                    }
                }
            }
            .listRowSeparator(.hidden)

            Section {
                Button {
                    Task { if let label = await location.detect() { updated(label) } }
                } label: {
                    HStack {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Use My Location").foregroundStyle(mint)
                                Text(location.fromDevice
                                    ? "Using your location · \(khatmah.prayer.cityName)"
                                    : "Times for exactly where you are, even outside a city")
                                    .font(.caption).foregroundStyle(vq.textSecondary)
                            }
                        } icon: {
                            Image(systemName: "location.fill").foregroundStyle(mint)
                        }
                        if location.isWorking { Spacer(); ProgressView() }
                    }
                }
                .disabled(location.isWorking)
                if location.failed {
                    Text(location.isAuthorized
                        ? "Could not get your location. Check Location Services, or pick a city."
                        : "Location permission is off. Allow it in Settings, or pick a city.")
                        .font(.caption).foregroundStyle(.orange)
                }
                NavigationLink {
                    VQKhatmahSettingsForm().navigationTitle("City & Method")
                } label: {
                    LabeledContent("City & method", value: "\(khatmah.prayer.cityName) · \(khatmah.prayer.method.displayName)")
                }
                Stepper(value: $settings.hijriOffset, in: VQHijri.offsetRange) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hijri Date")
                        Text(settings.hijriOffset == 0
                            ? "Shift by a day to match the moon sighting where you live"
                            : "\(settings.hijriOffset > 0 ? "+" : "−")\(abs(settings.hijriOffset)) · Shift by a day to match the moon sighting where you live")
                            .font(.caption).foregroundStyle(vq.textSecondary)
                    }
                }
            } footer: {
                Text("Times are calculated for your city. Follow your local masjid for the Adhan and Iqamah.")
            }
            .listRowBackground(vq.card)
        }
        .scrollContentBackground(.hidden)
    }

    @ViewBuilder
    private func prayerRow(
        _ row: VQPrayerTimesState.Row,
        block: VQKhatmahBlock?,
        isActiveBlock: Bool,
        showReadyTag: Bool,
        allBlocks: [VQKhatmahBlock]
    ) -> some View {
        let highlight: Color? = switch row.status {
        case .next: mint
        case .now: gold
        default: nil
        }
        let isHighlighted = highlight != nil
        let color: Color = row.status == .past ? vq.textSecondary.opacity(0.7) : (highlight ?? vq.textPrimary)
        let rowHeader = HStack {
            Text(row.kind.title).font(.body.weight(.semibold))
            Spacer()
            if row.status == .next { Text("Next").font(.caption.weight(.bold)) }
            if row.status == .now { Text("Now").font(.caption.weight(.bold)) }
            Text(row.date, style: .time).monospacedDigit()
        }
        .foregroundStyle(color)
        .padding(.horizontal, 12)
        .padding(.vertical, isHighlighted ? 10 : 8)
        .background((highlight ?? .clear).opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())

        Group {
            if let block {
                Button { handleBlockTap(block, in: allBlocks) } label: { rowHeader }
                    .buttonStyle(.plain)
            } else {
                rowHeader
            }
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: isHighlighted ? 4 : 3, leading: 16, bottom: 2, trailing: 16))

        if let block {
            blockLine(
                block,
                indent: true,
                isActive: isActiveBlock,
                showReadyTag: showReadyTag,
                allBlocks: allBlocks
            )
        }
    }

    private func handleBlockTap(_ block: VQKhatmahBlock, in blocks: [VQKhatmahBlock]) {
        if let prompt = VQKhatmahEarlierBlocksPrompt.resolve(block, in: blocks) {
            earlierBlocksPrompt = prompt
        } else {
            VQRouter.shared.openReader(VQReaderTarget(page: block.resumePage))
        }
    }

    private func blockLine(
        _ block: VQKhatmahBlock,
        indent: Bool = true,
        isActive: Bool = false,
        showReadyTag: Bool = false,
        allBlocks: [VQKhatmahBlock] = []
    ) -> some View {
        let text = block.surahSpan.isEmpty ? block.pagesLabel : "\(block.pagesLabel) · \(block.surahSpan)"
        return readingLine(
            icon: isActive ? "book" : nil, text: text,
            completed: block.isCompleted, tint: mint, indent: indent, due: isActive, dueTag: showReadyTag
        ) {
            handleBlockTap(block, in: allBlocks)
        }
    }

    private func nightLine(done: Bool, label: String, indent: Bool) -> some View {
        readingLine(icon: "moon.fill", text: label, completed: done, tint: gold, indent: indent) {
            dismiss()
            VQRouter.shared.tab = .home
            VQNightRecitation.shared.start(router: VQRouter.shared)
        }
    }

    private func readingLine(
        icon: String?, text: String, completed: Bool, tint: Color, indent: Bool, due: Bool = false, dueTag: Bool? = nil,
        perform: @escaping () -> Void
    ) -> some View {
        let showReady = dueTag ?? due
        return Button(action: perform) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption)
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                }
                Text(text)
                    .font(due ? .footnote.weight(.semibold) : .footnote)
                    .foregroundStyle(completed ? vq.textSecondary.opacity(0.65) : (due ? vq.textPrimary : vq.textSecondary))
                    .lineLimit(1)
                Spacer(minLength: 6)
                if showReady, !completed {
                    Text("Ready now").font(.caption.weight(.bold)).foregroundStyle(tint)
                }
                if completed {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(tint.opacity(0.85))
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(vq.textSecondary.opacity(0.6))
                }
            }
            .padding(.leading, indent ? 24 : 12)
            .padding(.trailing, 12)
            .padding(.vertical, due ? 8 : 4)
            .background(due ? tint.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                if due { RoundedRectangle(cornerRadius: 10).strokeBorder(tint.opacity(0.35), lineWidth: 1) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 4, trailing: 16))
    }

    private func updated(_ label: String) {
        VQRouter.shared.showToast("Prayer times updated for \(label)")
    }

    private func openSheet(_ sheet: VQSheet) {
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            VQRouter.shared.sheet = sheet
        }
    }
}

extension VQPrayerTimesState.Kind {
    /// The Salah a reading block follows (Sunrise has none).
    var slot: VQPrayerSlot? {
        switch self {
        case .fajr: .fajr
        case .sunrise: nil
        case .dhuhr: .dhuhr
        case .asr: .asr
        case .maghrib: .maghrib
        case .isha: .isha
        }
    }
}

/// Home's way in: the next prayer (or the one just begun) and today's Hijri date on one line.
/// Opens the Prayer Times page. Android: PrayerTimesHomeRow.
struct VQPrayerTimesHomeRow: View {
    @Environment(\.vq) private var vq
    @EnvironmentObject private var settings: VQSettings
    @ObservedObject private var khatmah = VQKhatmahStore.shared

    var body: some View {
        TimelineView(.everyMinute) { context in
            row(now: context.date)
        }
    }

    private func row(now: Date) -> some View {
        let state = VQPrayerTimesState.make(VQWidgetBridge.shared.makeSnapshot(now: now), at: now)
        let current = state.rows.first { $0.status == .now }
        let shown = current ?? state.next
        let minutes = max(0, Int(shown.date.timeIntervalSince(now) / 60))
        let when = current != nil ? "Now"
            : minutes < 60 ? "in \(max(minutes, 1)) min"
            : "in \(minutes / 60)h \(String(format: "%02d", minutes % 60))m"
        let mint = vq.isDark ? hex(0x6FD3B8) : hex(0x0E7A5F)
        return HStack(spacing: 10) {
            Image(systemName: "clock").font(.body).foregroundStyle(mint).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(shown.kind.title) · \(shown.date.formatted(date: .omitted, time: .shortened)) · \(when)")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary).lineLimit(1)
                Text("\(state.hijri.label) · \(state.cityName)")
                    .font(.caption).foregroundStyle(vq.textSecondary).lineLimit(1)
            }
            Spacer(minLength: 6)
            Text("Prayer Times").font(.caption.weight(.semibold)).foregroundStyle(mint)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Today's header (Android TodayHeaderLine): the weekday with the Hijri date and city, and the next
/// prayer with its countdown. Plain text, no card; the Home list wraps it in a Prayer Times button.
struct VQTodayHeaderLine: View {
    @Environment(\.vq) private var vq
    @ObservedObject private var khatmah = VQKhatmahStore.shared

    var body: some View {
        TimelineView(.everyMinute) { context in
            line(now: context.date)
        }
    }

    private func line(now: Date) -> some View {
        let state = VQPrayerTimesState.make(VQWidgetBridge.shared.makeSnapshot(now: now), at: now)
        let current = state.rows.first { $0.status == .now }
        let shown = current ?? state.next
        let minutes = max(0, Int(shown.date.timeIntervalSince(now) / 60))
        let when = current != nil ? "Now"
            : minutes < 60 ? "in \(max(minutes, 1)) min"
            : "in \(minutes / 60)h \(String(format: "%02d", minutes % 60))m"
        let mint = vq.isDark ? hex(0x6FD3B8) : hex(0x0E7A5F)
        let weekday = now.formatted(.dateTime.weekday(.wide))
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(weekday) · \(state.hijri.label) · \(state.cityName)")
                    .font(.caption).foregroundStyle(vq.textSecondary).lineLimit(1)
                Text("\(shown.kind.title) · \(shown.date.formatted(date: .omitted, time: .shortened)) · \(when)")
                    .font(.headline).foregroundStyle(vq.textPrimary).lineLimit(1)
            }
            Spacer(minLength: 6)
            Image(systemName: "clock").foregroundStyle(mint)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(mint)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens Prayer Times")
    }
}
