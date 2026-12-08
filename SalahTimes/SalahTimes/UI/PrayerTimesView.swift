//
//  PrayerTimesView.swift
//  SalahTimes
//

import SwiftUI

struct PrayerTimesView: View {
    @Environment(\.colorScheme) private var colorScheme
    let store: PrayerSettingsStore
    let onLocationClick: () -> Void

    private var is24Hour: Bool {
        let fmt = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
        return !fmt.contains("a")
    }

    var body: some View {
        let colors = SalahColors.forTheme(store.settings.widgetTheme)
        let settings = store.settings
        let tz = settings.timeZone
        let locale = store.activeLocale

        TimelineView(.periodic(from: .now, by: 15)) { context in
            let now = context.date
            let vm = computeState(
                now: now,
                settings: settings,
                tz: tz,
                locale: locale
            )

            GeometryReader { proxy in
                let minRowHeight: CGFloat = 56
                let footerHeight: CGFloat = 34
                let minFitHeight: CGFloat = 140 + minRowHeight * CGFloat(vm.rows.count) + footerHeight
                let fitsViewport = proxy.size.height >= minFitHeight
                let extraHeight = max(0, proxy.size.height - minFitHeight)
                let heroVPadding = min(max(10 + extraHeight * 0.05, 10), 24)
                let nextAtText = store.localizedFormat(
                    "next_prayer_at",
                    store.localized(vm.nextRow.slot.localizationKey),
                    PrayerTimeCalculator.formatMinutes(vm.nextRow.minutesOfDay, is24Hour: is24Hour)
                )
                let bannerText = vm.activeIqamaSlot.flatMap { slot in
                    vm.activeIqamaRemainingMins.map { mins in
                        store.localizedFormat(
                            "iqama_in_fmt",
                            store.localized(slot.localizationKey),
                            formatCountdown(mins)
                        )
                    }
                } ?? (vm.nextIsTomorrow ? store.localizedFormat("widget_tomorrow_fmt", nextAtText) : nextAtText)

                if fitsViewport {
                    VStack(spacing: 0) {
                        HeroBannerView(
                            gregorianDate: vm.gregorianLabel,
                            hijriDate: vm.hijriLabel,
                            nextPrayerBanner: bannerText,
                            isIqamaActive: vm.activeIqamaSlot != nil,
                            cityName: settings.cityName,
                            colors: colors,
                            verticalPadding: heroVPadding,
                            onLocationClick: onLocationClick
                        )

                        GeometryReader { rowsProxy in
                            let rowHeight = max(
                                minRowHeight,
                                (rowsProxy.size.height - CGFloat(max(0, vm.rows.count - 1))) / CGFloat(max(1, vm.rows.count))
                            )
                            let badgeSize = min(max(rowHeight - 18, 46), 54)

                            VStack(spacing: 0) {
                                ForEach(Array(vm.rows.enumerated()), id: \.element.id) { index, row in
                                    let isNowIqama = vm.activeIqamaSlot == row.slot
                                    let isPast = !row.isNext && !isNowIqama &&
                                        vm.nowMinutes >= vm.shownSchedule.minutes(for: row.slot) + settings.iqamaMinutes(for: row.slot)
                                    let badgeLabel = (isNowIqama ? vm.activeIqamaRemainingMins : nil)
                                        .map { store.localizedFormat("iqama_badge_fmt", $0) }
                                        ?? formatCountdown(row.minutesUntil)

                                    PrayerTimeRowView(
                                        row: row,
                                        isNowIqama: isNowIqama,
                                        isPast: isPast,
                                        prayerTitle: store.localized(row.slot.localizationKey),
                                        formattedTime: PrayerTimeCalculator.formatMinutes(row.minutesOfDay, is24Hour: is24Hour),
                                        countdownLabel: badgeLabel,
                                        isAlertEnabled: settings.isPrayerAlertEnabled(for: row.slot),
                                        colors: colors,
                                        badgeSize: badgeSize,
                                        fillsHeight: true,
                                        onToggleAlert: row.slot.isObligatory ? {
                                            store.togglePrayerMute(row.slot)
                                            PrayerNotificationScheduler.rescheduleAll(store: store)
                                        } : nil
                                    )

                                    if index < vm.rows.count - 1 {
                                        Divider()
                                            .overlay(colors.outlineVariant.opacity(0.5))
                                            .padding(.horizontal, 20)
                                    }
                                }
                            }
                            .frame(width: rowsProxy.size.width, height: rowsProxy.size.height)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        LastThirdFooterView(
                            title: store.localized("last_third_label"),
                            formattedTime: vm.lastThirdFormatted,
                            colors: colors
                        )
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            HeroBannerView(
                                gregorianDate: vm.gregorianLabel,
                                hijriDate: vm.hijriLabel,
                                nextPrayerBanner: bannerText,
                                isIqamaActive: vm.activeIqamaSlot != nil,
                                cityName: settings.cityName,
                                colors: colors,
                                verticalPadding: 12,
                                onLocationClick: onLocationClick
                            )

                            Spacer().frame(height: 4)

                            ForEach(Array(vm.rows.enumerated()), id: \.element.id) { index, row in
                                let isNowIqama = vm.activeIqamaSlot == row.slot
                                let isPast = !row.isNext && !isNowIqama &&
                                    vm.nowMinutes >= vm.shownSchedule.minutes(for: row.slot) + settings.iqamaMinutes(for: row.slot)
                                let badgeLabel = (isNowIqama ? vm.activeIqamaRemainingMins : nil)
                                    .map { store.localizedFormat("iqama_badge_fmt", $0) }
                                    ?? formatCountdown(row.minutesUntil)

                                PrayerTimeRowView(
                                    row: row,
                                    isNowIqama: isNowIqama,
                                    isPast: isPast,
                                    prayerTitle: store.localized(row.slot.localizationKey),
                                    formattedTime: PrayerTimeCalculator.formatMinutes(row.minutesOfDay, is24Hour: is24Hour),
                                    countdownLabel: badgeLabel,
                                    isAlertEnabled: settings.isPrayerAlertEnabled(for: row.slot),
                                    colors: colors,
                                    badgeSize: 50,
                                    fillsHeight: false,
                                    onToggleAlert: row.slot.isObligatory ? {
                                        store.togglePrayerMute(row.slot)
                                        PrayerNotificationScheduler.rescheduleAll(store: store)
                                    } : nil
                                )
                                .frame(minHeight: 62)

                                if index < vm.rows.count - 1 {
                                    Divider()
                                        .overlay(colors.outlineVariant.opacity(0.5))
                                        .padding(.horizontal, 20)
                                }
                            }

                            LastThirdFooterView(
                                title: store.localized("last_third_label"),
                                formattedTime: vm.lastThirdFormatted,
                                colors: colors
                            )
                            Spacer().frame(height: 8)
                        }
                    }
                }
            }
            .background(colors.background)
        }
    }

