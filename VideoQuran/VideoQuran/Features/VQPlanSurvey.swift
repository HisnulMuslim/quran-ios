//
//  VQPlanSurvey.swift
//  VideoQuran
//
//  Port of ReelsPlanSurvey: four one-tap questions before a new Reading Plan (why, current habit,
//  how you read, when and how long) that suggest a pace the user can keep, plus an optional
//  intention (niyyah) shown back on the plan card and the day-complete sheet. Answers stay on
//  the device. "Set it up myself" / "Adjust details" open the existing setup form.
//

import SwiftUI

enum VQSurveyWhy: String, CaseIterable, Identifiable {
    case khatmah, habit, ramadan, reconnect, other
    var id: String { rawValue }

    var label: String {
        switch self {
        case .khatmah: "Complete a Khatmah"
        case .habit: "Make reading a daily habit"
        case .ramadan: "Prepare for Ramadan"
        case .reconnect: "Reconnect after a long break"
        case .other: "Something else"
        }
    }

    var intentionHint: String {
        switch self {
        case .khatmah: "e.g. To read the whole Qur’an, cover to cover"
        case .habit: "e.g. So the Qur’an is part of every day"
        case .ramadan: "e.g. To enter Ramadan close to the Qur’an"
        case .reconnect: "e.g. To come back to the Qur’an"
        case .other: "Why are you starting? (optional)"
        }
    }
}

/// How often the user reads now; caps the suggested pages a day so the start stays gentle.
enum VQSurveyHabit: String, CaseIterable, Identifiable {
    case daily, fewAWeek, rarely, fresh
    var id: String { rawValue }

    var label: String {
        switch self {
        case .daily: "Daily"
        case .fewAWeek: "A few times a week"
        case .rarely: "Rarely"
        case .fresh: "Starting fresh"
        }
    }

    var maxPagesPerDay: Int {
        switch self {
        case .daily: .max
        case .fewAWeek: 10
        case .rarely: 5
        case .fresh: 2
        }
    }
}

/// Approximate minutes a Mushaf page takes; always shown to the user as an estimate (~).
enum VQSurveyReading: String, CaseIterable, Identifiable {
    case fluent, slow, translation, listening
    var id: String { rawValue }

    var label: String {
        switch self {
        case .fluent: "Arabic, fluently"
        case .slow: "Arabic, slowly"
        case .translation: "Mostly with translation"
        case .listening: "Mostly listening"
        }
    }

    var minutesPerPage: Double {
        switch self {
        case .fluent, .listening: 1.5
        case .slow: 3
        case .translation: 4
        }
    }
}

struct VQPlanSurveyAnswers: Equatable {
    var why: VQSurveyWhy?
    var habit: VQSurveyHabit?
    var reading: VQSurveyReading?
    var style: VQKhatmahStyle?
    var minutes: Int?
}

struct VQPlanSurveyResult: Equatable {
    let pace: VQKhatmahPace
    let style: VQKhatmahStyle
    /// Set for `.targetDate` (finish before Ramadan).
    let targetEndDateKey: String
    let pagesPerDay: Int
    let minutesPerDay: Int
    let finishDateKey: String
    /// Ladder steps for "Lighter" / "A bit more"; nil at either end.
    let lighterIndex: Int?
    let heavierIndex: Int?
    let note: String?
}

enum VQPlanSurvey {
    /// Lightest to heaviest; "Lighter" and "A bit more" step along it.
    static let ladder: [VQKhatmahPace] = [.onePageDaily, .twoPagesDaily, .yearRound120, .steady60, .monthly30]
    static let minuteChoices = [5, 10, 20, 30]

