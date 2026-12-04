//
//  AudioUpdatePreferences.swift
//
//
//  Created by Mohamed Afifi on 2021-12-14.
//

import Foundation
import Preferences

final class AudioUpdatePreferences {
    // MARK: Lifecycle

    private init() {}

    // MARK: Internal

    static let shared = AudioUpdatePreferences()

    static let defaultCacheTtlHours = 168
    static let minCacheTtlHours = 1
    static let maxCacheTtlHours = 720
    static let updateCheckInterval: TimeInterval = 7 * 24 * 60 * 60 // 7 days in seconds

    @Preference(lastRevision) var lastRevision: Int
    @Preference(lastChecked) var lastChecked: Date?
    @Preference(cachedTtlHoursKey) var cachedTtlHours: Int

    var effectiveUpdateCheckInterval: TimeInterval {
        let raw = cachedTtlHours > 0 ? cachedTtlHours : Self.defaultCacheTtlHours
        let clamped = min(Self.maxCacheTtlHours, max(Self.minCacheTtlHours, raw))
        return TimeInterval(clamped * 60 * 60)
    }

    func updateCacheTtlHours(_ hours: Int?) {
        let raw = hours ?? Self.defaultCacheTtlHours
        cachedTtlHours = min(Self.maxCacheTtlHours, max(Self.minCacheTtlHours, raw))
    }

    func reset() {
        Preferences.shared.removeValueForKey(Self.lastRevision)
        Preferences.shared.removeValueForKey(Self.lastChecked)
        Preferences.shared.removeValueForKey(Self.cachedTtlHoursKey)
    }

    // MARK: Private

    private static let lastRevision = PreferenceKey<Int>(key: "audio-update.last-revision", defaultValue: 1)
    private static let lastChecked = PreferenceKey<Date?>(key: "audio-update.last-checked", defaultValue: nil)
    private static let cachedTtlHoursKey = PreferenceKey<Int>(key: "audio-update.cache-ttl-hours", defaultValue: 0)
}
