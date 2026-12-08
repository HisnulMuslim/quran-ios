//
//  MainTabView.swift
//  SalahTimes
//

import SwiftUI

enum SalahMainTab: CaseIterable, Identifiable {
    case prayerTimes
    case calendar
    case qibla
    case location

    var id: Self { self }

    var labelKey: String {
        switch self {
        case .prayerTimes: "tab_prayer_times"
        case .calendar: "tab_calendar"
        case .qibla: "tab_qibla"
        case .location: "tab_location"
        }
    }
}

struct MainTabView: View {
    @Environment(\.colorScheme) private var colorScheme
    let store: PrayerSettingsStore
    let locationService: PrayerLocationService

    @State private var selectedTab: SalahMainTab = .prayerTimes
    @State private var showSettings = false
    @State private var showWidgets = false
    @State private var showThemePicker = false

    var body: some View {
        let colors = SalahColors.forTheme(store.settings.widgetTheme)
        let sheetScheme: ColorScheme = store.settings.widgetTheme == .light ? .light : .dark

        VStack(spacing: 0) {
            // Top Bar
            HStack {
                Text(store.localized("app_name"))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(colors.onSurface)
                Spacer()
                Button {
                    showThemePicker = true
                } label: {
                    Image(systemName: "paintpalette")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(colors.onSurface)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.localized("cd_theme"))

                Button {
                    showWidgets = true
                } label: {
                    Image(systemName: "square.grid.2x2")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(colors.onSurface)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.localized("cd_widgets"))

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "ellipsis")
                        .rotationEffect(.degrees(90))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(colors.onSurface)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.localized("cd_settings"))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(colors.surface)

            // Active Tab Content
            Group {
                switch selectedTab {
                case .prayerTimes:
                    PrayerTimesView(store: store) {
                        selectedTab = .location
                    }
                case .calendar:
                    CalendarView(store: store)
                case .qibla:
                    QiblaView(store: store)
                case .location:
                    LocationView(store: store, locationService: locationService)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Compact 54pt Bottom Tab Bar
            VStack(spacing: 0) {
                Divider().overlay(colors.outlineVariant.opacity(0.45))
                HStack(spacing: 0) {
                    ForEach(SalahMainTab.allCases) { tab in
                        let isSelected = selectedTab == tab
                        let tint = isSelected ? colors.primary : colors.onSurfaceVariant
                        Button {
                            selectedTab = tab
                        } label: {
                            VStack(spacing: 2) {
                                TabIconView(tab: tab, isSelected: isSelected, tint: tint)
                                    .frame(width: 21, height: 21)

                                Text(store.localized(tab.labelKey))
                                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                                    .foregroundStyle(tint)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(store.localized(tab.labelKey))
                    }
                }
                .frame(height: 54)
            }
            .background(colors.surface.ignoresSafeArea(edges: .bottom))
        }
        .background(colors.background.ignoresSafeArea())
        .sheet(isPresented: $showThemePicker) {
            ThemePickerSheet(store: store)
                .preferredColorScheme(sheetScheme)
                .environment(\.locale, store.activeLocale)
                .environment(\.layoutDirection, store.settings.language.layoutDirection)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showWidgets) {
            WidgetsGuideView(store: store)
                .preferredColorScheme(sheetScheme)
                .environment(\.locale, store.activeLocale)
                .environment(\.layoutDirection, store.settings.language.layoutDirection)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(store: store, onOpenWidgets: {
                showSettings = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    showWidgets = true
                }
            })
            .preferredColorScheme(sheetScheme)
            .environment(\.locale, store.activeLocale)
            .environment(\.layoutDirection, store.settings.language.layoutDirection)
        }
        .onOpenURL { url in
            switch url.host {
            case "calendar":
                selectedTab = .calendar
            case "prayers":
                selectedTab = .prayerTimes
            default:
                break
            }
        }
    }
}

private struct TabIconView: View {
    let tab: SalahMainTab
    let isSelected: Bool
    let tint: Color

    var body: some View {
        switch tab {
        case .prayerTimes:
            Image(systemName: isSelected ? "moon.stars.fill" : "moon.stars")
                .font(.system(size: 18))
                .foregroundStyle(tint)
        case .calendar:
            Image(systemName: "calendar")
                .font(.system(size: 18))
                .foregroundStyle(tint)
        case .qibla:
            Canvas { ctx, size in
                let w = size.width
                let h = size.height
                let stroke = StrokeStyle(lineWidth: 1.5, lineJoin: .round)

                var cube = Path()
                cube.move(to: CGPoint(x: w * 0.50, y: h * 0.12))
                cube.addLine(to: CGPoint(x: w * 0.84, y: h * 0.31))
                cube.addLine(to: CGPoint(x: w * 0.84, y: h * 0.69))
                cube.addLine(to: CGPoint(x: w * 0.50, y: h * 0.88))
                cube.addLine(to: CGPoint(x: w * 0.16, y: h * 0.69))
                cube.addLine(to: CGPoint(x: w * 0.16, y: h * 0.31))
                cube.closeSubpath()
                ctx.stroke(cube, with: .color(tint), style: stroke)

                var edges = Path()
                edges.move(to: CGPoint(x: w * 0.16, y: h * 0.31))
                edges.addLine(to: CGPoint(x: w * 0.50, y: h * 0.50))
                edges.addLine(to: CGPoint(x: w * 0.84, y: h * 0.31))
                edges.move(to: CGPoint(x: w * 0.50, y: h * 0.50))
                edges.addLine(to: CGPoint(x: w * 0.50, y: h * 0.88))
                ctx.stroke(edges, with: .color(tint), style: stroke)

                var band = Path()
                band.move(to: CGPoint(x: w * 0.18, y: h * 0.43))
                band.addLine(to: CGPoint(x: w * 0.50, y: h * 0.61))
                band.addLine(to: CGPoint(x: w * 0.82, y: h * 0.43))
                ctx.stroke(band, with: .color(tint), style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
            }
        case .location:
            Image(systemName: isSelected ? "mappin.circle.fill" : "mappin.circle")
                .font(.system(size: 18))
                .foregroundStyle(tint)
        }
    }
}

private struct ThemePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: PrayerSettingsStore

    var body: some View {
        let colors = SalahColors.forTheme(store.settings.widgetTheme)

        NavigationStack {
            List {
                ForEach(SalahWidgetTheme.allCases) { theme in
                    let palette = SalahWidgetPalette.colors(for: theme)
                    let isSelected = store.settings.widgetTheme == theme
                    Button {
                        store.settings.widgetTheme = theme
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            HStack(spacing: 0) {
                                Rectangle().fill(palette.swatchBg)
                                Rectangle().fill(palette.accent)
                            }
                            .frame(width: 22, height: 22)
                            .clipShape(Circle())
                            .overlay(
                                Circle().stroke(colors.outline.opacity(0.6), lineWidth: 1)
                            )
                            Text(store.localized(theme.localizationKey))
                                .font(.body.weight(isSelected ? .semibold : .regular))
                                .foregroundStyle(colors.onSurface)
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(colors.primary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(colors.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(colors.background)
            .navigationTitle(store.localized("theme_picker_title"))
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
}