    static func recommend(_ answers: VQPlanSurveyAnswers, ladderOverride: Int? = nil, now: Date = Date()) -> VQPlanSurveyResult {
        let reading = answers.reading ?? .slow
        let style = answers.style ?? .fiveSalah
        let minutes = answers.minutes ?? 10
        let budget = Int(Double(minutes) / reading.minutesPerPage)
        var cap = (answers.habit ?? .fewAWeek).maxPagesPerDay
        if answers.why == .reconnect { cap = min(cap, 5) }
        let limit = max(min(budget, cap), 1)
        let today = VQKhatmahEngine.dateKey(now)
        let total = VQKhatmahEngine.totalPages

        func ladderResult(_ index: Int, note: String?) -> VQPlanSurveyResult {
            let i = min(max(index, 0), ladder.count - 1)
            let pace = ladder[i]
            let days = Int((Double(total) / Double(pace.pagesPerDay)).rounded(.up))
            return VQPlanSurveyResult(
                pace: pace, style: style, targetEndDateKey: "",
                pagesPerDay: pace.pagesPerDay,
                minutesPerDay: Int((Double(pace.pagesPerDay) * reading.minutesPerPage).rounded(.up)),
                finishDateKey: VQKhatmahEngine.addDays(today, days - 1),
                lighterIndex: i > 0 ? i - 1 : nil,
                heavierIndex: i < ladder.count - 1 ? i + 1 : nil,
                note: note
            )
        }

        if let ladderOverride { return ladderResult(ladderOverride, note: nil) }
        let fitting = max(ladder.lastIndex { $0.pagesPerDay <= limit } ?? 0, 0)

        if answers.why == .ramadan, let target = dayBeforeNextRamadan(now: now) {
            let days = VQKhatmahEngine.daysBetween(today, target) + 1
            if days >= 7 {
                let required = Int((Double(total) / Double(days)).rounded(.up))
                if required <= limit {
                    return VQPlanSurveyResult(
                        pace: .targetDate, style: style, targetEndDateKey: target,
                        pagesPerDay: required,
                        minutesPerDay: Int((Double(required) * reading.minutesPerPage).rounded(.up)),
                        finishDateKey: target,
                        lighterIndex: ladder.lastIndex { $0.pagesPerDay < required },
                        heavierIndex: ladder.firstIndex { $0.pagesPerDay > required },
                        note: "Finishes the day before Ramadan begins (approx.)."
                    )
                }
                return ladderResult(
                    fitting,
                    note: "Finishing before Ramadan would take ~\(required) pages a day. This starts gentler; you can choose “A bit more”."
                )
            }
        }
        return ladderResult(fitting, note: nil)
    }

    private static func dayBeforeNextRamadan(now: Date) -> String? {
        let cal = Calendar(identifier: .islamicUmmAlQura)
        let h = cal.dateComponents([.year, .month], from: now)
        guard let year = h.year, let month = h.month,
              let first = cal.date(from: DateComponents(year: month < 9 ? year : year + 1, month: 9, day: 1)) else { return nil }
        return VQKhatmahEngine.addDays(VQKhatmahEngine.dateKey(first), -1)
    }

    static func planLine(_ result: VQPlanSurveyResult) -> String {
        if result.style == .singleDaily {
            let n = result.pagesPerDay
            if result.pace == .targetDate { return "~\(n) pages a day, in one sitting" }
            return n == 1 ? "1 page a day, in one sitting" : "\(n) pages a day, in one sitting"
        }
        switch result.pace {
        case .monthly30: return "4 pages after each Salah"
        case .steady60: return "2 pages after each Salah"
        case .yearRound120: return "1 page after each Salah"
        case .twoPagesDaily: return "1 page after Fajr & Dhuhr"
        case .onePageDaily: return "1 page after Fajr"
        case .targetDate: return "~\(result.pagesPerDay) pages a day, across the five Salah"
        }
    }

    static func monthYear(_ key: String) -> String {
        guard let date = VQKhatmahEngine.date(fromKey: key) else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en")
        formatter.dateFormat = "MMM yyyy"
        return formatter.string(from: date)
    }
}

/// The intention written before a plan, kept per plan on the device.
enum VQPlanIntention {
    private static let key = "vq.planIntentions"

    static func get(_ planId: String?) -> String? {
        guard let planId, !planId.isEmpty else { return nil }
        let text = (UserDefaults.standard.dictionary(forKey: key) as? [String: String])?[planId]
        return text?.isEmpty == false ? text : nil
    }

