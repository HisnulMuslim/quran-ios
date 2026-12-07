//
//  PrayerSettingsStore.swift
//  SalahTimes
//

import Foundation
import Observation
import SwiftUI

enum AppThemeMode: String, CaseIterable, Identifiable {
    case dark
    case light
    case system

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case arabic = "ar"

    var id: String { rawValue }

    var effectiveLocale: Locale {
        switch self {
        case .system: .current
        case .english: Locale(identifier: "en")
        case .arabic: Locale(identifier: "ar")
        }
    }

    var layoutDirection: LayoutDirection {
        switch self {
        case .arabic:
            return .rightToLeft
        case .english:
            return .leftToRight
        case .system:
            return Locale.current.language.languageCode?.identifier == "ar" ? .rightToLeft : .leftToRight
        }
    }
}

struct PrayerSettings: Equatable {
    var cityName: String
    var latitude: Double
    var longitude: Double
    var timeZoneId: String
    var isFromDevice: Bool
    var autoUpdateLocation: Bool
    var calcMethod: PrayerCalcMethod
    var asrMadhab: AsrMadhab
    var hijriOffsetDays: Int
    var notificationsEnabled: Bool
    var mutedPrayers: Set<PrayerSlot>
    var iqamaEnabled: Bool
    var iqamaMinutes: [PrayerSlot: Int]
    var soundEnabled: Bool
    var language: AppLanguage
    var themeMode: AppThemeMode

    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneId) ?? .current
    }

    func iqamaMinutes(for slot: PrayerSlot) -> Int {
        iqamaMinutes[slot] ?? slot.defaultIqamaMinutes
    }

    func isPrayerAlertEnabled(for slot: PrayerSlot) -> Bool {
        slot.isObligatory && notificationsEnabled && !mutedPrayers.contains(slot)
    }
}

@Observable
final class PrayerSettingsStore {
    private enum Keys {
        static let cityName = "st_city_name"
        static let latitude = "st_latitude"
        static let longitude = "st_longitude"
        static let timeZoneId = "st_timezone_id"
        static let isFromDevice = "st_from_device"
        static let autoUpdateLocation = "st_auto_update_location"
        static let calcMethod = "st_calc_method"
        static let asrMadhab = "st_asr_madhab"
        static let hijriOffset = "st_hijri_offset"
        static let notificationsEnabled = "st_notifications_enabled"
        static let mutedPrayers = "st_muted_prayers"
        static let iqamaEnabled = "st_iqama_enabled"
        static let iqamaPrefix = "st_iqama_min_"
        static let soundEnabled = "st_sound_enabled"
        static let language = "st_language"
        static let themeMode = "st_theme_mode"
    }

    private let defaults: UserDefaults

