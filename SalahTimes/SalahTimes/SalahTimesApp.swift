//
//  SalahTimesApp.swift
//  SalahTimes
//

import SwiftUI

@main
struct SalahTimesApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = PrayerSettingsStore()
    @State private var locationService = PrayerLocationService()

    var body: some Scene {
        WindowGroup {
            MainTabView(store: store, locationService: locationService)
                .preferredColorScheme(store.settings.widgetTheme == .light ? .light : .dark)
                .environment(\.locale, store.activeLocale)
                .environment(\.layoutDirection, store.settings.language.layoutDirection)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        PrayerNotificationScheduler.rescheduleAll(store: store)
                        if store.settings.autoUpdateLocation && locationService.hasLocationPermission {
                            Task {
                                if let detected = await locationService.detectCurrentPlace() {
                                    store.applyDetectedPlace(detected, isFromDevice: true)
                                    PrayerNotificationScheduler.rescheduleAll(store: store)
                                }
                            }
                        }
                    }
                }
        }
    }
}
