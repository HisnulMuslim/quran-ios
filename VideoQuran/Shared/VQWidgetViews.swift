//
//  VQWidgetViews.swift
//  VideoQuran + VideoQuranWidgets
//
//  Widget layouts, used by the widget extension and by the in-app "Add widget" guide (live
//  previews). No configuration screen: everything follows the app (city, plan, Before Sleep).
//

import SwiftUI

enum VQWidgetSize {
    case small, medium, large, circular, rectangular, inline
}

/// The widgets' colour theme, picked on the Widgets page. Same six as SalahTimes (SalahWidgetTheme,
/// same raw values); Deep Emerald is Video Quran's original look and the default.
enum VQWidgetTheme: String, CaseIterable, Identifiable {
    case charcoal
    case charcoalGold = "charcoal_gold"
    case frostedGlass = "frosted_glass"
    case midnightGold = "midnight_gold"
    case emerald
    case light

    var id: String { rawValue }

    var title: String {
        switch self {
        case .charcoal: "Charcoal Mint"
        case .charcoalGold: "Charcoal Gold"
        case .frostedGlass: "Dark Indigo"
        case .midnightGold: "Midnight Blue"
        case .emerald: "Deep Emerald"
        case .light: "Light"
        }
    }

    private static let key = "vq.widget.theme"

    /// Stored in the App Group so the widget extension reads the same choice.
    static var saved: VQWidgetTheme {
        get { VQWidgetShared.defaults?.string(forKey: key).flatMap(VQWidgetTheme.init(rawValue:)) ?? .emerald }
        set { VQWidgetShared.defaults?.set(newValue.rawValue, forKey: key) }
    }
}

/// Colours for one theme. Views read it from the environment (`\.vqWidgetPalette`): the widget
/// extension sets the saved theme, the Widgets page sets the one being previewed.
struct VQWidgetPalette {
    let top: Color
    let bottom: Color
    /// Accent: the next prayer, countdowns, Read buttons.
    let mint: Color
    /// Hijri date, Now, Before Sleep and Morning & Evening.
    let gold: Color
    let text: Color
    let secondary: Color
    let past: Color
    let card: Color
    let rowEven: Color
    let divider: Color
    /// Text on an accent-filled button.
    let onAccent: Color
    let border: Color?
    let isLight: Bool
    var gradientStart: UnitPoint = .topLeading
    var gradientEnd: UnitPoint = .bottomTrailing

    var upcoming: Color { text.opacity(0.9) }