    private struct ScreenViewModel {
        let rows: [PrayerRowCountdown]
        let nextRow: PrayerRowCountdown
        let gregorianLabel: String
        let hijriLabel: String
        let shownSchedule: DailyPrayerSchedule
        let nowMinutes: Int
        /// The next prayer is tomorrow's Fajr (after Isha). The list itself stays on today until midnight.
        let nextIsTomorrow: Bool
        let activeIqamaSlot: PrayerSlot?
        let activeIqamaRemainingMins: Int?
        let lastThirdFormatted: String
    }

    private func computeState(
        now: Date,
        settings: PrayerSettings,
        tz: TimeZone,
        locale: Locale
    ) -> ScreenViewModel {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let todayComps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let tomorrowDate = cal.date(byAdding: .day, value: 1, to: now) ?? now
        let tomorrowComps = cal.dateComponents([.year, .month, .day], from: tomorrowDate)
        let yesterdayDate = cal.date(byAdding: .day, value: -1, to: now) ?? now
        let yesterdayComps = cal.dateComponents([.year, .month, .day], from: yesterdayDate)

        let todaySchedule = PrayerTimeCalculator.calculateForDate(
            year: todayComps.year ?? 2026,
            month1Based: todayComps.month ?? 1,
            dayOfMonth: todayComps.day ?? 1,
            latitude: settings.latitude,
            longitude: settings.longitude,
            timeZone: tz,
            method: settings.calcMethod,
            madhab: settings.asrMadhab
        )
        let tomorrowSchedule = PrayerTimeCalculator.calculateForDate(
            year: tomorrowComps.year ?? 2026,
            month1Based: tomorrowComps.month ?? 1,
            dayOfMonth: tomorrowComps.day ?? 1,
            latitude: settings.latitude,
            longitude: settings.longitude,
            timeZone: tz,
            method: settings.calcMethod,
            madhab: settings.asrMadhab
        )
        let yesterdaySchedule = PrayerTimeCalculator.calculateForDate(
            year: yesterdayComps.year ?? 2026,
            month1Based: yesterdayComps.month ?? 1,
            dayOfMonth: yesterdayComps.day ?? 1,
            latitude: settings.latitude,
            longitude: settings.longitude,
            timeZone: tz,
            method: settings.calcMethod,
            madhab: settings.asrMadhab
        )

        let nowMin = (todayComps.hour ?? 0) * 60 + (todayComps.minute ?? 0)
        // Today's times stay on screen until midnight (Isha's time runs to about then); only the
        // next prayer and its countdown look ahead to tomorrow's Fajr. Same rule as Video Quran.
        let shownSchedule = todaySchedule

        let activeIqamaSlot = PrayerSlot.obligatorySlots.last { slot in
            let start = todaySchedule.minutes(for: slot)
            let end = start + settings.iqamaMinutes(for: slot)
            return nowMin >= start && nowMin < end
        }
        let activeIqamaRemainingMins = activeIqamaSlot.map { slot in
            max(1, todaySchedule.minutes(for: slot) + settings.iqamaMinutes(for: slot) - nowMin)
        }

        let nextIsTomorrow = nowMin >= todaySchedule.minutes(for: .isha)
        let rows: [PrayerRowCountdown] = PrayerTimeCalculator.buildRowCountdowns(
            today: todaySchedule,
            tomorrow: tomorrowSchedule,
            nowMinutesOfDay: nowMin
        ).map { row in
            // After Isha the next row is tomorrow's Fajr: show its time, not today's.
            guard row.isNext, todaySchedule.minutes(for: row.slot) <= nowMin else { return row }
            return PrayerRowCountdown(
                slot: row.slot,
                minutesOfDay: tomorrowSchedule.minutes(for: row.slot),
                minutesUntil: row.minutesUntil,
                isNext: true
            )
        }
        let nextRow = rows.first(where: \.isNext) ?? rows[0]

        let isAfterMaghrib = nowMin >= todaySchedule.maghribMinutes
        let effectiveHijriOffset = settings.hijriOffsetDays + ((settings.hijriStartsAtMaghrib && isAfterMaghrib) ? 1 : 0)
        let gregorianLabel = HijriCalendarHelper.formatGregorianFull(now, timeZone: tz, locale: locale)
        let hijriLabel = HijriCalendarHelper.formatHijriFull(
            now,
            timeZone: tz,
            offsetDays: effectiveHijriOffset,
            locale: locale
        )

        let (nightStartMin, nightEndMin) = nowMin < todaySchedule.fajrMinutes
            ? (yesterdaySchedule.maghribMinutes, todaySchedule.fajrMinutes + 1440)
            : (todaySchedule.maghribMinutes, tomorrowSchedule.fajrMinutes + 1440)
        let lastThirdMin = (nightEndMin - (nightEndMin - nightStartMin) / 3) % 1440
        let lastThirdFormatted = PrayerTimeCalculator.formatMinutes(lastThirdMin, is24Hour: is24Hour)

        return ScreenViewModel(
            rows: rows,
            nextRow: nextRow,
            gregorianLabel: gregorianLabel,
            hijriLabel: hijriLabel,
            shownSchedule: shownSchedule,
            nowMinutes: nowMin,
            nextIsTomorrow: nextIsTomorrow,
            activeIqamaSlot: activeIqamaSlot,
            activeIqamaRemainingMins: activeIqamaRemainingMins,
            lastThirdFormatted: lastThirdFormatted
        )
    }

