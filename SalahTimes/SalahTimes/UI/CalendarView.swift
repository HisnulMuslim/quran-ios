//
//  CalendarView.swift
//  SalahTimes
//

import SwiftUI

private struct CalendarDayCell: Identifiable {
    let id: String
    let dayOfMonth: Int?
    let hijriDay: Int
    let hijriMonth1Based: Int
    let isToday: Bool
}

struct CalendarView: View {
    @Environment(\.colorScheme) private var colorScheme
    let store: PrayerSettingsStore

    @State private var displayedYear: Int
    @State private var displayedMonth1: Int
    @State private var selectedYear: Int
    @State private var selectedMonth1: Int
    @State private var selectedDay: Int

    init(store: PrayerSettingsStore) {
        self.store = store
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = store.settings.timeZone
        let now = Date()
        let y = cal.component(.year, from: now)
        let m = cal.component(.month, from: now)
        let d = cal.component(.day, from: now)
        _displayedYear = State(initialValue: y)
        _displayedMonth1 = State(initialValue: m)
        _selectedYear = State(initialValue: y)
        _selectedMonth1 = State(initialValue: m)
        _selectedDay = State(initialValue: d)
    }

    private var is24Hour: Bool {
        let fmt = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
        return !fmt.contains("a")
    }

    var body: some View {
        let colors = SalahColors.forScheme(colorScheme)
        let settings = store.settings
        let locale = store.activeLocale
        let tz = settings.timeZone

        let todayCal: Calendar = {
            var c = Calendar(identifier: .gregorian)
            c.timeZone = tz
            return c
        }()
        let now = Date()
        let todayY = todayCal.component(.year, from: now)
        let todayM = todayCal.component(.month, from: now)
        let todayD = todayCal.component(.day, from: now)

        let cells = buildCells(
            year: displayedYear,
            month1Based: displayedMonth1,
            hijriOffset: settings.hijriOffsetDays,
            todayY: todayY,
            todayM: todayM,
            todayD: todayD
        )

        let selectedSchedule = PrayerTimeCalculator.calculateForDate(
            year: selectedYear,
            month1Based: selectedMonth1,
            dayOfMonth: selectedDay,
            latitude: settings.latitude,
            longitude: settings.longitude,
            timeZone: tz,
            method: settings.calcMethod,
            madhab: settings.asrMadhab
        )

        let selectedDate = todayCal.date(
            from: DateComponents(year: selectedYear, month: selectedMonth1, day: selectedDay, hour: 12)
        ) ?? now

        let weekdays = [
            store.localized("weekday_sun"),
            store.localized("weekday_mon"),
            store.localized("weekday_tue"),
            store.localized("weekday_wed"),
            store.localized("weekday_thu"),
            store.localized("weekday_fri"),
            store.localized("weekday_sat")
        ]

        ScrollView {
            VStack(spacing: 12) {
                // Month Navigation Header
                HStack {
                    Button(action: previousMonth) {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(colors.onBackground)
                            .frame(width: 40, height: 40)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(store.localized("cd_previous_month"))

                    Spacer()

                    VStack(spacing: 2) {
                        Text("\(HijriCalendarHelper.gregorianMonthName(displayedMonth1, locale: locale)) \(String(displayedYear))")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(colors.onBackground)
                        Text(HijriCalendarHelper.formatHijriMonthSpan(
                            year: displayedYear,
                            month1Based: displayedMonth1,
                            offsetDays: settings.hijriOffsetDays,
                            locale: locale
                        ))
                        .font(.caption)
                        .foregroundStyle(colors.onSurfaceVariant)
                    }

                    Spacer()

                    Button(action: nextMonth) {
                        Image(systemName: "chevron.right")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(colors.onBackground)
                            .frame(width: 40, height: 40)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(store.localized("cd_next_month"))
                }
                .padding(.horizontal, 4)

                // Weekday Headers
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(Array(weekdays.enumerated()), id: \.offset) { _, name in
                        Text(name)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(colors.onSurfaceVariant)
                            .frame(maxWidth: .infinity)
                    }
                }

                // 7-Column Calendar Grid
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(cells) { cell in
                        if let day = cell.dayOfMonth {
                            let isSelected = selectedYear == displayedYear
                                && selectedMonth1 == displayedMonth1
                                && selectedDay == day
                            let bgColor: Color = isSelected
                                ? colors.primaryContainer
                                : (cell.isToday ? colors.surfaceVariant : Color.clear)
                            let mainColor: Color = (isSelected || cell.isToday)
                                ? colors.primary
                                : colors.onBackground
                            let subText = cell.hijriDay == 1
                                ? HijriCalendarHelper.hijriCalendarCellMonthName(cell.hijriMonth1Based, locale: locale)
                                : "\(cell.hijriDay)"

                            Button {
                                selectedYear = displayedYear
                                selectedMonth1 = displayedMonth1
                                selectedDay = day
                            } label: {
                                VStack(spacing: 1) {
                                    Text("\(day)")
                                        .font(.system(size: 15, weight: (cell.isToday || isSelected) ? .bold : .medium))
                                        .foregroundStyle(mainColor)
                                    Text(subText)
                                        .font(.system(
                                            size: cell.hijriDay == 1 ? 8 : 10,
                                            weight: cell.hijriDay == 1 ? .semibold : .regular
                                        ))
                                        .tracking(cell.hijriDay == 1 ? -0.2 : 0)
                                        .foregroundStyle(cell.hijriDay == 1 ? colors.primary : colors.onSurfaceVariant)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.75)
                                }
                                .frame(maxWidth: .infinity)
                                .aspectRatio(0.95, contentMode: .fit)
                                .padding(.horizontal, 2)
                                .background(bgColor, in: Circle())
                            }
                            .buttonStyle(.plain)
                        } else {
                            Color.clear
                                .aspectRatio(0.95, contentMode: .fit)
                        }
                    }
                }

                // Selected Day Prayer Times Card
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(HijriCalendarHelper.formatGregorianFull(selectedDate, timeZone: tz, locale: locale))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(colors.onSurface)
                        Text(HijriCalendarHelper.formatHijriFull(
                            selectedDate,
                            timeZone: tz,
                            offsetDays: settings.hijriOffsetDays,
                            locale: locale
                        ))
                        .font(.caption)
                        .foregroundStyle(colors.onSurfaceVariant)
                    }

                    Divider().overlay(colors.outlineVariant.opacity(0.6))

                    // 2x3 grid of distinct tiles
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                        ForEach(PrayerSlot.allCases) { slot in
                            HStack {
                                Text(store.localized(slot.localizationKey))
                                    .font(.caption)
                                    .foregroundStyle(colors.onSurfaceVariant)
                                Spacer()
                                Text(PrayerTimeCalculator.formatMinutes(
                                    selectedSchedule.minutes(for: slot),
                                    is24Hour: is24Hour
                                ))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(colors.onSurface)
                                .monospacedDigit()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(colors.surfaceVariant.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
                .padding(16)
                .background(colors.surface, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 4)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(colors.background)
    }

    private func previousMonth() {
        if displayedMonth1 == 1 {
            displayedMonth1 = 12
            displayedYear -= 1
        } else {
            displayedMonth1 -= 1
        }
    }

    private func nextMonth() {
        if displayedMonth1 == 12 {
            displayedMonth1 = 1
            displayedYear += 1
        } else {
            displayedMonth1 += 1
        }
    }

    private func buildCells(
        year: Int,
        month1Based: Int,
        hijriOffset: Int,
        todayY: Int,
        todayM: Int,
        todayD: Int
    ) -> [CalendarDayCell] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let firstDate = cal.date(from: DateComponents(year: year, month: month1Based, day: 1, hour: 12)) ?? Date()
        let leadingBlanks = (cal.component(.weekday, from: firstDate) - 1 + 7) % 7
        let daysInMonth = cal.range(of: .day, in: .month, for: firstDate)?.count ?? 30

        var result: [CalendarDayCell] = []
        for idx in 0 ..< leadingBlanks {
            result.append(CalendarDayCell(id: "blank_pre_\(idx)", dayOfMonth: nil, hijriDay: 0, hijriMonth1Based: 1, isToday: false))
        }
        for day in 1 ... daysInMonth {
            let h = HijriCalendarHelper.gregorianToHijri(
                year: year,
                month1Based: month1Based,
                day: day,
                offsetDays: hijriOffset
            )
            result.append(
                CalendarDayCell(
                    id: "\(year)-\(month1Based)-\(day)",
                    dayOfMonth: day,
                    hijriDay: h.day,
                    hijriMonth1Based: h.month1Based,
                    isToday: year == todayY && month1Based == todayM && day == todayD
                )
            )
        }
        var postIdx = 0
        while result.count % 7 != 0 {
            result.append(CalendarDayCell(id: "blank_post_\(postIdx)", dayOfMonth: nil, hijriDay: 0, hijriMonth1Based: 1, isToday: false))
            postIdx += 1
        }
        return result
    }
}
