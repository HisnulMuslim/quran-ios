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

enum VQWidgetPalette {
    static let top = Color(red: 0x0F / 255, green: 0x3D / 255, blue: 0x33 / 255)
    static let bottom = Color(red: 0x07 / 255, green: 0x22 / 255, blue: 0x1C / 255)
    static let mint = Color(red: 0x6F / 255, green: 0xD3 / 255, blue: 0xB8 / 255)
    static let gold = Color(red: 0xE8 / 255, green: 0xC9 / 255, blue: 0x87 / 255)
    static let card = Color.white.opacity(0.08)
    static let secondary = Color.white.opacity(0.68)

    static var background: LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct VQWidgetView: View {
    let state: VQWidgetState
    let size: VQWidgetSize
    /// In the app's guide the previews are pictures, not links.
    var interactive = true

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
                .foregroundStyle(VQWidgetPalette.secondary)
            countdown.font(.subheadline.weight(.semibold))
            Spacer(minLength: 6)
            focusLine
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(spacing: 12) {
            link(VQWidgetLink.prayers) {
                VStack(alignment: .leading, spacing: 2) {
                    nextPrayerHeader
                    Spacer(minLength: 4)
                    Text(state.next.slot.title).font(.title2.weight(.bold))
                    Text(state.next.date, style: .time).font(.subheadline).foregroundStyle(VQWidgetPalette.secondary)
                    countdown.font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            link(state.link) { focusCard }
                .frame(maxWidth: .infinity)
        }
        .foregroundStyle(.white)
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
                            .foregroundStyle(VQWidgetPalette.secondary)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(state.next.slot.title).font(.title.weight(.bold))
                        Text(state.next.date, style: .time).font(.headline).foregroundStyle(VQWidgetPalette.secondary)
                        Spacer()
                        countdown.font(.title3.weight(.semibold))
                    }
                    prayerRow
                }
            }
            link(state.link) { focusCard }
        }
        .foregroundStyle(.white)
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
                .background(isNext ? VQWidgetPalette.mint.opacity(0.22) : VQWidgetPalette.card, in: RoundedRectangle(cornerRadius: 9))
                .foregroundStyle(isNext ? VQWidgetPalette.mint : .white.opacity(isPast ? 0.5 : 0.9))
            }
        }
    }

    // MARK: Pieces

    private var nextPrayerHeader: some View {
        HStack(spacing: 4) {
            Image(systemName: state.next.slot == .fajr || state.next.slot == .isha ? "moon.stars.fill" : "sun.max.fill")
                .font(.caption2)
                .foregroundStyle(VQWidgetPalette.gold)
            Text(state.cityName.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(VQWidgetPalette.secondary)
                .lineLimit(1)
        }
    }

    private var countdown: some View {
        Text(timerInterval: state.date ... max(state.next.date, state.date), countsDown: true)
            .monospacedDigit()
            .foregroundStyle(VQWidgetPalette.mint)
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
                Text(focusLabel).font(.caption2.weight(.bold)).foregroundStyle(VQWidgetPalette.secondary).lineLimit(1)
            }
            Text(focusTitle).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
            Text(focusDetail).font(.caption).foregroundStyle(VQWidgetPalette.secondary).lineLimit(1)
            if let sub = focusSub {
                Text(sub).font(.caption).foregroundStyle(VQWidgetPalette.secondary).lineLimit(1)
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
                        .foregroundStyle(VQWidgetPalette.bottom)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(VQWidgetPalette.card, in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private var focusStatus: some View {
        switch state.focus {
        case .block(_, let readyAt?):
            HStack(spacing: 3) {
                Text("From")
                Text(readyAt, style: .time)
            }
            .font(.caption2).foregroundStyle(VQWidgetPalette.secondary)
        case .block(_, nil):
            Text("Ready now").font(.caption2.weight(.semibold)).foregroundStyle(VQWidgetPalette.mint)
        case .protection(let morning, _, _):
            Text(morning ? "Until Dhuhr" : "Until Isha").font(.caption2).foregroundStyle(VQWidgetPalette.secondary)
        case .planDone:
            Label("Done", systemImage: "checkmark.circle.fill").font(.caption2.weight(.semibold)).foregroundStyle(VQWidgetPalette.mint)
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
        case .night, .protection: return VQWidgetPalette.gold
        default: return VQWidgetPalette.mint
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
            HStack(spacing: 3) {
                Text("in")
                Text(timerInterval: state.date ... max(state.next.date, state.date), countsDown: true).monospacedDigit()
            }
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