    var background: LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: gradientStart, endPoint: gradientEnd)
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let emerald = VQWidgetPalette(theme: .emerald)

    init(
        top: Color, bottom: Color, mint: Color, gold: Color, text: Color, secondary: Color, past: Color, card: Color,
        rowEven: Color, divider: Color, onAccent: Color, border: Color?, isLight: Bool,
        gradientStart: UnitPoint = .topLeading, gradientEnd: UnitPoint = .bottomTrailing
    ) {
        self.top = top; self.bottom = bottom; self.mint = mint; self.gold = gold; self.text = text
        self.secondary = secondary; self.past = past; self.card = card; self.rowEven = rowEven
        self.divider = divider; self.onAccent = onAccent; self.border = border; self.isLight = isLight
        self.gradientStart = gradientStart; self.gradientEnd = gradientEnd
    }

    init(theme: VQWidgetTheme) {
        let gold = Self.rgb(0xE8C987)
        switch theme {
        case .charcoal, .charcoalGold:
            self.init(
                top: Self.rgb(0x1C1C1F), bottom: Self.rgb(0x141416),
                mint: theme == .charcoal ? Self.rgb(0x6FD3B8) : gold, gold: gold,
                text: Self.rgb(0xECEEF2), secondary: Self.rgb(0xA6AAB6), past: Self.rgb(0xA6AAB6).opacity(0.7),
                card: .white.opacity(0.07), rowEven: Self.rgb(0x25262B).opacity(0.45), divider: Self.rgb(0x383A44),
                onAccent: Self.rgb(0x141416), border: Self.rgb(0x2A2B32), isLight: false,
                gradientStart: .top, gradientEnd: .bottom
            )
        case .frostedGlass:
            self.init(
                top: Self.rgb(0x181B24), bottom: Self.rgb(0x101218), mint: Self.rgb(0x7D8CE0), gold: gold,
                text: .white, secondary: .white.opacity(0.72), past: .white.opacity(0.48),
                card: .white.opacity(0.08), rowEven: .white.opacity(0.05), divider: .white.opacity(0.12),
                onAccent: Self.rgb(0x101218), border: Self.rgb(0x2B2F3E), isLight: false,
                gradientStart: .top, gradientEnd: .bottom
            )
        case .midnightGold:
            self.init(
                top: Self.rgb(0x0D1628), bottom: Self.rgb(0x16233B), mint: Self.rgb(0x7CC4FA), gold: gold,
                text: .white, secondary: .white.opacity(0.68), past: .white.opacity(0.45),
                card: .white.opacity(0.08), rowEven: .white.opacity(0.04), divider: .white.opacity(0.10),
                onAccent: Self.rgb(0x0D1628), border: nil, isLight: false
            )
        case .emerald:
            self.init(
                top: Self.rgb(0x0F3D33), bottom: Self.rgb(0x07221C), mint: Self.rgb(0x6FD3B8), gold: gold,
                text: .white, secondary: .white.opacity(0.68), past: .white.opacity(0.5),
                card: .white.opacity(0.08), rowEven: .white.opacity(0.05), divider: .white.opacity(0.10),
                onAccent: Self.rgb(0x07221C), border: nil, isLight: false
            )
        case .light:
            self.init(
                top: .white, bottom: Self.rgb(0xEEF1F8), mint: Self.rgb(0x4758B8), gold: Self.rgb(0x9A6B1E),
                text: Self.rgb(0x181A20), secondary: Self.rgb(0x5A5F70), past: Self.rgb(0x8F95A6),
                card: Self.rgb(0x181A20).opacity(0.05), rowEven: Self.rgb(0x181A20).opacity(0.04),
                divider: Self.rgb(0x181A20).opacity(0.09), onAccent: .white,
                border: Self.rgb(0x181A20).opacity(0.10), isLight: true
            )
        }
    }
}

private struct VQWidgetPaletteKey: EnvironmentKey {
    static let defaultValue = VQWidgetPalette.emerald
}

extension EnvironmentValues {
    var vqWidgetPalette: VQWidgetPalette {
        get { self[VQWidgetPaletteKey.self] }
        set { self[VQWidgetPaletteKey.self] = newValue }
    }
}

struct VQWidgetView: View {
    let state: VQWidgetState
    let size: VQWidgetSize
    /// In the app's guide the previews are pictures, not links.
    var interactive = true
    @Environment(\.vqWidgetPalette) private var palette

    var body: some View {
        switch size {
        case .small: small
        case .medium: medium
        case .large: large
        case .circular: circular
        case .rectangular: rectangular
        case .inline: inline
        }
    }

    // MARK: Home Screen

