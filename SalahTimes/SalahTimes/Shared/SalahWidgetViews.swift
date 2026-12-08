//
//  SalahWidgetViews.swift
//  SalahTimes + SalahTimesWidgets
//

import SwiftUI

struct SalahWidgetColors {
    let swatchBg: Color
    let borderColor: Color?
    let accent: Color
    let bandNext: Color
    let bandNow: Color
    let nowText: Color
    let hijri: Color
    let text: Color
    let secondary: Color
    let past: Color
    let bandEven: Color
    let cellBg: Color
    let divider: Color
    let isLight: Bool
}

enum SalahWidgetPalette {
    static func colors(for theme: SalahWidgetTheme) -> SalahWidgetColors {
        switch theme {
        case .charcoal:
            return SalahWidgetColors(
                swatchBg: Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1F / 255),
                borderColor: Color(red: 0x2A / 255, green: 0x2B / 255, blue: 0x32 / 255),
                accent: Color(red: 0x6F / 255, green: 0xD3 / 255, blue: 0xB8 / 255),
                bandNext: Color(red: 0x6F / 255, green: 0xD3 / 255, blue: 0xB8 / 255).opacity(0.18),
                bandNow: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255).opacity(0.20),
                nowText: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                hijri: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                text: Color(red: 0xEC / 255, green: 0xEE / 255, blue: 0xF2 / 255),
                secondary: Color(red: 0xA6 / 255, green: 0xAA / 255, blue: 0xB6 / 255),
                past: Color(red: 0xA6 / 255, green: 0xAA / 255, blue: 0xB6 / 255).opacity(0.70),
                bandEven: Color(red: 0x25 / 255, green: 0x26 / 255, blue: 0x2B / 255).opacity(0.45),
                cellBg: Color.white.opacity(0.07),
                divider: Color(red: 0x38 / 255, green: 0x3A / 255, blue: 0x44 / 255),
                isLight: false
            )
        case .charcoalGold:
            return SalahWidgetColors(
                swatchBg: Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1F / 255),
                borderColor: Color(red: 0x2A / 255, green: 0x2B / 255, blue: 0x32 / 255),
                accent: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                bandNext: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255).opacity(0.18),
                bandNow: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255).opacity(0.20),
                nowText: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                hijri: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                text: Color(red: 0xEC / 255, green: 0xEE / 255, blue: 0xF2 / 255),
                secondary: Color(red: 0xA6 / 255, green: 0xAA / 255, blue: 0xB6 / 255),
                past: Color(red: 0xA6 / 255, green: 0xAA / 255, blue: 0xB6 / 255).opacity(0.70),
                bandEven: Color(red: 0x25 / 255, green: 0x26 / 255, blue: 0x2B / 255).opacity(0.45),
                cellBg: Color.white.opacity(0.07),
                divider: Color(red: 0x38 / 255, green: 0x3A / 255, blue: 0x44 / 255),
                isLight: false
            )
        case .frostedGlass:
            return SalahWidgetColors(
                swatchBg: Color(red: 0x18 / 255, green: 0x1B / 255, blue: 0x24 / 255),
                borderColor: Color(red: 0x2B / 255, green: 0x2F / 255, blue: 0x3E / 255),
                accent: Color(red: 0x7D / 255, green: 0x8C / 255, blue: 0xE0 / 255),
                bandNext: Color(red: 0x7D / 255, green: 0x8C / 255, blue: 0xE0 / 255).opacity(0.27),
                bandNow: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255).opacity(0.20),
                nowText: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                hijri: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                text: .white,
                secondary: Color.white.opacity(0.72),
                past: Color.white.opacity(0.48),
                bandEven: Color.white.opacity(0.05),
                cellBg: Color.white.opacity(0.08),
                divider: Color.white.opacity(0.12),
                isLight: false
            )
        case .midnightGold:
            return SalahWidgetColors(
                swatchBg: Color(red: 0x0D / 255, green: 0x16 / 255, blue: 0x28 / 255),
                borderColor: nil,
                accent: Color(red: 0x7C / 255, green: 0xC4 / 255, blue: 0xFA / 255),
                bandNext: Color(red: 0x7C / 255, green: 0xC4 / 255, blue: 0xFA / 255).opacity(0.22),
                bandNow: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255).opacity(0.20),
                nowText: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                hijri: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                text: .white,
                secondary: Color.white.opacity(0.68),
                past: Color.white.opacity(0.45),
                bandEven: Color.white.opacity(0.04),
                cellBg: Color.white.opacity(0.08),
                divider: Color.white.opacity(0.10),
                isLight: false
            )
        case .emerald:
            return SalahWidgetColors(
                swatchBg: Color(red: 0x0F / 255, green: 0x3D / 255, blue: 0x33 / 255),
                borderColor: nil,
                accent: Color(red: 0x6F / 255, green: 0xD3 / 255, blue: 0xB8 / 255),
                bandNext: Color(red: 0x6F / 255, green: 0xD3 / 255, blue: 0xB8 / 255).opacity(0.22),
                bandNow: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255).opacity(0.20),
                nowText: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                hijri: Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255),
                text: .white,
                secondary: Color.white.opacity(0.68),
                past: Color.white.opacity(0.48),
                bandEven: Color.white.opacity(0.05),
                cellBg: Color.white.opacity(0.08),
                divider: Color.white.opacity(0.10),
                isLight: false
            )
        case .light:
            return SalahWidgetColors(
                swatchBg: .white,
                borderColor: Color(red: 0x18 / 255, green: 0x1A / 255, blue: 0x20 / 255).opacity(0.10),
                accent: Color(red: 0x47 / 255, green: 0x58 / 255, blue: 0xB8 / 255),
                bandNext: Color(red: 0x47 / 255, green: 0x58 / 255, blue: 0xB8 / 255).opacity(0.14),
                bandNow: Color(red: 0x9A / 255, green: 0x6B / 255, blue: 0x1E / 255).opacity(0.15),
                nowText: Color(red: 0x9A / 255, green: 0x6B / 255, blue: 0x1E / 255),
                hijri: Color(red: 0x9A / 255, green: 0x6B / 255, blue: 0x1E / 255),
                text: Color(red: 0x18 / 255, green: 0x1A / 255, blue: 0x20 / 255),
                secondary: Color(red: 0x5A / 255, green: 0x5F / 255, blue: 0x70 / 255),
                past: Color(red: 0x8F / 255, green: 0x95 / 255, blue: 0xA6 / 255),
                bandEven: Color(red: 0x18 / 255, green: 0x1A / 255, blue: 0x20 / 255).opacity(0.04),
                cellBg: Color(red: 0x18 / 255, green: 0x1A / 255, blue: 0x20 / 255).opacity(0.05),
                divider: Color(red: 0x18 / 255, green: 0x1A / 255, blue: 0x20 / 255).opacity(0.09),
                isLight: true
            )
        }
    }

    @ViewBuilder
    static func backgroundView(for theme: SalahWidgetTheme) -> some View {
        switch theme {
        case .charcoal, .charcoalGold:
            LinearGradient(
                colors: [
                    Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1F / 255),
                    Color(red: 0x14 / 255, green: 0x14 / 255, blue: 0x16 / 255),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        case .frostedGlass:
            LinearGradient(
                colors: [
                    Color(red: 0x18 / 255, green: 0x1B / 255, blue: 0x24 / 255),
                    Color(red: 0x10 / 255, green: 0x12 / 255, blue: 0x18 / 255),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        case .midnightGold:
            LinearGradient(
                colors: [
                    Color(red: 0x0D / 255, green: 0x16 / 255, blue: 0x28 / 255),
                    Color(red: 0x16 / 255, green: 0x23 / 255, blue: 0x3B / 255),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .emerald:
            LinearGradient(
                colors: [
                    Color(red: 0x0F / 255, green: 0x3D / 255, blue: 0x33 / 255),
                    Color(red: 0x07 / 255, green: 0x22 / 255, blue: 0x1C / 255),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .light:
            LinearGradient(
                colors: [
                    .white,
                    Color(red: 0xEE / 255, green: 0xF1 / 255, blue: 0xF8 / 255),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - Widget 1: Prayer Times (Bands)

struct SalahPrayerTimesWidgetView: View {
    enum LayoutSize { case medium, large }

    let state: SalahWidgetScheduleState
    let size: LayoutSize
    var is24Hour: Bool = false

    private var colors: SalahWidgetColors {
        SalahWidgetPalette.colors(for: state.snapshot.widgetTheme)
    }

    var body: some View {
        switch size {
        case .medium: medium
        case .large: large
        }
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(state.hijriLabel)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(colors.hijri)
                    .lineLimit(1)
                Spacer(minLength: 6)
                gregorianLabel(skeleton: "EEEdMMM")
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let activeIqama = state.activeIqama {
                    Text(state.snapshot.slotTitle(activeIqama.slot))
                        .font(.title3.weight(.bold))
                        .foregroundStyle(colors.nowText)
                    Text(formattedTime(activeIqama.adhanDate))
                        .font(.subheadline)
                        .foregroundStyle(colors.secondary)
                    Spacer(minLength: 4)
                    (Text(state.snapshot.string("iqama_in") + " ").font(.caption.weight(.semibold)) + Text(timerInterval: state.date ... max(activeIqama.iqamaEndDate, state.date), countsDown: true))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(colors.nowText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.trailing)
                } else {
                    Text(state.snapshot.slotTitle(state.next.slot))
                        .font(.title3.weight(.bold))
                        .foregroundStyle(colors.text)
                    Text(formattedTime(state.next.date))
                        .font(.subheadline)
                        .foregroundStyle(colors.secondary)
                    Spacer(minLength: 4)
                    countdown
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.trailing)
                }
            }
            Spacer(minLength: 2)
            HStack(spacing: 3) {
                ForEach(state.rows) { row in
                    VStack(spacing: 2) {
                        Text(state.snapshot.slotTitle(row.slot))
                            .font(.caption2.weight(.semibold))
                        Text(formattedCompactTime(row.date))
                            .font(.caption2)
                            .monospacedDigit()
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(cellBackground(row.status), in: RoundedRectangle(cornerRadius: 9))
                    .foregroundStyle(rowColor(row.status))
                }
            }
        }
        .foregroundStyle(colors.text)
        .padding(12)
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(state.hijriLabel)
                        .font(.headline)
                        .foregroundStyle(colors.hijri)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 6)
                    Text(state.snapshot.cityName.uppercased(with: state.snapshot.locale))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(colors.secondary)
                        .lineLimit(1)
                }
                gregorianLabel(skeleton: "EEEdMMM")
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let activeIqama = state.activeIqama {
                        Text(state.snapshot.slotTitle(activeIqama.slot))
                            .font(.title3.weight(.bold))
                            .foregroundStyle(colors.nowText)
                            .lineLimit(1)
                            .layoutPriority(1)
                        Spacer(minLength: 4)
                        (Text(state.snapshot.string("iqama_in") + " ").font(.caption.weight(.semibold)) + Text(timerInterval: state.date ... max(activeIqama.iqamaEndDate, state.date), countsDown: true))
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(colors.nowText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .multilineTextAlignment(.trailing)
                            // Soft pill in the current prayer's "now" tint, matching its row.
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(colors.bandNow, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    } else {
                        Text(state.snapshot.slotTitle(state.next.slot))
                            .font(.title3.weight(.bold))
                            .foregroundStyle(colors.text)
                            .lineLimit(1)
                            .layoutPriority(1)
                        Spacer(minLength: 4)
                        Text(timerInterval: state.date ... max(state.next.date, state.date), countsDown: true)
                            .font(.headline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(colors.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Rectangle()
                .fill(colors.divider)
                .frame(height: 0.5)

            ForEach(Array(state.rows.enumerated()), id: \.element.id) { index, row in
                HStack {
                    Text(state.snapshot.slotTitle(row.slot))
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if let tag = statusTag(row.status) {
                        Text(tag)
                            .font(.caption2.weight(.bold))
                    }
                    Text(formattedTime(row.date))
                        .font(.subheadline)
                        .monospacedDigit()
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(bandBackground(row.status, index: index))
                .foregroundStyle(rowColor(row.status))

                if index < state.rows.count - 1 {
                    Rectangle()
                        .fill(colors.divider)
                        .frame(height: 0.5)
                }
            }

            Rectangle()
                .fill(colors.divider)
                .frame(height: 0.5)

            HStack {
                // lastThirdDate is always the current or coming night's, so being past it means in it (until Fajr).
                let inLastThird = state.date >= state.lastThirdDate
                let ltColor = inLastThird ? colors.hijri : colors.secondary
                Text(state.snapshot.string("last_third_short"))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(ltColor)
                Spacer()
                Text(formattedTime(state.lastThirdDate))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(ltColor)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        .foregroundStyle(colors.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func gregorianLabel(skeleton: String) -> some View {
        let formatted = formatDate(state.day, skeleton: skeleton)
        return Text(formatted)
            .font(.caption)
            .foregroundStyle(colors.secondary)
            .lineLimit(1)
    }

    private var countdown: some View {
        Text(timerInterval: state.date ... max(state.next.date, state.date), countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .foregroundStyle(colors.accent)
    }

    private func formatDate(_ date: Date, skeleton: String) -> String {
        let fmt = DateFormatter()
        fmt.locale = state.snapshot.locale
        fmt.timeZone = state.snapshot.timeZone
        fmt.setLocalizedDateFormatFromTemplate(skeleton)
        return fmt.string(from: date)
    }

    private func formattedTime(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = state.snapshot.locale
        fmt.timeZone = state.snapshot.timeZone
        fmt.dateFormat = is24Hour ? "H:mm" : "h:mm a"
        return fmt.string(from: date)
    }

    private func formattedCompactTime(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = state.snapshot.locale
        fmt.timeZone = state.snapshot.timeZone
        fmt.dateFormat = is24Hour ? "H:mm" : "h:mm"
        return fmt.string(from: date)
    }

    private func statusTag(_ status: SalahWidgetScheduleState.Status) -> String? {
        switch status {
        case .now: state.snapshot.string("now")
        case .next: state.snapshot.string("next")
        default: nil
        }
    }

    private func rowColor(_ status: SalahWidgetScheduleState.Status) -> Color {
        switch status {
        case .next: colors.accent
        case .now: colors.nowText
        case .past: colors.past
        case .upcoming: colors.text
        }
    }

    private func cellBackground(_ status: SalahWidgetScheduleState.Status) -> Color {
        switch status {
        case .next: colors.bandNext
        case .now: colors.bandNow
        default: colors.cellBg
        }
    }

    private func bandBackground(_ status: SalahWidgetScheduleState.Status, index: Int) -> Color {
        switch status {
        case .next: colors.bandNext
        case .now: colors.bandNow
        default: index.isMultiple(of: 2) ? colors.bandEven : .clear
        }
    }
}

// MARK: - Widget 2: Small Upcoming Salah Only

struct SalahUpcomingWidgetView: View {
    let state: SalahWidgetScheduleState
    var is24Hour: Bool = false

    private var colors: SalahWidgetColors {
        SalahWidgetPalette.colors(for: state.snapshot.widgetTheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(state.snapshot.string("next_salah_label"))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(colors.hijri)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(state.snapshot.cityName.uppercased(with: state.snapshot.locale))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(colors.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                if let activeIqama = state.activeIqama {
                    VStack(spacing: 2) {
                        Text(state.snapshot.slotTitle(activeIqama.slot))
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(colors.nowText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Text(formattedTime(activeIqama.adhanDate))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(colors.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    VStack(spacing: 2) {
                        Text(state.snapshot.slotTitle(state.next.slot))
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(colors.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Text(formattedTime(state.next.date))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(colors.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }

                Spacer(minLength: 6)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle()
                .fill(colors.divider)
                .frame(height: 0.5)

            if let activeIqama = state.activeIqama {
                (Text(state.snapshot.string("iqama_in") + " ").font(.caption.weight(.semibold)) + Text(timerInterval: state.date ... max(activeIqama.iqamaEndDate, state.date), countsDown: true))
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(colors.nowText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(colors.bandNow)
            } else {
                Text(timerInterval: state.date ... max(state.next.date, state.date), countsDown: true)
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(colors.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(colors.bandNext)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func formattedTime(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = state.snapshot.locale
        fmt.timeZone = state.snapshot.timeZone
        fmt.dateFormat = is24Hour ? "H:mm" : "h:mm a"
        return fmt.string(from: date)
    }
}

// MARK: - Widget 3: Small Hijri & Gregorian Date + Big Time

struct SalahDateTimeWidgetView: View {
    let date: Date
    let snapshot: SalahWidgetSnapshot
    var is24Hour: Bool = false

    private var colors: SalahWidgetColors {
        SalahWidgetPalette.colors(for: snapshot.widgetTheme)
    }

    var body: some View {
        let (clockText, amPmText) = formattedClock()
        let hijriLabel = SalahWidgetScheduleState.formattedHijriDate(for: date, snapshot: snapshot)
        let gregorianLabel = formattedGregorian()

        VStack(alignment: .center, spacing: 0) {
            Spacer(minLength: 4)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(clockText)
                    .font(.system(size: 40, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(colors.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !amPmText.isEmpty {
                    Text(amPmText)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(colors.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 4)

            Rectangle()
                .fill(colors.divider)
                .frame(height: 0.5)
                .padding(.bottom, 8)

            Text(hijriLabel)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(colors.hijri)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity)

            Text(gregorianLabel)
                .font(.caption)
                .foregroundStyle(colors.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func formattedClock() -> (String, String) {
        let fmt = DateFormatter()
        fmt.locale = snapshot.locale
        fmt.timeZone = snapshot.timeZone
        fmt.dateFormat = is24Hour ? "HH:mm" : "h:mm"
        let clock = fmt.string(from: date)
        if is24Hour { return (clock, "") }
        let amPmFmt = DateFormatter()
        amPmFmt.locale = snapshot.locale
        amPmFmt.timeZone = snapshot.timeZone
        amPmFmt.dateFormat = "a"
        return (clock, amPmFmt.string(from: date))
    }

    private func formattedGregorian() -> String {
        let fmt = DateFormatter()
        fmt.locale = snapshot.locale
        fmt.timeZone = snapshot.timeZone
        fmt.setLocalizedDateFormatFromTemplate("EEEdMMMyyyy")
        return fmt.string(from: date)
    }
}
