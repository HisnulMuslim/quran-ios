//
//  AppUpdatePreferences.swift
//
//
//  Created by Antigravity on 2026-07-01.
//

import Foundation
import Preferences

public final class AppUpdatePreferences {
    // MARK: Lifecycle

    private init() {}

    // MARK: Public

    public static let shared = AppUpdatePreferences()

    public static let defaultCacheTtlHours = 6
    public static let minCacheTtlHours = 1
    public static let maxCacheTtlHours = 168
    public static let defaultCheckInterval: TimeInterval = 6 * 60 * 60

    @Preference(postponeUntilKey) public var postponeUntil: Date?
    @Preference(lastCheckedKey) public var lastChecked: Date?
    @Preference(cachedTtlHoursKey) public var cachedTtlHours: Int

    public var effectiveCheckInterval: TimeInterval {
        let raw = cachedTtlHours > 0 ? cachedTtlHours : Self.defaultCacheTtlHours
        let clamped = min(Self.maxCacheTtlHours, max(Self.minCacheTtlHours, raw))
        return TimeInterval(clamped * 60 * 60)
    }

    public func updateCacheTtlHours(_ hours: Int?) {
        let raw = hours ?? Self.defaultCacheTtlHours
        cachedTtlHours = min(Self.maxCacheTtlHours, max(Self.minCacheTtlHours, raw))
    }

    public func reset() {
        Preferences.shared.removeValueForKey(Self.postponeUntilKey)
        Preferences.shared.removeValueForKey(Self.lastCheckedKey)
        Preferences.shared.removeValueForKey(Self.cachedTtlHoursKey)
    }

    // MARK: Private

    private static let postponeUntilKey = PreferenceKey<Date?>(key: "app-update.postpone-until", defaultValue: nil)
    private static let lastCheckedKey = PreferenceKey<Date?>(key: "app-update.last-checked", defaultValue: nil)
    private static let cachedTtlHoursKey = PreferenceKey<Int>(key: "app-update.cache-ttl-hours", defaultValue: 0)
}
