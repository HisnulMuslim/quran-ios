//
//  SettingsView.swift
//  SalahTimes
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    let store: PrayerSettingsStore
    var onOpenWidgets: (() -> Void)? = nil

    @State private var showIqamaSheet = false

    var body: some View {
        let colors = SalahColors.forTheme(store.settings.widgetTheme)
        let settings = store.settings
        let locale = store.activeLocale
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"

        NavigationStack {
            Form {
                // Language
                Section(header: Text(store.localized("settings_section_language"))) {
                    Picker(
                        store.localized("settings_display_language"),
                        selection: Binding(
                            get: { settings.language },
                            set: { store.settings.language = $0 }
                        )
                    ) {
                        Text(store.localized("language_system")).tag(AppLanguage.system)
                        Text(store.localized("language_english")).tag(AppLanguage.english)
                        Text(store.localized("language_arabic")).tag(AppLanguage.arabic)
                    }
                }

                // Prayer Time Settings
                Section(header: Text(store.localized("settings_section_prayer"))) {
                    Picker(
                        store.localized("settings_calc_method"),
                        selection: Binding(
                            get: { settings.calcMethod },
                            set: {
                                store.settings.calcMethod = $0
                                PrayerNotificationScheduler.rescheduleAll(store: store)
                            }
                        )
                    ) {
                        ForEach(PrayerCalcMethod.allCases) { method in
                            Text(method.displayName(locale: locale)).tag(method)
                        }
                    }

                    Picker(
                        store.localized("settings_asr_method"),
                        selection: Binding(
                            get: { settings.asrMadhab },
                            set: {
                                store.settings.asrMadhab = $0
                                PrayerNotificationScheduler.rescheduleAll(store: store)
                            }
                        )
                    ) {
                        Text(store.localized("asr_shafi")).tag(AsrMadhab.shafi)
                        Text(store.localized("asr_hanafi")).tag(AsrMadhab.hanafi)
                    }

                    Picker(
                        store.localized("settings_hijri_offset"),
                        selection: Binding(
                            get: { settings.hijriOffsetDays },
                            set: { store.settings.hijriOffsetDays = $0 }
                        )
                    ) {
                        ForEach(Array(HijriCalendarHelper.offsetRange), id: \.self) { offset in
                            Text(
                                offset == 0
                                    ? store.localized("hijri_offset_none")
                                    : store.localizedFormat("hijri_offset_days", offset)
                            )
                            .tag(offset)
                        }
                    }

                    Toggle(isOn: Binding(
                        get: { settings.hijriStartsAtMaghrib },
                        set: { store.settings.hijriStartsAtMaghrib = $0 }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.localized("settings_hijri_maghrib_title"))
                            Text(store.localized("settings_hijri_maghrib_desc"))
                                .font(.caption)
                                .foregroundStyle(colors.onSurfaceVariant)
                        }
                    }
                }

                // Notifications
                Section(header: Text(store.localized("settings_section_notifications"))) {
                    Toggle(isOn: Binding(
                        get: { settings.notificationsEnabled },
                        set: { enabled in
                            if enabled {
                                Task {
                                    let granted = await PrayerNotificationScheduler.requestAuthorizationIfNeeded()
                                    await MainActor.run {
                                        store.settings.notificationsEnabled = granted
                                        PrayerNotificationScheduler.rescheduleAll(store: store)
                                    }
                                }
                            } else {
                                store.settings.notificationsEnabled = false
                                PrayerNotificationScheduler.rescheduleAll(store: store)
                            }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.localized("settings_notifications_title"))
                            Text(store.localized("settings_notifications_desc"))
                                .font(.caption)
                                .foregroundStyle(colors.onSurfaceVariant)
                        }
                    }

                    Button {
                        showIqamaSheet = true
                    } label: {
                        HStack {
                            Text(store.localized("settings_iqama_title"))
                                .foregroundStyle(colors.onSurface)
                            Spacer()
                            Text(
                                settings.iqamaEnabled
                                    ? store.localized("settings_iqama_enabled")
                                    : store.localized("settings_iqama_disabled")
                            )
                            .foregroundStyle(colors.onSurfaceVariant)
                        }
                    }

                    Toggle(
                        store.localized("settings_sound_title"),
                        isOn: Binding(
                            get: { settings.soundEnabled },
                            set: {
                                store.settings.soundEnabled = $0
                                PrayerNotificationScheduler.rescheduleAll(store: store)
                            }
                        )
                    )
                }

                // Home Screen Widgets
                if let onOpenWidgets {
                    Section(header: Text(store.localized("widgets_settings_section"))) {
                        Button(action: onOpenWidgets) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.localized("widgets_settings_item"))
                                    .foregroundStyle(colors.onSurface)
                                Text(store.localized("widgets_settings_desc"))
                                    .font(.caption)
                                    .foregroundStyle(colors.onSurfaceVariant)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                // About
                Section(header: Text(store.localized("settings_section_about"))) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.localized("settings_about_title"))
                            .font(.body)
                        Text(store.localizedFormat("settings_about_subtitle", appVersion))
                            .font(.caption)
                            .foregroundStyle(colors.onSurfaceVariant)
                    }
                    .padding(.vertical, 2)
                }
            }
            .scrollContentBackground(.hidden)
            .background(colors.background)
            .navigationTitle(store.localized("settings_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.localized("action_done")) {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showIqamaSheet) {
                IqamaSettingsSheet(store: store)
            }
        }
    }
}

private struct IqamaSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: PrayerSettingsStore

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(
                        store.localized("settings_iqama_title"),
                        isOn: Binding(
                            get: { store.settings.iqamaEnabled },
                            set: {
                                store.settings.iqamaEnabled = $0
                                PrayerNotificationScheduler.rescheduleAll(store: store)
                            }
                        )
                    )
                }

                Section {
                    ForEach(PrayerSlot.obligatorySlots) { slot in
                        let mins = store.settings.iqamaMinutes(for: slot)
                        Stepper(
                            value: Binding(
                                get: { mins },
                                set: { next in
                                    store.settings.iqamaMinutes[slot] = min(max(next, 5), 60)
                                    PrayerNotificationScheduler.rescheduleAll(store: store)
                                }
                            ),
                            in: 5 ... 60,
                            step: 5
                        ) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.localized(slot.localizationKey))
                                    .font(.body.weight(.medium))
                                Text(store.localizedFormat("settings_iqama_minutes_after", mins))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(store.localized("settings_iqama_title"))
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
