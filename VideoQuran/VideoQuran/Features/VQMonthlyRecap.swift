//
//  VQMonthlyRecap.swift
//  VideoQuran
//
//  My Qur'an Journey extras: the month calendar of days with the Qur'an, and a monthly recap
//  to share. The recap is about the ayah that stayed with the reader, not numbers to show off:
//  one ayah, the days and the surahs, nothing else.
//

import QuranKit
import QuranViewFeature
import SwiftUI

// MARK: - Month calendar

/// Browseable month calendar, Monday first; gold days are days with the Qur'an and tap to inspect.
struct VQMonthCalendar: View {
    @ObservedObject private var days = VQQuranDays.shared
    @ObservedObject private var journal = RecitationMilestoneTracker.shared
    @Environment(\.vq) private var vq
    @State private var monthOffset = 0
    @State private var selectedDateKey: String?

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }

    var body: some View {
        let _ = journal.journalDailySeconds.count
        let calendar = Self.calendar
        let now = Date()
        let counted = days.allDays
        let currentMonthStart = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let displayedMonth = calendar.date(byAdding: .month, value: monthOffset, to: currentMonthStart) ?? currentMonthStart
        let first = calendar.dateInterval(of: .month, for: displayedMonth)?.start ?? displayedMonth
        let dayCount = calendar.range(of: .day, in: .month, for: displayedMonth)?.count ?? 30
        let lead = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        // Cells: nil before the 1st, then day numbers, padded to whole weeks.
        let cells: [Int?] = Array(repeating: nil, count: lead) + (1 ... dayCount).map { $0 }
        let weeks = stride(from: 0, to: cells.count, by: 7).map { start in
            (0 ..< 7).map { start + $0 < cells.count ? cells[start + $0] : nil }
        }
        let hijriReference = monthOffset == 0
            ? now
            : (calendar.date(byAdding: .day, value: min(14, dayCount - 1), to: first) ?? first)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Button {
                    monthOffset -= 1
                    selectedDateKey = nil
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(vq.textSecondary)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Previous month")

                Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                    .font(.subheadline.weight(.semibold))

                Button {
                    if monthOffset < 0 {
                        monthOffset += 1
                        selectedDateKey = nil
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(monthOffset < 0 ? vq.textSecondary : vq.textSecondary.opacity(0.25))
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .disabled(monthOffset >= 0)
                .accessibilityLabel("Next month")

                Spacer()
                Text(VQMonthlyRecap.hijriMonth(hijriReference)).font(.caption).foregroundStyle(vq.textSecondary)
            }
            // A plain Grid: a lazy grid inside a List row loops its self-sizing.
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow {
                    ForEach(0 ..< 7, id: \.self) { index in
                        Text(calendar.veryShortStandaloneWeekdaySymbols[(index + calendar.firstWeekday - 1) % 7])
                            .font(.caption2.weight(.semibold)).foregroundStyle(vq.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                ForEach(weeks.indices, id: \.self) { week in
                    GridRow {
                        ForEach(0 ..< 7, id: \.self) { column in
                            if let day = weeks[week][column] {
                                dayCell(day, first: first, counted: counted, now: now, calendar: calendar)
                            } else {
                                Color.clear.frame(height: 30)
                            }
                        }
                    }
                }
            }
            if let key = selectedDateKey {
                let daySurahs = days.surahs(onDateKey: key)
                let surahLine: String = {
                    if daySurahs.isEmpty { return "Day with the Qur’an" }
                    let shown = daySurahs.prefix(4).map { VQSurahNames.english($0) }.joined(separator: ", ")
                    return daySurahs.count > 4 ? "\(shown) +\(daySurahs.count - 4) more" : shown
                }()
                HStack(spacing: 8) {
                    Text(key).font(.caption.weight(.semibold)).foregroundStyle(vq.accent)
                    Text(surahLine).font(.caption).foregroundStyle(vq.textPrimary).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(vq.pillBg, in: RoundedRectangle(cornerRadius: 10))
                .padding(.top, 2)
            }
        }
    }

    private func dayCell(_ day: Int, first: Date, counted: Set<String>, now: Date, calendar: Calendar) -> some View {
        let date = calendar.date(byAdding: .day, value: day - 1, to: first) ?? first
        let key = VQKhatmahEngine.dateKey(date)
        let isCounted = counted.contains(key)
        let isToday = calendar.isDate(date, inSameDayAs: now)
        let isSelected = selectedDateKey == key
        return Button {
            guard isCounted else { return }
            selectedDateKey = isSelected ? nil : key
        } label: {
            Text("\(day)")
                .font(.caption.weight(isCounted || isToday ? .bold : .regular).monospacedDigit())
                .foregroundStyle(isCounted ? hex(0x07221C) : (date > now ? vq.textSecondary.opacity(0.5) : vq.textPrimary))
                .frame(width: 30, height: 30)
                .background(isCounted ? vqGold : Color.clear, in: Circle())
                .overlay(
                    Circle().stroke(
                        isSelected ? vq.accent : (isToday ? vq.activeBorder : .clear),
                        lineWidth: isSelected ? 2 : 1.5
                    )
                )
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .disabled(!isCounted)
        .accessibilityLabel("\(date.formatted(date: .long, time: .omitted)): \(isCounted ? "with the Qur’an" : "not yet")")
    }
}

// MARK: - Monthly recap

enum VQMonthlyRecap {
    static func hijriMonth(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .islamicUmmAlQura)
        formatter.locale = Locale(identifier: "en")
        formatter.dateFormat = "MMMM y"
        return formatter.string(from: date)
    }

    /// When nothing was kept this month: "Indeed, with hardship comes ease" (94:6).
    static let fallback = (sura: 94, ayah: 6)
}

/// The image people share: one ayah, the month, the days and the surahs.
struct VQMonthlyRecapCard: View {
    let ayah: VQAyah
    let days: Int
    let surahs: Int
    let month: String
    var isKeptAyah: Bool = true

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 6) {
                Text("MY MONTH WITH THE QUR’AN").font(.system(size: 13, weight: .bold)).tracking(1.6).foregroundStyle(vqGold)
                Text(month).font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.75))
            }
            Spacer(minLength: 0)
            Text(ayah.arabic)
                .font(.quranArabic(28))
                .multilineTextAlignment(.center)
                .lineSpacing(10)
                .foregroundStyle(.white)
                .environment(\.layoutDirection, .rightToLeft)
                .minimumScaleFactor(0.5)
            if let translation = ayah.translation {
                Text(translation)
                    .font(.system(size: 16))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.85))
                    .minimumScaleFactor(0.6)
            }
            Text(ayah.number.vqReference).font(.system(size: 14, weight: .semibold)).foregroundStyle(vqGold)
            Spacer(minLength: 0)
            if isKeptAyah {
                Text("The ayah that stayed with me")
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.7))
            }
            HStack(spacing: 18) {
                Label("\(days) day\(days == 1 ? "" : "s") with the Qur’an", systemImage: "calendar")
                Label("\(surahs) surah\(surahs == 1 ? "" : "s")", systemImage: "book")
            }
            .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
            Text("Video Quran").font(.system(size: 12, weight: .bold)).tracking(1).foregroundStyle(.white.opacity(0.55))
        }
        .padding(36)
        .frame(width: 400, height: 500)
        .background(LinearGradient(colors: [hex(0x0E4A38), hex(0x07221C)], startPoint: .top, endPoint: .bottom))
    }
}

