//
//  VQPrayerTimesWidget.swift
//  VideoQuran + VideoQuranWidgets
//
//  "Prayer Times" widget: Fajr, Sunrise and the five prayers for the day with the Hijri date. The
//  next one is highlighted with a live countdown (system-drawn, the app never runs to count); a
//  prayer that began in the last 30 minutes reads "Now". The list stays on today until midnight
//  (a reading plan's Isha block is open until then); after Isha the next is tomorrow's Fajr. Also used by the in-app guide's live preview.
//  Android: ReelsPrayerTimesWidget (same rules).
//

import SwiftUI

/// Umm al-Qura Hijri date with the user's day adjustment (Android: ReelsHijriAdjustment).
enum VQHijri {
    static let offsetRange = -2 ... 2
    /// Same English names as Android.
    static let months = [
        "Muharram", "Safar", "Rabi' I", "Rabi' II", "Jumada I", "Jumada II",
        "Rajab", "Sha'ban", "Ramadan", "Shawwal", "Dhul Qi'dah", "Dhul Hijjah",
    ]

    struct Day: Equatable {
        let day: Int
        let month: Int
        let year: Int
        var monthName: String { months[max(0, min(11, month - 1))] }
        /// "25 Jumada II 1448"
        var label: String { "\(day) \(monthName) \(year)" }
        /// "25 Jumada II"
        var short: String { "\(day) \(monthName)" }
    }

    static func day(for date: Date, offset: Int, calendar: Calendar = .current) -> Day {
        let shifted = VQDayKey.adding(days: offset, to: date, calendar: calendar)
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = calendar.timeZone
        let parts = hijri.dateComponents([.year, .month, .day], from: shifted)
        return Day(day: parts.day ?? 1, month: parts.month ?? 1, year: parts.year ?? 1)
    }
}

struct VQPrayerTimesState {
    enum Kind: CaseIterable {
        case fajr, sunrise, dhuhr, asr, maghrib, isha
        var title: String {
            switch self {
            case .fajr: "Fajr"
            case .sunrise: "Sunrise"
            case .dhuhr: "Dhuhr"
            case .asr: "Asr"
            case .maghrib: "Maghrib"
            case .isha: "Isha"
            }
        }
    }

    enum Status { case past, now, next, upcoming }

    struct Row: Identifiable {
        let kind: Kind
        let date: Date
        let status: Status
        var id: Kind { kind }
    }

    static let nowWindow: TimeInterval = 30 * 60

    let date: Date
    let cityName: String
    /// The day shown: always today. It changes at midnight, not after Isha.
    let day: Date
    let hijri: VQHijri.Day
    let rows: [Row]
    let next: Row

    static func times(_ snapshot: VQWidgetSnapshot, on day: Date, calendar: Calendar = .current) -> [(Kind, Date)] {
        let p = snapshot.prayer
        let s = VQPrayerTimes.schedule(
            for: day, latitude: p.latitude, longitude: p.longitude, timeZone: calendar.timeZone, method: p.method, madhab: p.madhab
        )
        let minutes = [s.fajr, s.sunrise, s.dhuhr, s.asr, s.maghrib, s.isha]
        return zip(Kind.allCases, minutes).map { ($0, VQDayKey.date(on: day, minutes: $1, calendar: calendar)) }
    }

    static func make(_ snapshot: VQWidgetSnapshot, at date: Date, calendar: Calendar = .current) -> VQPrayerTimesState {
        let today = times(snapshot, on: date, calendar: calendar)
        let tomorrowDay = VQDayKey.adding(days: 1, to: date, calendar: calendar)
        let tomorrow = times(snapshot, on: tomorrowDay, calendar: calendar)
        let shown = today
        let next = (today + tomorrow).first { $0.1 > date } ?? tomorrow[0]
        let current = shown.last { $0.0 != .sunrise && $0.1 <= date && date < $0.1.addingTimeInterval(nowWindow) }
        let rows = shown.map { kind, at -> Row in
            let status: Status
            if kind == next.0 && at == next.1 { status = .next }
            else if at > date { status = .upcoming }
            else if current?.1 == at { status = .now }
            else { status = .past }
            return Row(kind: kind, date: at, status: status)
        }
        let day = date
        return VQPrayerTimesState(
            date: date, cityName: snapshot.prayer.cityName, day: day,
            hijri: VQHijri.day(for: day, offset: snapshot.hijriOffset ?? 0, calendar: calendar),
            rows: rows, next: Row(kind: next.0, date: next.1, status: .next)
        )
    }

    /// Moments within `hours` when what the widget shows changes: each time, the end of "Now", midnight.
    static func changeDates(_ snapshot: VQWidgetSnapshot, from start: Date, hours: Int = 24, calendar: Calendar = .current) -> [Date] {
        let end = start.addingTimeInterval(TimeInterval(hours * 3600))
        var dates: [Date] = []
        for offset in 0 ... 2 {
            let day = VQDayKey.adding(days: offset, to: start, calendar: calendar)
            dates.append(VQDayKey.date(on: day, minutes: 0, calendar: calendar))
            for (_, at) in times(snapshot, on: day, calendar: calendar) {
                dates += [at, at.addingTimeInterval(nowWindow)]
            }
        }
        return Array(Set(dates.filter { $0 > start && $0 <= end })).sorted()
    }
}

