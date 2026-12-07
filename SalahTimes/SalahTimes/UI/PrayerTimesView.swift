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
        let colors = SalahColors.forScheme(colorScheme)
        let settings = store.settings
        let tz = settings.timeZone
        let locale = store.activeLocale

        TimelineView(.periodic(from: .now, by: 15)) { context in
            let now = context.date
            let (rows, nextRow, gregorianLabel, hijriLabel) = computeState(
                now: now,
                settings: settings,
                tz: tz,
                locale: locale
            )

            ScrollView {
                VStack(spacing: 0) {
                    HeroBannerView(
                        gregorianDate: gregorianLabel,
                        hijriDate: hijriLabel,
                        nextPrayerBanner: store.localizedFormat(
                            "next_prayer_at",
                            store.localized(nextRow.slot.localizationKey),
                            PrayerTimeCalculator.formatMinutes(nextRow.minutesOfDay, is24Hour: is24Hour)
                        ),
                        cityName: settings.cityName,
                        colors: colors,
                        onLocationClick: onLocationClick
                    )

                    Spacer().frame(height: 4)

                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        PrayerTimeRowView(
                            row: row,
                            prayerTitle: store.localized(row.slot.localizationKey),
                            formattedTime: PrayerTimeCalculator.formatMinutes(row.minutesOfDay, is24Hour: is24Hour),
                            countdownLabel: formatCountdown(row.minutesUntil),
                            isAlertEnabled: settings.isPrayerAlertEnabled(for: row.slot),
                            colors: colors,
                            onToggleAlert: row.slot.isObligatory ? {
                                store.togglePrayerMute(row.slot)
                                PrayerNotificationScheduler.rescheduleAll(store: store)
                            } : nil
                        )

                        if index < rows.count - 1 {
                            Divider()
                                .overlay(colors.outlineVariant.opacity(0.5))
                                .padding(.horizontal, 20)
                        }
                    }

                    Spacer().frame(height: 16)
                }
            }
            .background(colors.background)
        }
    }

    private func computeState(
        now: Date,
        settings: PrayerSettings,
        tz: TimeZone,
        locale: Locale
    ) -> ([PrayerRowCountdown], PrayerRowCountdown, String, String) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let todayComps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let tomorrowDate = cal.date(byAdding: .day, value: 1, to: now) ?? now
        let tomorrowComps = cal.dateComponents([.year, .month, .day], from: tomorrowDate)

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

        let nowMin = (todayComps.hour ?? 0) * 60 + (todayComps.minute ?? 0)
        let rows = PrayerTimeCalculator.buildRowCountdowns(
            today: todaySchedule,
            tomorrow: tomorrowSchedule,
            nowMinutesOfDay: nowMin
        )
        let nextRow = rows.first(where: \.isNext) ?? rows[0]
        let gregorianLabel = HijriCalendarHelper.formatGregorianFull(now, timeZone: tz, locale: locale)
        let hijriLabel = HijriCalendarHelper.formatHijriFull(
            now,
            timeZone: tz,
            offsetDays: settings.hijriOffsetDays,
            locale: locale
        )
        return (rows, nextRow, gregorianLabel, hijriLabel)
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

private struct HeroBannerView: View {
    let gregorianDate: String
    let hijriDate: String
    let nextPrayerBanner: String
    let cityName: String
    let colors: SalahColors
    let onLocationClick: () -> Void

    var body: some View {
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
                    .foregroundStyle(colors.primary)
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
            .padding(.vertical, 14)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct PrayerTimeRowView: View {
    let row: PrayerRowCountdown
    let prayerTitle: String
    let formattedTime: String
    let countdownLabel: String
    let isAlertEnabled: Bool
    let colors: SalahColors
    let onToggleAlert: (() -> Void)?

    var body: some View {
        let highlightBg = row.isNext ? colors.primaryContainer.opacity(0.28) : Color.clear
        let textColor = row.isNext ? colors.primary : colors.onBackground
        let badgeBorder = row.isNext ? colors.primary : colors.outline

        HStack(spacing: 12) {
            PrayerSlotIconView(
                slot: row.slot,
                tint: row.isNext ? colors.primary : colors.onSurfaceVariant
            )
            .frame(width: 28, height: 28)

            Text(prayerTitle)
                .font(.body.weight(row.isNext ? .semibold : .regular))
                .foregroundStyle(textColor)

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
                .font(.body.weight(row.isNext ? .semibold : .regular))
                .foregroundStyle(textColor)
                .monospacedDigit()

            ZStack {
                Circle()
                    .fill(row.isNext ? colors.primaryContainer.opacity(0.55) : Color.clear)
                Circle()
                    .stroke(badgeBorder, lineWidth: 1.5)
                Text(countdownLabel)
                    .font(.system(size: 11, weight: row.isNext ? .semibold : .medium))
                    .foregroundStyle(row.isNext ? colors.primary : colors.onSurfaceVariant)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: 54, height: 54)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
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