    private func formatCountdown(_ minutesUntil: Int) -> String {
        if minutesUntil <= 0 { return store.localized("countdown_now") }
        let hours = minutesUntil / 60
        let mins = minutesUntil % 60
        if hours > 0 {
            return store.localizedFormat("countdown_hours_minutes", hours, mins)
        }
        return store.localizedFormat("countdown_minutes_only", mins)
    }
}

private struct LastThirdFooterView: View {
    let title: String
    let formattedTime: String
    let colors: SalahColors

    var body: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(colors.outlineVariant.opacity(0.5))
                .padding(.horizontal, 20)
            HStack {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(colors.secondary)
                Spacer()
                Text(formattedTime)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(colors.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
    }
}

private struct HeroBannerView: View {
    let gregorianDate: String
    let hijriDate: String
    let nextPrayerBanner: String
    let isIqamaActive: Bool
    let cityName: String
    let colors: SalahColors
    let verticalPadding: CGFloat
    let onLocationClick: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            Text(gregorianDate)
                .font(.subheadline)
                .foregroundStyle(colors.onSurfaceVariant)

            Text(hijriDate)
                .font(.headline.weight(.medium))
                .foregroundStyle(colors.onBackground)
                .multilineTextAlignment(.center)

            Spacer().frame(height: 2)