// MARK: - Views

struct VQPrayerTimesWidgetView: View {
    @Environment(\.vqWidgetPalette) private var palette
    let state: VQPrayerTimesState
    let size: VQWidgetSize

    var body: some View {
        switch size {
        case .small: small
        case .large: large
        default: medium
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.hijri.short)
                .font(.caption.weight(.bold))
                .foregroundStyle(palette.gold)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Text(state.next.kind.title).font(.title2.weight(.bold))
            Text(state.next.date, style: .time).font(.subheadline).foregroundStyle(palette.secondary)
            countdown.font(.title3.weight(.semibold))
        }
        .foregroundStyle(palette.text)
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(state.hijri.label).font(.caption.weight(.bold)).foregroundStyle(palette.gold).lineLimit(1)
                Spacer(minLength: 6)
                gregorian(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(state.next.kind.title).font(.title3.weight(.bold))
                Text(state.next.date, style: .time).font(.subheadline).foregroundStyle(palette.secondary)
                Spacer(minLength: 4)
                countdown.font(.title3.weight(.semibold)).frame(maxWidth: 110, alignment: .trailing)
            }
            Spacer(minLength: 2)
            HStack(spacing: 3) {
                ForEach(state.rows) { row in
                    VStack(spacing: 2) {
                        Text(row.kind.title).font(.caption2.weight(.semibold))
                        Text(row.date, format: .dateTime.hour(.conversationalDefaultDigits(amPM: .omitted)).minute()).font(.caption2)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(background(row.status), in: RoundedRectangle(cornerRadius: 9))
                    .overlay {
                        // "Now" is outlined, not filled, so only "Next" reads as the highlight.
                        if row.status == .now {
                            RoundedRectangle(cornerRadius: 9).strokeBorder(palette.gold.opacity(0.6), lineWidth: 1)
                        }
                    }
                    .foregroundStyle(color(row.status))
                }
            }
        }
        .foregroundStyle(palette.text)
        .padding(12)
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(state.hijri.label).font(.headline).foregroundStyle(palette.gold).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 6)
                    Text(state.cityName.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(palette.secondary).lineLimit(1)
                }
                gregorian(.dateTime.weekday(.wide).day().month(.wide))
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(state.next.kind.title).font(.title2.weight(.bold))
                    Text(state.next.date, style: .time).font(.subheadline).foregroundStyle(palette.secondary)
                    Spacer(minLength: 4)
                    countdown.font(.title2.weight(.semibold)).frame(maxWidth: 130, alignment: .trailing)
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Rectangle()
                .fill(palette.divider)
                .frame(height: 0.5)

            ForEach(Array(state.rows.enumerated()), id: \.element.id) { index, row in
                HStack {
                    Text(row.kind.title).font(.subheadline.weight(.semibold))
                    Spacer()
                    if let tag = tag(row.status) {
                        Text(tag).font(.caption2.weight(.bold))
                    }
                    Text(row.date, style: .time).font(.subheadline).monospacedDigit()
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(bandBackground(row.status, index: index))
                .overlay(alignment: .leading) {
                    // "Now" gets a gold bar on the leading edge, not a fill, so only "Next" reads as the highlight.
                    if row.status == .now {
                        Rectangle().fill(palette.gold).frame(width: 3)
                    }
                }
                .foregroundStyle(color(row.status))

                if index < state.rows.count - 1 {
                    Rectangle()
                        .fill(palette.divider)
                        .frame(height: 0.5)
                }
            }
        }
        .foregroundStyle(palette.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func gregorian(_ format: Date.FormatStyle) -> some View {
        Text(state.day, format: format)
        .font(.caption)
        .foregroundStyle(palette.secondary)
        .lineLimit(1)
    }

    private var countdown: some View {
        Text(timerInterval: state.date ... max(state.next.date, state.date), countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .foregroundStyle(palette.mint)
    }

    private func tag(_ status: VQPrayerTimesState.Status) -> String? {
        switch status {
        case .now: "Now"
        case .next: "Next"
        default: nil
        }
    }

    private func color(_ status: VQPrayerTimesState.Status) -> Color {
        switch status {
        case .next: palette.mint
        case .now: palette.gold
        case .past: palette.past
        case .upcoming: palette.upcoming
        }
    }

    private func background(_ status: VQPrayerTimesState.Status) -> Color {
        switch status {
        case .next: palette.mint.opacity(0.22)
        default: palette.card
        }
    }

    private func bandBackground(_ status: VQPrayerTimesState.Status, index: Int) -> Color {
        switch status {
        case .next: palette.mint.opacity(0.24)
        default: index.isMultiple(of: 2) ? palette.rowEven : .clear
        }
    }
}