    var settings: PrayerSettings {
        didSet {
            save(settings)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.settings = Self.load(from: defaults)
    }

    var activeLocale: Locale {
        settings.language.effectiveLocale
    }

    func localized(_ key: String) -> String {
        let langCode: String
        switch settings.language {
        case .english: langCode = "en"
        case .arabic: langCode = "ar"
        case .system:
            langCode = Locale.current.language.languageCode?.identifier == "ar" ? "ar" : "en"
        }
        if let path = Bundle.main.path(forResource: langCode, ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle.localizedString(forKey: key, value: nil, table: nil)
        }
        return NSLocalizedString(key, comment: "")
    }

    func localizedFormat(_ key: String, _ args: CVarArg...) -> String {
        let format = localized(key)
        return String(format: format, locale: activeLocale, arguments: args)
    }

    func togglePrayerMute(_ slot: PrayerSlot) {
        guard slot.isObligatory else { return }
        if settings.mutedPrayers.contains(slot) {
            settings.mutedPrayers.remove(slot)
        } else {
            settings.mutedPrayers.insert(slot)
        }
    }

    func selectPresetCity(_ preset: PrayerCityPreset) {
        settings.cityName = preset.displayName(locale: activeLocale)
        settings.latitude = preset.latitude
        settings.longitude = preset.longitude
        settings.timeZoneId = preset.timeZoneId
        settings.isFromDevice = false
        settings.calcMethod = preset.defaultMethod
        settings.asrMadhab = preset.defaultMadhab
    }

    func applyDetectedPlace(_ place: DetectedPlace, isFromDevice: Bool) {
        settings.cityName = place.name
        settings.latitude = place.latitude
        settings.longitude = place.longitude
        settings.timeZoneId = place.timeZoneId
        settings.isFromDevice = isFromDevice
        settings.calcMethod = place.suggestedMethod
    }

    private static func load(from d: UserDefaults) -> PrayerSettings {
        let defaultPreset = PrayerTimeCalculator.findPresetByTimeZone(TimeZone.current.identifier)
        let language = AppLanguage(rawValue: d.string(forKey: Keys.language) ?? "") ?? .system
        let locale = language.effectiveLocale

        let cityName = d.string(forKey: Keys.cityName) ?? defaultPreset.displayName(locale: locale)
        let lat = d.object(forKey: Keys.latitude) != nil ? d.double(forKey: Keys.latitude) : defaultPreset.latitude
        let lon = d.object(forKey: Keys.longitude) != nil ? d.double(forKey: Keys.longitude) : defaultPreset.longitude
        let tzId = d.string(forKey: Keys.timeZoneId) ?? defaultPreset.timeZoneId
        let calcMethod = PrayerCalcMethod(rawValue: d.string(forKey: Keys.calcMethod) ?? "") ?? defaultPreset.defaultMethod
        let madhab = AsrMadhab(rawValue: d.string(forKey: Keys.asrMadhab) ?? "") ?? defaultPreset.defaultMadhab
        let hijriOffset = min(max(d.integer(forKey: Keys.hijriOffset), -2), 2)
        let notificationsEnabled = d.object(forKey: Keys.notificationsEnabled) != nil
            ? d.bool(forKey: Keys.notificationsEnabled)
            : true
        let mutedRaw = d.stringArray(forKey: Keys.mutedPrayers) ?? []
        let mutedSet = Set(mutedRaw.compactMap(PrayerSlot.init(rawValue:)))
        let iqamaEnabled = d.bool(forKey: Keys.iqamaEnabled)
        var iqamaMap: [PrayerSlot: Int] = [:]
        for slot in PrayerSlot.obligatorySlots {
            let stored = d.integer(forKey: Keys.iqamaPrefix + slot.rawValue)
            iqamaMap[slot] = stored > 0 ? min(max(stored, 5), 60) : slot.defaultIqamaMinutes
        }
        let soundEnabled = d.object(forKey: Keys.soundEnabled) != nil ? d.bool(forKey: Keys.soundEnabled) : true
        let themeMode = AppThemeMode(rawValue: d.string(forKey: Keys.themeMode) ?? "") ?? .dark

        return PrayerSettings(
            cityName: cityName,
            latitude: lat,
            longitude: lon,
            timeZoneId: tzId,
            isFromDevice: d.bool(forKey: Keys.isFromDevice),
            autoUpdateLocation: d.bool(forKey: Keys.autoUpdateLocation),
            calcMethod: calcMethod,
            asrMadhab: madhab,
            hijriOffsetDays: hijriOffset,
            notificationsEnabled: notificationsEnabled,
            mutedPrayers: mutedSet,
            iqamaEnabled: iqamaEnabled,
            iqamaMinutes: iqamaMap,
            soundEnabled: soundEnabled,
            language: language,
            themeMode: themeMode
        )
    }

    private func save(_ s: PrayerSettings) {
        defaults.set(s.cityName, forKey: Keys.cityName)
        defaults.set(s.latitude, forKey: Keys.latitude)
        defaults.set(s.longitude, forKey: Keys.longitude)
        defaults.set(s.timeZoneId, forKey: Keys.timeZoneId)
        defaults.set(s.isFromDevice, forKey: Keys.isFromDevice)
        defaults.set(s.autoUpdateLocation, forKey: Keys.autoUpdateLocation)
        defaults.set(s.calcMethod.rawValue, forKey: Keys.calcMethod)
        defaults.set(s.asrMadhab.rawValue, forKey: Keys.asrMadhab)
        defaults.set(s.hijriOffsetDays, forKey: Keys.hijriOffset)
        defaults.set(s.notificationsEnabled, forKey: Keys.notificationsEnabled)
        defaults.set(s.mutedPrayers.map(\.rawValue), forKey: Keys.mutedPrayers)
        defaults.set(s.iqamaEnabled, forKey: Keys.iqamaEnabled)
        for (slot, mins) in s.iqamaMinutes {
            defaults.set(mins, forKey: Keys.iqamaPrefix + slot.rawValue)
        }
        defaults.set(s.soundEnabled, forKey: Keys.soundEnabled)
        defaults.set(s.language.rawValue, forKey: Keys.language)
        defaults.set(s.themeMode.rawValue, forKey: Keys.themeMode)
    }
}
