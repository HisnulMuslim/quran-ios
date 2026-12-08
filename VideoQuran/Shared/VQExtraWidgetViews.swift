//
//  VQExtraWidgetViews.swift
//  VideoQuran + VideoQuranWidgets
//
//  Daily Ayah and My Qur'an Journey widgets, styled with VQWidgetPalette.
//

import SwiftUI

struct VQDailyAyahWidgetView: View {
    let ayah: VQWidgetSnapshot.DailyAyah
    let size: VQWidgetSize

    @Environment(\.vqWidgetPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: size == .small ? 6 : 8) {
            HStack(spacing: 6) {
                Text("DAILY AYAH")
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(palette.mint)
                Spacer(minLength: 4)
                Text(size == .small ? ayah.reference : "\(ayah.surahName) · \(ayah.reference)")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Text(ayah.arabic)
                .font(.system(size: size == .small ? 14 : 16, weight: .medium))
                .foregroundStyle(palette.text)
                .multilineTextAlignment(.trailing)
                .lineLimit(size == .small ? 3 : 2)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .environment(\.layoutDirection, .rightToLeft)

            if size != .small && !ayah.translation.isEmpty {
                Text(ayah.translation)
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondary)
                    .lineLimit(size == .large ? 4 : 2)
            }

            Spacer(minLength: 0)

            HStack {
                if size == .small {
                    Text(ayah.surahName)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(palette.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 8.5, weight: .bold))
                    Text("Watch")
                        .font(.system(size: 10.5, weight: .bold))
                }
                .foregroundStyle(palette.onAccent)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(palette.mint, in: Capsule())
            }
        }
        .padding(size == .small ? 12 : 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct VQJourneyWidgetView: View {
    let journey: VQWidgetSnapshot.Journey
    let size: VQWidgetSize

    @Environment(\.vqWidgetPalette) private var palette

    private var goalProgress: Double {
        let goal = max(1, journey.dailyGoalMinutes)
        return min(1.0, Double(max(0, journey.todayMinutes)) / Double(goal))
    }

    private var goalReached: Bool {
        journey.dailyGoalMinutes > 0 && journey.todayMinutes >= journey.dailyGoalMinutes
    }

    private var khatmahProgress: Double? {
        guard let done = journey.khatmahCompletedPages, let total = journey.khatmahTotalPages, total > 0 else { return nil }
        return min(1.0, Double(max(0, done)) / Double(total))
    }

    private var totalTimeLabel: String? {
        guard let mins = journey.totalMinutes, mins > 0 else { return nil }
        let h = mins / 60
        let m = mins % 60
        if h > 0 { return m > 0 ? "\(h)h \(m)m total" : "\(h)h total" }
        return "\(m)m total"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: size == .small ? 6 : 7) {
            HStack(spacing: 5) {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.gold)
                Text(size == .small ? "JOURNEY" : "MY QUR’AN JOURNEY")
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(palette.secondary)
                Spacer(minLength: 4)
                if size != .small {
                    HStack(spacing: 3) {
                        if goalReached {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        Text(goalReached ? "Goal reached" : "\(journey.todayMinutes)m / \(journey.dailyGoalMinutes)m")
                            .font(.system(size: 10, weight: .bold))
                            .monospacedDigit()
                    }
                    .foregroundStyle(goalReached ? palette.gold : palette.mint)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background((goalReached ? palette.gold : palette.mint).opacity(0.16), in: Capsule())
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(journey.totalDays)")
                    .font(.system(size: size == .small ? 26 : 28, weight: .bold))
                    .foregroundStyle(palette.text)
                    .monospacedDigit()
                Text(journey.totalDays == 1 ? "day with the Qur’an" : "days with the Qur’an")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if size != .small {
                    if let totalTime = totalTimeLabel {
                        Spacer(minLength: 4)
                        Text(totalTime)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(palette.secondary)
                    } else if journey.surahsCount > 0 {
                        Spacer(minLength: 4)
                        Text("\(journey.surahsCount) surahs")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(palette.secondary)
                    }
                }
            }

            // Adaptive bar: Khatmah path when plan active, else daily goal bar
            VStack(alignment: .leading, spacing: 3) {
                if size != .small, let done = journey.khatmahCompletedPages, let total = journey.khatmahTotalPages, total > 0 {
                    let pct = Int((Double(done) / Double(total) * 100.0).rounded())
                    HStack {
                        Text(journey.khatmahJuz.map { "Juz’ \($0) · \(done) / \(total) pages" } ?? "\(done) / \(total) pages")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.secondary)
                        Spacer(minLength: 4)
                        Text("\(pct)%")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.mint)
                            .monospacedDigit()
                    }
                }
                let barProgress = khatmahProgress ?? goalProgress
                let barTint = khatmahProgress != nil ? palette.mint : (goalReached ? palette.gold : palette.mint)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.card)
                        Capsule()
                            .fill(barTint)
                            .frame(width: max(barProgress > 0 ? 6 : 0, geo.size.width * barProgress))
                    }
                }
                .frame(height: 5)
            }

            // 7-day strip inside subtle card
            HStack(spacing: size == .small ? 4 : 6) {
                let count = min(journey.weekActive.count, journey.weekLabels.count)
                ForEach(0 ..< count, id: \.self) { i in
                    let active = journey.weekActive[i]
                    let isToday = journey.todayIndex == i
                    Text(journey.weekLabels[i])
                        .font(.system(size: size == .small ? 9.5 : 10.5, weight: .bold))
                        .foregroundStyle(active ? palette.onAccent : (isToday ? palette.text : palette.secondary))
                        .frame(maxWidth: .infinity)
                        .frame(height: size == .small ? 20 : 22)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(active ? palette.mint : palette.card)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(isToday ? palette.gold : Color.clear, lineWidth: 1.2)
                        )
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 5) {
                if size == .small {
                    Image(systemName: goalReached ? "checkmark.circle.fill" : "clock.fill")
                        .font(.system(size: 9.5))
                        .foregroundStyle(goalReached ? palette.gold : palette.mint)
                    Text(goalReached ? "Daily goal reached" : "\(journey.todayMinutes)m / \(journey.dailyGoalMinutes)m today")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(goalReached ? palette.gold : palette.secondary)
                        .lineLimit(1)
                } else {
                    Image(systemName: journey.milestoneLine != nil ? "sparkles" : "chevron.right.circle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(palette.gold)
                    Text(journey.milestoneLine ?? "View reading log & surah map")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)
                }
            }
        }
        .padding(size == .small ? 12 : 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