/// The Journey section: a preview, choose among the ayahs kept this month, share as image or video.
struct VQMonthlyRecapSection: View {
    @ObservedObject private var days = VQQuranDays.shared
    @EnvironmentObject private var settings: VQSettings
    @Environment(\.vq) private var vq
    @Environment(\.displayScale) private var displayScale
    @State private var ayah: VQAyah?
    @State private var choice: AyahNumber?
    @State private var image: UIImage?

    private var monthPrefix: String { VQQuranDays.monthPrefix(Date()) }
    private var kept: [AyahNumber] { days.keptAyahs(monthPrefix: monthPrefix) }
    private var surahCount: Int { days.surahs(lastDays: Calendar.current.component(.day, from: Date())).count }
    private var monthLabel: String { "\(Date().formatted(.dateTime.month(.wide).year())) · \(VQMonthlyRecap.hijriMonth(Date()))" }

    var body: some View {
        Section {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .frame(maxWidth: 220).frame(maxWidth: .infinity)
                    .accessibilityLabel("Monthly recap card")
            }
            if kept.count > 1 {
                Picker("Ayah", selection: Binding(get: { choice ?? kept.first }, set: { choice = $0 })) {
                    ForEach(kept, id: \.self) { verse in Text(verse.vqReference).tag(Optional(verse)) }
                }
            }
            HStack(spacing: 10) {
                if let image {
                    ShareLink(item: Image(uiImage: image), preview: SharePreview("My month with the Qur’an", image: Image(uiImage: image))) {
                        Label("Share as Image", systemImage: "photo")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(vq.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(vq.pillBg, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
                if let ayah {
                    VQPill(filled: true, action: { VQShare.present(verses: [ayah.number], asVideo: true) }) {
                        Label("Share as Video", systemImage: "film")
                    }
                }
            }
        } header: {
            Text("This Month’s Recap")
        } footer: {
            Text(kept.isEmpty
                ? "The ayah you pick in “Which ayah stayed with you?” after a reading block appears here."
                : "“Whoever guides to good gets a reward like the one who does it” · Muslim 1893")
        }
        .task(id: "\(choice?.description ?? kept.first?.description ?? "-")-\(settings.activeTranslationId ?? -1)") { await render() }
    }

    private func render() async {
        let repository = VQQuranRepository.shared
        guard let verse = choice ?? kept.first ?? repository.verse(sura: VQMonthlyRecap.fallback.sura, ayah: VQMonthlyRecap.fallback.ayah),
              let loaded = try? await repository.ayahs([verse], translationId: settings.activeTranslationId).first else { return }
        ayah = loaded
        let renderer = ImageRenderer(content: VQMonthlyRecapCard(
            ayah: loaded,
            days: days.daysThisMonth,
            surahs: surahCount,
            month: monthLabel,
            isKeptAyah: !kept.isEmpty
        ))
        renderer.scale = max(displayScale, 3)
        image = renderer.uiImage
    }
}