            Text(nextPrayerBanner)
                .font(.title3.weight(.semibold))
                .foregroundStyle(isIqamaActive ? colors.secondary : colors.primary)
                .multilineTextAlignment(.center)

            Spacer().frame(height: 4)

            Button(action: onLocationClick) {
                HStack(spacing: 4) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(colors.onSurfaceVariant)
                    Text(cityName)
                        .font(.subheadline)
                        .foregroundStyle(colors.onSurface)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(colors.surfaceVariant.opacity(0.75), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, verticalPadding)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                LinearGradient(
                    colors: [colors.surfaceVariant.opacity(0.55), colors.background],
                    startPoint: .top,
                    endPoint: .bottom
                )

                Canvas { ctx, size in
                    let cx = size.width / 2
                    let cy = size.height / 2
                    let radius = min(size.width, size.height) * 0.42

                    let moonRect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
                    ctx.fill(Path(ellipseIn: moonRect), with: .color(colors.onSurface.opacity(0.09)))

                    let cutR = radius * 0.84
                    let cutCx = cx + radius * 0.34
                    let cutCy = cy - radius * 0.14
                    let cutRect = CGRect(x: cutCx - cutR, y: cutCy - cutR, width: cutR * 2, height: cutR * 2)
                    ctx.fill(Path(ellipseIn: cutRect), with: .color(colors.background.opacity(0.72)))

                    let step: CGFloat = 36
                    var x: CGFloat = 0
                    while x < size.width {
                        var line = Path()
                        line.move(to: CGPoint(x: x, y: 0))
                        line.addLine(to: CGPoint(x: x + size.height * 0.35, y: size.height))
                        ctx.stroke(line, with: .color(colors.onSurface.opacity(0.06)), lineWidth: 1)
                        x += step
                    }
                }
            }
        }
    }
}

private struct PrayerTimeRowView: View {
    let row: PrayerRowCountdown
    let isNowIqama: Bool
    let isPast: Bool
    let prayerTitle: String
    let formattedTime: String
    let countdownLabel: String
    let isAlertEnabled: Bool
    let colors: SalahColors
    let badgeSize: CGFloat
    let fillsHeight: Bool
    let onToggleAlert: (() -> Void)?