    static func set(_ planId: String?, _ text: String) {
        guard let planId, !planId.isEmpty else { return }
        var all = (UserDefaults.standard.dictionary(forKey: key) as? [String: String]) ?? [:]
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        all[planId] = trimmed.isEmpty ? nil : trimmed
        UserDefaults.standard.set(all, forKey: key)
    }

    @MainActor static var active: String? { Self.get(VQKhatmahStore.shared.activePlanId) }
}

/// A new plan: the survey first, then (on "Set it up myself" / "Adjust details") the setup form.
struct VQNewPlanFlow: View {
    let isFirst: Bool
    let onCreated: () -> Void
    @State private var showForm = false
    @State private var prefill: VQPlanSurveyResult?
    @State private var intention = ""

    var body: some View {
        if showForm {
            VQKhatmahSetupForm(isFirst: isFirst, prefill: prefill, intention: intention, onCreated: onCreated)
        } else {
            VQPlanSurveyView(isFirst: isFirst, onStart: { result, text in
                let store = VQKhatmahStore.shared
                store.createPlan(pace: result.pace, style: result.style, startPage: 1, name: "", targetEndDateKey: result.targetEndDateKey)
                VQPlanIntention.set(store.activePlanId, text)
                onCreated()
            }, onAdjust: { result, text in
                prefill = result
                intention = text
                showForm = true
            })
        }
    }
}

struct VQPlanSurveyView: View {
    let isFirst: Bool
    let onStart: (VQPlanSurveyResult, String) -> Void
    let onAdjust: (VQPlanSurveyResult?, String) -> Void

