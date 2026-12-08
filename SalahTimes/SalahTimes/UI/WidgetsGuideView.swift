//
//  WidgetsGuideView.swift
//  SalahTimes
//

import SwiftUI

struct WidgetsGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    let store: PrayerSettingsStore

    private var is24Hour: Bool {
        let fmt = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
        return !fmt.contains("a")
    }

    var body: some View {
        let colors = SalahColors.forTheme(store.settings.widgetTheme)
        let s = store.settings
        let snapshot = SalahWidgetSnapshot(
            cityName: s.cityName,
            latitude: s.latitude,
            longitude: s.longitude,
            timeZoneId: s.timeZoneId,
            calcMethod: s.calcMethod,
            asrMadhab: s.asrMadhab,
            hijriOffsetDays: s.hijriOffsetDays,
            languageRaw: s.language.rawValue,
            widgetTheme: s.widgetTheme,
            iqamaMinutes: s.iqamaMinutes,
            hijriStartsAtMaghrib: s.hijriStartsAtMaghrib
        )
        let widgetPalette = SalahWidgetPalette.colors(for: s.widgetTheme)
        let previewScheme: ColorScheme = widgetPalette.isLight ? .light : .dark

        NavigationStack {
            TimelineView(.periodic(from: .now, by: 15)) { context in
                let now = context.date
                let scheduleState = SalahWidgetScheduleState.make(snapshot, at: now)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        // Style Switcher
                        styleSwitcherCard(colors: colors)

                        // 1. Full Prayer Times Widget (Bands)
                        widgetCard(
                            title: store.localized("widget_prayer_name"),
                            description: store.localized("widget_prayer_desc"),
                            colors: colors
                        ) {
                            SalahPrayerTimesWidgetView(
                                state: scheduleState,
                                size: .large,
                                is24Hour: is24Hour
                            )
                            .frame(maxWidth: .infinity)
                            .frame(height: 328)
                            .background(SalahWidgetPalette.backgroundView(for: s.widgetTheme))
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay {
                                if let border = widgetPalette.borderColor {
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .stroke(border, lineWidth: 1)
                                }
                            }
                            .environment(\.colorScheme, previewScheme)
                        }

                        // 2. Small Upcoming Salah Widget
                        widgetCard(
                            title: store.localized("widget_upcoming_name"),
                            description: store.localized("widget_upcoming_desc"),
                            colors: colors
                        ) {
                            HStack {
                                Spacer()
                                SalahUpcomingWidgetView(
                                    state: scheduleState,
                                    is24Hour: is24Hour
                                )
                                .frame(width: 162, height: 162)
                                .background(SalahWidgetPalette.backgroundView(for: s.widgetTheme))
                                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                .overlay {
                                    if let border = widgetPalette.borderColor {
                                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                                            .stroke(border, lineWidth: 1)
                                    }
                                }
                                .environment(\.colorScheme, previewScheme)
                                Spacer()
                            }
                        }

                        // 3. Small Date & Time Widget
                        widgetCard(
                            title: store.localized("widget_datetime_name"),
                            description: store.localized("widget_datetime_desc"),
                            colors: colors
                        ) {
                            HStack {
                                Spacer()
                                SalahDateTimeWidgetView(
                                    date: now,
                                    snapshot: snapshot,
                                    is24Hour: is24Hour
                                )
                                .frame(width: 162, height: 162)
                                .background(SalahWidgetPalette.backgroundView(for: s.widgetTheme))
                                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                .overlay {
                                    if let border = widgetPalette.borderColor {
                                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                                            .stroke(border, lineWidth: 1)
                                    }
                                }
                                .environment(\.colorScheme, previewScheme)
                                Spacer()
                            }
                        }

                        // Step-by-step instructions for adding on iOS Home Screen
                        VStack(alignment: .leading, spacing: 12) {
                            Text(store.localized("widgets_how_to_add"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(colors.onSurface)

                            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                                HStack(alignment: .top, spacing: 12) {
                                    Text("\(index + 1)")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(colors.primary)
                                        .frame(width: 24, height: 24)
                                        .background(colors.primaryContainer, in: Circle())
                                    Text(step)
                                        .font(.subheadline)
                                        .foregroundStyle(colors.onSurfaceVariant)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(colors.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .padding(16)
                }
            }
            .background(colors.background)
            .navigationTitle(store.localized("widgets_screen_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.localized("action_done")) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func styleSwitcherCard(colors: SalahColors) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(store.localized("widget_style_title"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(colors.onSurface)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(SalahWidgetTheme.allCases) { theme in
                        let itemPalette = SalahWidgetPalette.colors(for: theme)
                        let isSelected = store.settings.widgetTheme == theme
                        Button {
                            store.settings.widgetTheme = theme
                        } label: {
                            HStack(spacing: 7) {
                                HStack(spacing: 0) {
                                    Rectangle().fill(itemPalette.swatchBg)
                                    Rectangle().fill(itemPalette.accent)
                                }
                                .frame(width: 16, height: 16)
                                .clipShape(Circle())
                                .overlay(
                                    Circle()
                                        .stroke(colors.outline.opacity(0.6), lineWidth: 1)
                                )
                                Text(store.localized(theme.localizationKey))
                                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? colors.primary : colors.onSurface)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? colors.primary.opacity(0.16) : colors.surfaceVariant.opacity(0.6),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? colors.primary : colors.outlineVariant, lineWidth: isSelected ? 1.5 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.surface, in: RoundedRectangle(cornerRadius: 18))
    }

    private var steps: [String] {
        [
            store.localized("widgets_ios_step_1"),
            store.localized("widgets_ios_step_2"),
            store.localized("widgets_ios_step_3"),
        ]
    }

    private func widgetCard<Preview: View>(
        title: String,
        description: String,
        colors: SalahColors,
        @ViewBuilder preview: () -> Preview
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(colors.onSurface)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(colors.onSurfaceVariant)
            }
            preview()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.surface, in: RoundedRectangle(cornerRadius: 18))
    }
}
