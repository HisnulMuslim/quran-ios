//
//  LocationView.swift
//  SalahTimes
//

import SwiftUI

struct LocationView: View {
    @Environment(\.colorScheme) private var colorScheme
    let store: PrayerSettingsStore
    let locationService: PrayerLocationService

    @State private var searchQuery = ""
    @State private var searchingOnline = false
    @State private var statusMessage: String?

    var body: some View {
        let colors = SalahColors.forTheme(store.settings.widgetTheme)
        let settings = store.settings
        let locale = store.activeLocale

        let filteredCities = filteredPresets(query: searchQuery)

        VStack(spacing: 12) {
            // Current Selected Location Card
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.title2)
                        .foregroundStyle(colors.primary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(settings.cityName)
                            .font(.headline)
                            .foregroundStyle(colors.onSurface)
                        Text("\(PrayerLocationService.coordinatesLabel(latitude: settings.latitude, longitude: settings.longitude)) · \(settings.calcMethod.displayName(locale: locale))")
                            .font(.caption)
                            .foregroundStyle(colors.onSurfaceVariant)
                    }

                    Spacer()

                    if settings.isFromDevice {
                        Text(store.localized("location_gps_badge"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(colors.primary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(colors.primaryContainer, in: RoundedRectangle(cornerRadius: 8))
                    }
                }

                Button(action: detectGpsLocation) {
                    HStack(spacing: 8) {
                        if locationService.isDetecting {
                            ProgressView()
                                .tint(colors.onPrimary)
                            Text(store.localized("location_detecting"))
                        } else {
                            Image(systemName: "location.fill")
                            Text(store.localized("location_use_gps"))
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(colors.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(colors.primary, in: RoundedRectangle(cornerRadius: 12))
                }
                .disabled(locationService.isDetecting)

                Toggle(isOn: Binding(
                    get: { settings.autoUpdateLocation },
                    set: { enabled in
                        store.settings.autoUpdateLocation = enabled
                        if enabled { detectGpsLocation() }
                    }
                )) {
                    Text(store.localized("location_auto_update"))
                        .font(.subheadline)
                        .foregroundStyle(colors.onSurface)
                }
                .tint(colors.primary)
            }
            .padding(16)
            .background(colors.surface, in: RoundedRectangle(cornerRadius: 16))

            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(colors.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Search Field
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(colors.onSurfaceVariant)
                TextField(store.localized("location_search_hint"), text: $searchQuery)
                    .textFieldStyle(.plain)
                    .foregroundStyle(colors.onBackground)
                    .autocorrectionDisabled()
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(colors.onSurfaceVariant)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(colors.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(colors.outline.opacity(0.6), lineWidth: 1)
            )

            // City List
            List {
                let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.count >= 2 {
                    Button(action: runOnlineSearch) {
                        HStack(spacing: 8) {
                            if searchingOnline {
                                ProgressView()
                            }
                            Text(store.localizedFormat("location_search_online", trimmed))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(colors.primary)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .disabled(searchingOnline)
                    .listRowBackground(colors.surface)
                }

                ForEach(filteredCities) { city in
                    let isSelected = !settings.isFromDevice &&
                        (settings.cityName == city.nameEn || settings.cityName == city.nameAr)

                    Button {
                        store.selectPresetCity(city)
                        PrayerNotificationScheduler.rescheduleAll(store: store)
                        statusMessage = store.localizedFormat("location_updated", city.displayName(locale: locale))
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(city.displayName(locale: locale))
                                    .font(.body.weight(isSelected ? .semibold : .regular))
                                    .foregroundStyle(isSelected ? colors.primary : colors.onBackground)
                                Text(city.displayCountry(locale: locale))
                                    .font(.caption)
                                    .foregroundStyle(colors.onSurfaceVariant)
                            }
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(colors.primary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(colors.background)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .background(colors.background)
    }

    private func filteredPresets(query: String) -> [PrayerCityPreset] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return PrayerTimeCalculator.cityPresets }
        return PrayerTimeCalculator.cityPresets.filter { city in
            city.nameEn.localizedCaseInsensitiveContains(q) ||
                city.nameAr.localizedCaseInsensitiveContains(q) ||
                city.countryEn.localizedCaseInsensitiveContains(q) ||
                city.countryAr.localizedCaseInsensitiveContains(q)
        }
    }

    private func detectGpsLocation() {
        Task {
            if let detected = await locationService.detectCurrentPlace() {
                store.applyDetectedPlace(detected, isFromDevice: true)
                PrayerNotificationScheduler.rescheduleAll(store: store)
                statusMessage = store.localizedFormat("location_updated", detected.name)
            } else if !locationService.hasLocationPermission {
                statusMessage = store.localized("location_permission_denied")
            } else {
                statusMessage = store.localized("location_failed")
            }
        }
    }

    private func runOnlineSearch() {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchingOnline = true
        Task {
            let found = await locationService.searchCityOnline(query: query, locale: store.activeLocale)
            searchingOnline = false
            if let found {
                store.applyDetectedPlace(found, isFromDevice: false)
                PrayerNotificationScheduler.rescheduleAll(store: store)
                searchQuery = ""
                statusMessage = store.localizedFormat("location_updated", found.name)
            } else {
                statusMessage = store.localized("location_no_results")
            }
        }
    }
}