    var body: some View {
        let highlightBg = isNowIqama
            ? colors.secondary.opacity(0.14)
            : (row.isNext ? colors.primaryContainer.opacity(0.28) : Color.clear)
        let textColor = isNowIqama
            ? colors.secondary
            : (row.isNext ? colors.primary : (isPast ? colors.onBackground.opacity(0.52) : colors.onBackground))
        let badgeBorder = isNowIqama
            ? colors.secondary
            : (row.isNext ? colors.primary : colors.onSurfaceVariant.opacity(0.45))

        HStack(spacing: 12) {
            PrayerSlotIconView(
                slot: row.slot,
                tint: isNowIqama
                    ? colors.secondary
                    : (row.isNext ? colors.primary : (isPast ? colors.onSurfaceVariant.opacity(0.52) : colors.onSurfaceVariant))
            )
            .frame(width: 28, height: 28)

            Text(prayerTitle)
                .font(.body.weight((row.isNext || isNowIqama) ? .semibold : .regular))
                .foregroundStyle(textColor)
                .lineLimit(1)

            Spacer()

            if let onToggleAlert {
                Button(action: onToggleAlert) {
                    Image(systemName: isAlertEnabled ? "bell.fill" : "bell.slash")
                        .font(.system(size: 14))
                        .foregroundStyle(
                            isAlertEnabled
                                ? colors.onSurfaceVariant.opacity(0.85)
                                : colors.onSurfaceVariant.opacity(0.35)
                        )
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }

            Text(formattedTime)
                .font(.body.weight((row.isNext || isNowIqama) ? .semibold : .regular))
                .foregroundStyle(textColor)
                .monospacedDigit()
                .lineLimit(1)

            ZStack {
                Circle()
                    .fill(
                        isNowIqama
                            ? colors.secondary.opacity(0.18)
                            : (row.isNext ? colors.primaryContainer.opacity(0.55) : Color.clear)
                    )
                Circle()
                    .stroke(badgeBorder, lineWidth: 1.5)
                Text(countdownLabel)
                    .font(.system(size: 10, weight: (row.isNext || isNowIqama) ? .semibold : .medium))
                    .foregroundStyle(
                        isNowIqama
                            ? colors.secondary
                            : (row.isNext ? colors.primary : (isPast ? colors.onSurfaceVariant.opacity(0.52) : colors.onSurfaceVariant))
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .padding(.horizontal, 4)
            }
            .frame(width: badgeSize, height: badgeSize)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil)
        .background(highlightBg)
    }
}

struct PrayerSlotIconView: View {
    let slot: PrayerSlot
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let cx = w / 2
            let cy = h / 2
            let lineWidth = w * 0.065
            let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)

            switch slot {
            case .fajr:
                let specs: [(CGFloat, CGFloat)] = [(0.32, 0.70), (0.48, 0.85), (0.64, 0.50)]
                for (yf, wf) in specs {
                    let half = w * wf / 2
                    var p = Path()
                    p.move(to: CGPoint(x: cx - half, y: h * yf))
                    p.addLine(to: CGPoint(x: cx + half, y: h * yf))
                    ctx.stroke(p, with: .color(tint), style: style)
                }
            case .sunrise:
                var horizon = Path()
                horizon.move(to: CGPoint(x: w * 0.14, y: h * 0.68))
                horizon.addLine(to: CGPoint(x: w * 0.86, y: h * 0.68))
                ctx.stroke(horizon, with: .color(tint), style: style)

                var arc = Path()
                arc.addArc(
                    center: CGPoint(x: cx, y: h * 0.68),
                    radius: w * 0.24,
                    startAngle: .degrees(180),
                    endAngle: .degrees(360),
                    clockwise: false
                )
                ctx.stroke(arc, with: .color(tint), style: style)

                var ray = Path()
                ray.move(to: CGPoint(x: cx, y: h * 0.18))
                ray.addLine(to: CGPoint(x: cx, y: h * 0.30))
                ctx.stroke(ray, with: .color(tint), style: style)
            case .dhuhr:
                let r = w * 0.20
                ctx.stroke(
                    Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                    with: .color(tint),
                    style: style
                )
                for i in 0 ..< 8 {
                    let rad = Double(i) * .pi / 4.0
                    let inner = r * 1.45
                    let outer = w * 0.44
                    var ray = Path()
                    ray.move(to: CGPoint(x: cx + cos(rad) * inner, y: cy + sin(rad) * inner))
                    ray.addLine(to: CGPoint(x: cx + cos(rad) * outer, y: cy + sin(rad) * outer))
                    ctx.stroke(ray, with: .color(tint), style: style)
                }
            case .asr:
                let r = w * 0.19
                let sunCenter = CGPoint(x: cx - w * 0.04, y: cy - h * 0.04)
                ctx.stroke(
                    Path(ellipseIn: CGRect(x: sunCenter.x - r, y: sunCenter.y - r, width: r * 2, height: r * 2)),
                    with: .color(tint),
                    style: style
                )
                var ray = Path()
                ray.move(to: CGPoint(x: w * 0.24, y: h * 0.80))
                ray.addLine(to: CGPoint(x: w * 0.80, y: h * 0.24))
                ctx.stroke(ray, with: .color(tint), style: style)
            case .maghrib:
                var horizon = Path()
                horizon.move(to: CGPoint(x: w * 0.14, y: h * 0.58))
                horizon.addLine(to: CGPoint(x: w * 0.86, y: h * 0.58))
                ctx.stroke(horizon, with: .color(tint), style: style)

                var arc = Path()
                arc.addArc(
                    center: CGPoint(x: cx, y: h * 0.58),
                    radius: w * 0.22,
                    startAngle: .degrees(180),
                    endAngle: .degrees(360),
                    clockwise: false
                )
                ctx.stroke(arc, with: .color(tint), style: style)

                var sub = Path()
                sub.move(to: CGPoint(x: w * 0.26, y: h * 0.74))
                sub.addLine(to: CGPoint(x: w * 0.74, y: h * 0.74))
                ctx.stroke(sub, with: .color(tint), style: style)
            case .isha:
                var moon = Path()
                moon.move(to: CGPoint(x: cx + w * 0.12, y: h * 0.18))
                moon.addCurve(
                    to: CGPoint(x: cx + w * 0.16, y: h * 0.80),
                    control1: CGPoint(x: cx - w * 0.28, y: h * 0.22),
                    control2: CGPoint(x: cx - w * 0.28, y: h * 0.78)
                )
                moon.addCurve(
                    to: CGPoint(x: cx + w * 0.12, y: h * 0.18),
                    control1: CGPoint(x: cx - w * 0.04, y: h * 0.68),
                    control2: CGPoint(x: cx - w * 0.04, y: h * 0.30)
                )
                moon.closeSubpath()
                ctx.stroke(moon, with: .color(tint), style: style)
            }
        }
    }
}