    @Environment(\.vq) private var vq
    @State private var step = 0
    @State private var answers = VQPlanSurveyAnswers()
    @State private var ladderOverride: Int?
    @State private var intention = ""

    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if step < 4 {
                    HStack(spacing: 6) {
                        ForEach(0 ..< 4, id: \.self) { i in
                            Capsule().fill(i <= step ? vq.accentFill : vq.stroke).frame(height: 4)
                        }
                    }
                    .padding(.top, 4)
                }
                switch step {
                case 0:
                    question("What brings you to the Qur’an?") {
                        ForEach(VQSurveyWhy.allCases) { why in
                            option(why.label, selected: answers.why == why) { answers.why = why; step = 1 }
                        }
                    }
                case 1:
                    question("How often do you read now?", note: "No judgment, this just sets a gentle start.") {
                        ForEach(VQSurveyHabit.allCases) { habit in
                            option(habit.label, selected: answers.habit == habit) { answers.habit = habit; step = 2 }
                        }
                    }
                case 2:
                    question("How do you read?") {
                        ForEach(VQSurveyReading.allCases) { reading in
                            option(reading.label, selected: answers.reading == reading) { answers.reading = reading; step = 3 }
                        }
                    }
                case 3:
                    question("When, and for how long?") {
                        option("After each Salah", selected: answers.style == .fiveSalah) { answers.style = .fiveSalah }
                        option("Once a day", selected: answers.style == .singleDaily) { answers.style = .singleDaily }
                        Text("Minutes a day").font(.footnote.weight(.semibold)).foregroundStyle(vq.textSecondary).padding(.top, 6)
                        HStack(spacing: 8) {
                            ForEach(VQPlanSurvey.minuteChoices, id: \.self) { m in
                                let selected = answers.minutes == m
                                Button { answers.minutes = m } label: {
                                    Text(m == 30 ? "30+" : "\(m)")
                                        .font(.body.weight(.bold))
                                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                                        .foregroundStyle(selected ? vq.onAccentFill : vq.textPrimary)
                                        .background(selected ? vq.accentFill : vq.card, in: RoundedRectangle(cornerRadius: 12))
                                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(vq.stroke, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        primary("See my plan", enabled: answers.style != nil && answers.minutes != nil) {
                            ladderOverride = nil
                            step = 4
                        }
                    }
                default:
                    result(VQPlanSurvey.recommend(answers, ladderOverride: ladderOverride))
                }

                HStack {
                    if step > 0 {
                        Button("‹ Back") { step -= 1 }
                    }
                    Spacer()
                    Button("Set it up myself ›") { onAdjust(nil, intention) }
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(vq.textSecondary)
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .padding(20)
            .animation(.easeOut(duration: 0.2), value: step)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(vq.background)
        #if DEBUG
        // Simulator hook: VQ_SURVEY_DEMO=ramadan jumps to the result for Ramadan · few a week · slow · 10 min.
        .onAppear {
            if ProcessInfo.processInfo.environment["VQ_SURVEY_DEMO"] == "ramadan" {
                answers = VQPlanSurveyAnswers(why: .ramadan, habit: .fewAWeek, reading: .slow, style: .fiveSalah, minutes: 10)
                step = 4
            }
        }
        #endif
        .navigationTitle(isFirst ? "Reading Plan" : "New Reading Plan")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func result(_ result: VQPlanSurveyResult) -> some View {
        Text("Your plan").font(.title2.weight(.bold)).foregroundStyle(vq.textPrimary)
        VStack(alignment: .leading, spacing: 6) {
            Text(VQPlanSurvey.planLine(result)).font(.headline).foregroundStyle(vq.textPrimary)
            Text("~\(result.minutesPerDay) min a day · Khatmah by ~\(VQPlanSurvey.monthYear(result.finishDateKey))")
                .font(.subheadline).foregroundStyle(vq.textSecondary)
            if let note = result.note {
                Text(note).font(.caption).foregroundStyle(gold)
            }
            HStack(spacing: 8) {
                chip("Lighter", index: result.lighterIndex)
                chip("A bit more", index: result.heavierIndex)
            }
            .padding(.top, 6)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(vq.stroke, lineWidth: 1))
        Text(VQQuranDays.consistencyHadith).font(.footnote).italic().foregroundStyle(vq.textSecondary)
        Text("Your intention (optional)").font(.footnote.weight(.semibold)).foregroundStyle(vq.textSecondary)
        TextField((answers.why ?? .other).intentionHint, text: $intention, axis: .vertical)
            .lineLimit(1 ... 3)
            .padding(12)
            .background(vq.card, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(vq.stroke, lineWidth: 1))
            .onChange(of: intention) { _, text in if text.count > 90 { intention = String(text.prefix(90)) } }
        Text("We’ll show it to you on the plan card and when you finish a day. It stays on this phone.")
            .font(.caption).foregroundStyle(vq.textSecondary)
        primary("Start Reading Plan", enabled: true) { onStart(result, intention) }
        Button { onAdjust(result, intention) } label: {
            Text("Adjust details (start page, name, Salah times)")
                .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .foregroundStyle(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .padding(.vertical, 6)
    }

    private func question<Content: View>(_ title: String, note: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title2.weight(.bold)).foregroundStyle(vq.textPrimary)
            if let note { Text(note).font(.subheadline).foregroundStyle(vq.textSecondary) }
            VStack(spacing: 8) { content() }.padding(.top, 4)
        }
    }

    private func option(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(label).font(.body.weight(.semibold)).foregroundStyle(vq.textPrimary)
                Spacer()
                if selected { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(vq.isDark ? hex(0x6FD3B8) : vq.accent) }
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .background(vq.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(selected ? (vq.isDark ? hex(0x6FD3B8) : vq.accent) : vq.stroke, lineWidth: selected ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func primary(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.bold))
                .frame(maxWidth: .infinity).padding(.vertical, 13)
                .foregroundStyle(enabled ? vq.onAccentFill : vq.textSecondary)
                .background(enabled ? vq.accentFill : vq.stroke, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .padding(.top, 4)
    }

    private func chip(_ title: String, index: Int?) -> some View {
        Button { if let index { ladderOverride = index } } label: {
            Text(title).font(.footnote.weight(.semibold))
                .padding(.horizontal, 14).padding(.vertical, 7)
                .foregroundStyle(index != nil ? vq.textPrimary : vq.textSecondary.opacity(0.5))
                .overlay(Capsule().stroke(vq.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(index == nil)
    }
}
