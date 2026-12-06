//
//  TranslationUpdatePreferences.swift
//  Quran
//
//  Created by Antigravity on 2026-06-25.
//

import Foundation
import Preferences

public final class TranslationUpdatePreferences {
    // MARK: Lifecycle

    private init() {}

    // MARK: Public

    public static let shared = TranslationUpdatePreferences()

    public static let defaultCacheTtlHours = 24
    public static let minCacheTtlHours = 1
    public static let maxCacheTtlHours = 168
    public static let updateCheckInterval: TimeInterval = 24 * 60 * 60 // 24 hours (in seconds)

    @Preference(lastChecked)
    public var lastChecked: Date?

    @Preference(cachedTtlHoursKey)
    public var cachedTtlHours: Int

    public var effectiveUpdateCheckInterval: TimeInterval {
        let raw = cachedTtlHours > 0 ? cachedTtlHours : Self.defaultCacheTtlHours
        let clamped = min(Self.maxCacheTtlHours, max(Self.minCacheTtlHours, raw))
        return TimeInterval(clamped * 60 * 60)
    }

    public func updateCacheTtlHours(_ hours: Int?) {
        let raw = hours ?? Self.defaultCacheTtlHours
        cachedTtlHours = min(Self.maxCacheTtlHours, max(Self.minCacheTtlHours, raw))
    }

    public func reset() {
        Preferences.shared.removeValueForKey(Self.lastChecked)
        Preferences.shared.removeValueForKey(Self.cachedTtlHoursKey)
    }

    // MARK: Private

    private static let lastChecked = PreferenceKey<Date?>(key: "translation-update.last-checked", defaultValue: nil)
    private static let cachedTtlHoursKey = PreferenceKey<Int>(key: "translation-update.cache-ttl-hours", defaultValue: 0)
}
