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
    /// Once a day: read after this Salah, or at `customTimeMinutes` (minutes of the day).
    var anchor: VQPrayerSlot?
    var customTimeMinutes: Int?
    var readAfterChosen: Bool { anchor != nil || customTimeMinutes != nil }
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
    var minutesPerPage = 3.0
    var anchor: VQPrayerSlot?
    var customTimeMinutes: Int?
    /// Gentle paces after each Salah: the Salahs to read 1 page after.
    var salahs: [VQPrayerSlot] = []
}

enum VQPlanSurvey {
    /// Lightest to heaviest; "Lighter" and "A bit more" step along it.
    static let ladder: [VQKhatmahPace] = [.onePageDaily, .twoPagesDaily, .yearRound120, .steady60, .monthly30]
    static let minuteChoices = [5, 10, 20, 30]

    static func recommend(_ answers: VQPlanSurveyAnswers, ladderOverride: Int? = nil, salahPicks: [VQPrayerSlot] = [], now: Date = Date()) -> VQPlanSurveyResult {
        var result = recommendPace(answers, ladderOverride: ladderOverride, now: now)
        if result.style == .fiveSalah, result.pace.isGentle { result.salahs = result.pace.resolveSalahs(salahPicks) }
        result.minutesPerPage = (answers.reading ?? .slow).minutesPerPage
        if answers.style == .singleDaily {
            result.anchor = answers.anchor
            result.customTimeMinutes = answers.customTimeMinutes
        }
        return result
    }