    private var small: some View {
        VStack(alignment: .leading, spacing: 2) {
            nextPrayerHeader
            Spacer(minLength: 4)
            Text(state.next.slot.title)
                .font(.title2.weight(.bold))
            Text(state.next.date, style: .time)
                .font(.subheadline)
                .foregroundStyle(palette.secondary)
            countdown.font(.subheadline.weight(.semibold))
            Spacer(minLength: 6)
            focusLine
        }
        .foregroundStyle(palette.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(spacing: 12) {
            link(VQWidgetLink.prayers) {
                VStack(alignment: .leading, spacing: 2) {
                    nextPrayerHeader
                    Spacer(minLength: 4)
                    Text(state.next.slot.title).font(.title2.weight(.bold))
                    Text(state.next.date, style: .time).font(.subheadline).foregroundStyle(palette.secondary)
                    countdown.font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            link(state.link) { focusCard }
                .frame(maxWidth: .infinity)
        }
        .foregroundStyle(palette.text)
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            link(VQWidgetLink.prayers) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        nextPrayerHeader
                        Spacer()
                        Text(state.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                            .font(.caption)
                            .foregroundStyle(palette.secondary)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(state.next.slot.title).font(.title.weight(.bold))
                        Text(state.next.date, style: .time).font(.headline).foregroundStyle(palette.secondary)
                        Spacer()
                        countdown.font(.title3.weight(.semibold))
                    }
                    prayerRow
                }
            }
            link(state.link) { focusCard }
        }
        .foregroundStyle(palette.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var prayerRow: some View {
        HStack(spacing: 4) {
            ForEach(state.times) { time in
                let isNext = time.slot == state.next.slot && Calendar.current.isDate(time.date, inSameDayAs: state.next.date)
                let isPast = time.date <= state.date
                VStack(spacing: 2) {
                    Text(time.slot.title).font(.caption2.weight(.semibold))
                    Text(time.date, style: .time).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(isNext ? palette.mint.opacity(0.22) : palette.card, in: RoundedRectangle(cornerRadius: 9))
                .foregroundStyle(isNext ? palette.mint : (isPast ? palette.past : palette.upcoming))
            }
        }
    }

    // MARK: Pieces

    private var nextPrayerHeader: some View {
        HStack(spacing: 4) {
            Image(systemName: state.next.slot == .fajr || state.next.slot == .isha ? "moon.stars.fill" : "sun.max.fill")
                .font(.caption2)
                .foregroundStyle(palette.gold)
            Text(state.cityName.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(palette.secondary)
                .lineLimit(1)
        }
    }

    private var countdown: some View {
        Text(timerInterval: state.date ... max(state.next.date, state.date), countsDown: true)
            .monospacedDigit()
            .foregroundStyle(palette.mint)
    }

    private var focusLine: some View {
        HStack(spacing: 4) {
            Image(systemName: focusIcon).font(.caption2).foregroundStyle(focusTint)
            Text(focusShort).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    private var focusCard: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: focusIcon).font(.caption2).foregroundStyle(focusTint)
                Text(focusLabel).font(.caption2.weight(.bold)).foregroundStyle(palette.secondary).lineLimit(1)
            }
            Text(focusTitle).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
            Text(focusDetail).font(.caption).foregroundStyle(palette.secondary).lineLimit(1)
            if let sub = focusSub {
                Text(sub).font(.caption).foregroundStyle(palette.secondary).lineLimit(1)
            }
            Spacer(minLength: 2)
            HStack {
                focusStatus
                Spacer(minLength: 4)
                if let action = focusAction {
                    Text(action)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(focusTint, in: Capsule())
                        .foregroundStyle(palette.onAccent)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private var focusStatus: some View {
        switch state.focus {
        case .block(_, let readyAt?):
            HStack(spacing: 3) {
                Text("From")
                Text(readyAt, style: .time)
            }
            .font(.caption2).foregroundStyle(palette.secondary)
        case .block(_, nil):
            Text("Ready now").font(.caption2.weight(.semibold)).foregroundStyle(palette.mint)
        case .protection(let morning, _, _):
            Text(morning ? "Until Dhuhr" : "Until Isha").font(.caption2).foregroundStyle(palette.secondary)
        case .planDone:
            Label("Done", systemImage: "checkmark.circle.fill").font(.caption2.weight(.semibold)).foregroundStyle(palette.mint)
        default:
            EmptyView()
        }
    }

    private var focusIcon: String {
        switch state.focus {
        case .night: "moon.stars.fill"
        case .protection(let morning, _, _): morning ? "sunrise.fill" : "sunset.fill"
        case .block, .planContinue, .startPlan: "book.fill"
        case .planDone: "checkmark.seal.fill"
        case .continueReading: "bookmark.fill"
        }
    }

    private var focusTint: Color {
        switch state.focus {
        case .night, .protection: return palette.gold
        default: return palette.mint
        }
    }

    private var focusLabel: String {
        switch state.focus {
        case .night: "BEFORE SLEEP"
        case .protection(let morning, _, _): morning ? "MORNING" : "EVENING"
        case .block, .planDone, .planContinue: "READING PLAN"
        case .continueReading: "CONTINUE"
        case .startPlan: "READING PLAN"
        }
    }

    private var focusTitle: String {
        switch state.focus {
        case .night: "Recite before you sleep"
        case .protection(let morning, _, _): morning ? "Morning Protection" : "Evening Protection"
        case .block(let block, _): block.title
        case .planDone: "Today's reading done"
        case .planContinue: "Continue your plan"
        case .continueReading(let last): last.surahName
        case .startPlan: "Read daily"
        }
    }

    private var focusDetail: String {
        switch state.focus {
        case .night(let count, let minutes):
            count == 1 ? "1 recitation · ~\(minutes) min" : "\(count) recitations · ~\(minutes) min"
        case .protection(_, let summary, _): summary
        case .block(let block, _): block.pagesLabel
        case .planDone(let pages): "\(pages) pages today · MashaAllah"
        case .planContinue(let page): "Page \(page) of 604"
        case .continueReading(let last): "Page \(last.page)"
        case .startPlan: "Start a reading plan after each Salah"
        }
    }

    /// Second detail line: the surah for a block, the Juz' otherwise.
    private var focusSub: String? {
        switch state.focus {
        case .block(let block, _): block.surahSpan.isEmpty ? nil : block.surahSpan
        case .planContinue, .planDone: state.juz.map { "Juz' \($0)" }
        case .protection(_, _, let minutes): "~\(minutes) min"
        default: nil
        }
    }

    private var focusShort: String {
        switch state.focus {
        case .night: "Before Sleep"
        case .protection(let morning, _, _): morning ? "Morning Protection" : "Evening Protection"
        case .block(let block, _): "\(block.prayer?.title ?? "Today") · \(block.shortPages)"
        case .planDone: "Reading done today"
        case .planContinue(let page): "Plan · p. \(page)"
        case .continueReading(let last): "\(last.surahName) · p. \(last.page)"
        case .startPlan: "Start a reading plan"
        }
    }

    private var focusAction: String? {
        switch state.focus {
        case .night, .protection: "Recite"
        case .block, .planContinue, .continueReading: "Read"
        case .planDone: nil
        case .startPlan: "Start"
        }
    }

    // MARK: Lock Screen

    private var circular: some View {
        ProgressView(timerInterval: state.previous ... max(state.next.date, state.previous.addingTimeInterval(1)), countsDown: true) {
            EmptyView()
        } currentValueLabel: {
            VStack(spacing: 0) {
                Text(state.next.slot.title.prefix(4)).font(.system(size: 11, weight: .semibold))
                Text(state.next.date, format: .dateTime.hour(.conversationalDefaultDigits(amPM: .omitted)).minute())
                    .font(.system(size: 11))
                    .minimumScaleFactor(0.7)
            }
        }
        .progressViewStyle(.circular)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Image(systemName: "moon.stars.fill").font(.caption2)
                Text(state.next.slot.title).font(.headline)
                Text(state.next.date, style: .time).font(.headline)
            }
            Text(timerInterval: state.date ... max(state.next.date, state.date), countsDown: true)
                .monospacedDigit()
                .font(.caption)
            Text(focusShort).font(.caption).lineLimit(1).opacity(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inline: some View {
        Label {
            Text("\(state.next.slot.title) \(state.next.date.formatted(date: .omitted, time: .shortened))")
        } icon: {
            Image(systemName: "moon.stars.fill")
        }
    }

    @ViewBuilder
    private func link(_ url: URL, @ViewBuilder content: () -> some View) -> some View {
        if interactive {
            Link(destination: url, label: content)
        } else {
            content()
        }
    }
}