    private static func recommendPace(_ answers: VQPlanSurveyAnswers, ladderOverride: Int?, now: Date) -> VQPlanSurveyResult {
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
            let planMinutes = Int((Double(pace.pagesPerDay) * reading.minutesPerPage).rounded(.up))
            return VQPlanSurveyResult(
                pace: pace, style: style, targetEndDateKey: "",
                pagesPerDay: pace.pagesPerDay,
                minutesPerDay: planMinutes,
                finishDateKey: VQKhatmahEngine.addDays(today, days - 1),
                lighterIndex: i > 0 ? i - 1 : nil,
                heavierIndex: i < ladder.count - 1 ? i + 1 : nil,
                note: note ?? timeNote(planMinutes: planMinutes, chosen: minutes)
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

    /// The plan snaps down to the ladder (1, 2, 5, 10, 20 pages), so it can use less time than the
    /// user chose ("30+" min → 5 pages, ~20 min). Say so, rather than look like the answer was ignored;
    /// and say when "A bit more" goes past it.
    static func timeNote(planMinutes: Int, chosen: Int) -> String? {
        let chosenLabel = chosen >= (minuteChoices.last ?? 30) ? "\(chosen)+" : "\(chosen)"
        let spare = chosen - planMinutes
        if spare >= 5 { return "Fits in your \(chosenLabel) min, with ~\(spare) min to spare for reflection or review. Want more? Tap “A bit more”." }
        if spare < 0, chosen < (minuteChoices.last ?? 30) { return "About \(-spare) min more than the \(chosenLabel) min you planned." }
        return nil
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
            let base = result.pace == .targetDate ? "~\(n) pages a day" : n == 1 ? "1 page a day" : "\(n) pages a day"
            return base + " · " + readAfterLabel(result.anchor, result.customTimeMinutes)
        }
        switch result.pace {
        case .monthly30: return "4 pages after each Salah"
        case .steady60: return "2 pages after each Salah"
        case .yearRound120: return "1 page after each Salah"
        case .twoPagesDaily, .onePageDaily: return "1 page after \(VQKhatmahPace.salahNames(result.pace.resolveSalahs(result.salahs)))"
        case .targetDate: return "~\(result.pagesPerDay) pages a day, across the five Salah"
        }
    }

    static func timeLabel(_ minutes: Int) -> String {
        let date = Calendar.current.date(from: DateComponents(hour: minutes / 60, minute: minutes % 60)) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    static func readAfterLabel(_ anchor: VQPrayerSlot?, _ customTimeMinutes: Int?) -> String {
        if let anchor { return "after \(anchor.title)" }
        if let customTimeMinutes { return "at \(timeLabel(customTimeMinutes))" }
        return "in one sitting"
    }

    private static func pages(_ n: Int) -> String { n == 1 ? "1 page" : "\(n) pages" }

    /// "How it adds up", step by step, in the spirit of the well-known message:
    /// 4 pages after each Salah × 5 = 20 pages = 1 Juz' a day = the whole Qur'an in a month.
    static func breakdown(_ result: VQPlanSurveyResult) -> [String] {
        let perDay = max(result.pagesPerDay, 1)
        let fiveSalah = result.style == .fiveSalah
        var lines: [String] = []
        let perSalah: Int? = fiveSalah && result.pace != .targetDate && result.pace.pagesPerSalah > 0 ? result.pace.pagesPerSalah : nil
        if let perSalah {
            lines.append("\(pages(perSalah)) after each Salah")
            lines.append("× 5 Salah = \(pages(perDay)) a day")
        } else if fiveSalah, result.pace.isGentle {
            let salahs = result.pace.resolveSalahs(result.salahs).map(\.title)
            lines.append("1 page after " + salahs.joined(separator: " + 1 after ") + " = \(pages(perDay)) a day")
        } else {
            lines.append("\(result.pace == .targetDate ? "~" : "")\(pages(perDay)) a day, in one sitting")
        }
        if perDay == 20 {
            lines.append("20 pages = 1 Juz’")
        } else if perDay > 20 {
            let juz = Double(perDay) / 20
            lines.append("≈ \(juz == juz.rounded() ? String(Int(juz)) : String(format: "%.1f", juz)) Juz’ a day")
        } else if perDay == 10 {
            lines.append("= half a Juz’ a day")
        } else {
            lines.append("= 1 Juz’ every \(Int((20.0 / Double(perDay)).rounded(.up))) days")
        }
        let days = Int((Double(VQKhatmahEngine.totalPages) / Double(perDay)).rounded(.up))
        let months = Int((Double(days) / 30.4).rounded())
        if result.pace == .targetDate {
            lines.append("= the whole Qur’an by \(monthYear(result.targetEndDateKey))")
        } else if (29 ... 31).contains(days) {
            lines.append("30 days = the whole Qur’an")
        } else if days < 29 {
            lines.append("\(days) days = the whole Qur’an")
        } else if days < 75 {
            lines.append("\(days) days = the whole Qur’an · \(365 / days) Khatmahs a year")
        } else if days < 200 {
            lines.append("~\(months) months = the whole Qur’an · \(365 / days) Khatmahs a year")
        } else {
            lines.append("~\(months) months = the whole Qur’an")
        }
        let sittingPages = perSalah ?? (fiveSalah && result.pace.isGentle ? 1 : perDay)
        let minutes = max(Int((Double(sittingPages) * result.minutesPerPage).rounded(.up)), 1)
        lines.append(fiveSalah && minutes <= 8 ? "Only ~\(minutes) min after each Salah"
            : fiveSalah ? "~\(minutes) min after each Salah" : "~\(minutes) min a day")
        return lines
    }

    /// The well-known way, offered gently when the suggestion is lighter: 4 pages after each Salah.
    static func popularWayMinutes(_ minutesPerPage: Double) -> Int { Int((4 * minutesPerPage).rounded(.up)) }

    enum FourPagesOffer { case none, ramadan, regular, gentle }

    /// Ramadan, or the last two weeks of Sha'ban before it (Hijri).
    static func isRamadanSeason(_ now: Date = Date()) -> Bool {
        let h = Calendar(identifier: .islamicUmmAlQura).dateComponents([.month, .day], from: now)
        return h.month == 9 || (h.month == 8 && (h.day ?? 0) >= 15)
    }

    /// How to offer "4 pages after each Salah": the main card in Ramadan (or for "Prepare for
    /// Ramadan"), "the way many finish every month" for regular readers, and a gentle
    /// "when you're ready" for everyone else. Nothing when the plan already is that.
    static func fourPagesOffer(_ answers: VQPlanSurveyAnswers, _ result: VQPlanSurveyResult, now: Date = Date()) -> FourPagesOffer {
        if result.pace == .monthly30 && result.style == .fiveSalah { return .none }
        if answers.why == .ramadan || isRamadanSeason(now) { return .ramadan }
        let regular = (answers.habit == .daily || answers.habit == .fewAWeek) && answers.why != .reconnect
        return regular ? .regular : .gentle
    }

    /// "Once a day": the survey's Read After choice goes into the existing anchor / reminder time.
    @MainActor static func applyReadAfter(_ result: VQPlanSurveyResult) {
        guard result.style == .singleDaily else { return }
        let store = VQKhatmahStore.shared
        if let anchor = result.anchor {
            store.prayer.dailyAnchor = anchor
        } else if let time = result.customTimeMinutes {
            store.prayer.dailyAnchor = nil
            store.prayer.dailyReminderHour = time / 60
            store.prayer.dailyReminderMinute = time % 60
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
                store.createPlan(pace: result.pace, style: result.style, startPage: 1, name: "", targetEndDateKey: result.targetEndDateKey, salahs: result.salahs)
                VQPlanIntention.set(store.activePlanId, text)
                VQPlanSurvey.applyReadAfter(result)
                onCreated()
            }, onAdjust: { result, text in
                if let result { VQPlanSurvey.applyReadAfter(result) }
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
    /// Gentle paces: the Salahs picked on the result, in tap order.
    @State private var salahPicks: [VQPrayerSlot] = []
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
                        if answers.style == .singleDaily {
                            Text("Read after").font(.footnote.weight(.semibold)).foregroundStyle(vq.textSecondary).padding(.top, 6)
                            ForEach([[VQPrayerSlot?.some(.fajr), .some(.dhuhr), .some(.asr)], [.some(.maghrib), .some(.isha), nil]], id: \.self) { row in
                                HStack(spacing: 8) {
                                    ForEach(row, id: \.self) { slot in
                                        if let slot {
                                            pill(slot.title, selected: answers.anchor == slot) {
                                                answers.anchor = slot
                                                answers.customTimeMinutes = nil
                                            }
                                        } else {
                                            pill(answers.customTimeMinutes.map(VQPlanSurvey.timeLabel) ?? "Set time", selected: answers.customTimeMinutes != nil) {
                                                answers.anchor = nil
                                                answers.customTimeMinutes = answers.customTimeMinutes ?? 20 * 60
                                            }
                                        }
                                    }
                                }
                            }
                            if answers.customTimeMinutes != nil {
                                DatePicker("Read at", selection: customTimeBinding, displayedComponents: .hourAndMinute)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(vq.textPrimary)
                            }
                        }
                        if answers.style == .fiveSalah || (answers.style == .singleDaily && answers.readAfterChosen) {
                            Text("Minutes a day").font(.footnote.weight(.semibold)).foregroundStyle(vq.textSecondary).padding(.top, 6)
                            HStack(spacing: 8) {
                                ForEach(VQPlanSurvey.minuteChoices, id: \.self) { m in
                                    pill(m == 30 ? "30+" : "\(m)", selected: answers.minutes == m) { answers.minutes = m }
                                }
                            }
                            primary("See my plan", enabled: answers.minutes != nil) {
                                ladderOverride = nil
                                step = 4
                            }
                        }
                    }
                default:
                    result(VQPlanSurvey.recommend(answers, ladderOverride: ladderOverride, salahPicks: salahPicks))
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
            .animation(.easeOut(duration: 0.2), value: answers.style)
            .animation(.easeOut(duration: 0.2), value: answers.readAfterChosen)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(vq.background)
        #if DEBUG
        // Simulator hook: VQ_SURVEY_DEMO=ramadan jumps to the result for Ramadan · few a week · slow · 10 min.
        .onAppear {
            switch ProcessInfo.processInfo.environment["VQ_SURVEY_DEMO"] {
            case "ramadan":
                answers = VQPlanSurveyAnswers(why: .ramadan, habit: .fewAWeek, reading: .slow, style: .fiveSalah, minutes: 10)
                step = 4
            case "daily":
                answers = VQPlanSurveyAnswers(why: .khatmah, habit: .daily, reading: .fluent, style: .fiveSalah, minutes: 10)
                step = 4
            case "gentle":
                answers = VQPlanSurveyAnswers(why: .reconnect, habit: .rarely, reading: .slow, style: .fiveSalah, minutes: 10)
                step = 4
            case "isha":
                answers = VQPlanSurveyAnswers(why: .habit, habit: .rarely, reading: .translation, style: .singleDaily, minutes: 20, anchor: .isha)
                step = 4
            case "step3":
                answers = VQPlanSurveyAnswers(why: .habit, habit: .rarely, reading: .translation, style: .singleDaily, minutes: 20, customTimeMinutes: 21 * 60 + 30)
                step = 3
            default: break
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
            if result.style == .fiveSalah, result.pace.isGentle {
                VQGentleSalahPicker(pace: result.pace, selected: result.salahs) { salahPicks = $0 }
                    .padding(.top, 6)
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
        let offer = VQPlanSurvey.fourPagesOffer(answers, result)
        let fourPagesMinutes = VQPlanSurvey.popularWayMinutes(result.minutesPerPage)
        // Ramadan: the 4-pages Khatmah is the main offer, for everyone.
        if offer == .ramadan {
            VStack(alignment: .leading, spacing: 6) {
                Text("KHATMAH IN RAMADAN").font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(gold)
                Text("4 pages after each Salah × 5 = 20 pages = 1 Juz’ a day").font(.body.weight(.semibold)).foregroundStyle(vq.textPrimary)
                Text("30 days of Ramadan = the whole Qur’an").font(.body.weight(.semibold)).foregroundStyle(vq.textPrimary)
                Text(VQPlanSurvey.isRamadanSeason()
                     ? "For you, ~\(fourPagesMinutes) min after each Salah."
                     : "For you, ~\(fourPagesMinutes) min after each Salah. Create it just before Ramadan, or try it now to get used to it.")
                    .font(.footnote).foregroundStyle(vq.textSecondary)
                primary("Try it", enabled: true) { tryFourPages() }
                    .padding(.top, 4)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(gold.opacity(0.7), lineWidth: 1.2))
        }
        // How it adds up, step by step.
        VStack(alignment: .leading, spacing: 6) {
            Text("HOW IT ADDS UP").font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(gold)
            let steps = VQPlanSurvey.breakdown(result)
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                let last = i == steps.count - 1
                Text(step)
                    .font(last ? .subheadline : .body.weight(.semibold))
                    .foregroundStyle(last ? vq.textSecondary : vq.textPrimary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(vq.stroke, lineWidth: 1))
        // Outside Ramadan: an invitation, worded for how the user reads now.
        if offer == .regular || offer == .gentle {
            let regular = offer == .regular
            Button { tryFourPages() } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(regular ? "The way many finish every month" : "When you’re ready").font(.subheadline.weight(.bold)).foregroundStyle(gold)
                    Text(regular
                         ? "4 pages after each Salah × 5 = 20 pages = 1 Juz’ a day = the whole Qur’an in 30 days. For you, ~\(fourPagesMinutes) min after each Salah."
                         : "Many begin with 4 pages after each Salah: 1 Juz’ a day, the whole Qur’an in 30 days. For you, ~\(fourPagesMinutes) min after each Salah.")
                        .font(.footnote).foregroundStyle(vq.textSecondary)
                        .multilineTextAlignment(.leading)
                    Text("Try it ›")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(vq.isDark ? hex(0x6FD3B8) : vq.accent)
                        .padding(.top, 2)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(gold.opacity(0.45), lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
        }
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
            VStack(alignment: .leading, spacing: 8) { content() }.padding(.top, 4)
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

    private var customTimeBinding: Binding<Date> {
        Binding(
            get: {
                let m = answers.customTimeMinutes ?? 20 * 60
                return Calendar.current.date(from: DateComponents(hour: m / 60, minute: m % 60)) ?? Date()
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                answers.customTimeMinutes = (c.hour ?? 20) * 60 + (c.minute ?? 0)
            }
        )
    }

    private func pill(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.bold)).lineLimit(1)
                .frame(maxWidth: .infinity).padding(.vertical, 11)
                .foregroundStyle(selected ? vq.onAccentFill : vq.textPrimary)
                .background(selected ? vq.accentFill : vq.card, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(vq.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func tryFourPages() {
        answers.style = .fiveSalah
        ladderOverride = VQPlanSurvey.ladder.count - 1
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
