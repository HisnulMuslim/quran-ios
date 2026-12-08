//
//  VideoQuranWidgets.swift
//  VideoQuranWidgets
//
//  Home Screen "Today" widget (next prayer + reading plan / Before Sleep) and Lock Screen
//  "Next Prayer" widget. Static configuration on purpose: they follow the app's settings, so there
//  is nothing to edit. Android: ReelsTodayWidgetProvider.
//

import SwiftUI
import WidgetKit

struct VQWidgetEntry: TimelineEntry {
    let date: Date
    let state: VQWidgetState
}

struct VQWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> VQWidgetEntry {
        entry(VQWidgetSnapshot.preview, at: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (VQWidgetEntry) -> Void) {
        let snapshot = context.isPreview ? (VQWidgetShared.load().flatMap { $0.plan == nil ? nil : $0 } ?? .preview) : current
        completion(entry(snapshot, at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VQWidgetEntry>) -> Void) {
        let snapshot = current
        let now = Date()
        let changes = VQWidgetState.changeDates(snapshot, from: now)
        let entries = ([now] + changes).map { entry(snapshot, at: $0) }
        // Ask again after the last change (at most a day ahead); the app also reloads on every change.
        let refresh = changes.last ?? now.addingTimeInterval(6 * 3600)
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }

    private var current: VQWidgetSnapshot { VQWidgetShared.load() ?? .fallback }

    private func entry(_ snapshot: VQWidgetSnapshot, at date: Date) -> VQWidgetEntry {
        VQWidgetEntry(date: date, state: VQWidgetState.make(snapshot, at: date))
    }
}

struct VQTodayWidgetEntryView: View {
    let entry: VQWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VQWidgetView(state: entry.state, size: size)
            .widgetURL(entry.state.link)
            .containerBackground(for: .widget) { background }
            .environment(\.vqWidgetPalette, palette)
    }

    private var size: VQWidgetSize {
        switch family {
        case .systemSmall: .small
        case .systemMedium: .medium
        case .accessoryCircular: .circular
        case .accessoryRectangular: .rectangular
        case .accessoryInline: .inline
        default: .large
        }
    }

    /// The theme picked on the app's Widgets page (App Group).
    private let palette = VQWidgetPalette(theme: .saved)

    @ViewBuilder
    private var background: some View {
        switch family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline:
            AccessoryWidgetBackground().opacity(family == .accessoryCircular ? 1 : 0)
        default:
            palette.background
        }
    }
}

struct VQTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: VQWidgetShared.todayKind, provider: VQWidgetProvider()) { entry in
            VQTodayWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("Next prayer with a countdown, and what to read now: your plan block, Morning & Evening, or Before Sleep.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct VQNextPrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: VQWidgetShared.prayerKind, provider: VQWidgetProvider()) { entry in
            VQTodayWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Next Prayer")
        .description("The next prayer time and countdown on your Lock Screen.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

// MARK: - Prayer Times

struct VQPrayerTimesEntry: TimelineEntry {
    let date: Date
    let state: VQPrayerTimesState
}

struct VQPrayerTimesProvider: TimelineProvider {
    func placeholder(in context: Context) -> VQPrayerTimesEntry { entry(Date()) }

    func getSnapshot(in context: Context, completion: @escaping (VQPrayerTimesEntry) -> Void) {
        completion(entry(Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VQPrayerTimesEntry>) -> Void) {
        let snapshot = current
        let now = Date()
        let changes = VQPrayerTimesState.changeDates(snapshot, from: now)
        let entries = ([now] + changes).map { VQPrayerTimesEntry(date: $0, state: .make(snapshot, at: $0)) }
        completion(Timeline(entries: entries, policy: .after(changes.last ?? now.addingTimeInterval(6 * 3600))))
    }

    private var current: VQWidgetSnapshot { VQWidgetShared.load() ?? .fallback }

    private func entry(_ date: Date) -> VQPrayerTimesEntry {
        VQPrayerTimesEntry(date: date, state: .make(current, at: date))
    }
}

struct VQPrayerTimesEntryView: View {
    let entry: VQPrayerTimesEntry
    private let palette = VQWidgetPalette(theme: .saved)
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VQPrayerTimesWidgetView(state: entry.state, size: family == .systemSmall ? .small : family == .systemMedium ? .medium : .large)
            .widgetURL(VQWidgetLink.prayers)
            .containerBackground(for: .widget) { palette.background }
            .environment(\.vqWidgetPalette, palette)
    }
}

struct VQPrayerTimesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: VQWidgetShared.prayerTimesKind, provider: VQPrayerTimesProvider()) { entry in
            VQPrayerTimesEntryView(entry: entry)
        }
        .configurationDisplayName("Prayer Times")
        .description("Today's prayer times with the Hijri date and a countdown to the next one.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

// MARK: - Recitations

struct VQRecitationsEntry: TimelineEntry {
    let date: Date
    let recitations: [VQWidgetSnapshot.Recitation]
}

/// No clock in it: one entry, reloaded by the app whenever a routine changes.
struct VQRecitationsProvider: TimelineProvider {
    func placeholder(in context: Context) -> VQRecitationsEntry { entry() }

    func getSnapshot(in context: Context, completion: @escaping (VQRecitationsEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VQRecitationsEntry>) -> Void) {
        completion(Timeline(entries: [entry()], policy: .never))
    }

    private func entry() -> VQRecitationsEntry {
        VQRecitationsEntry(date: Date(), recitations: VQWidgetShared.load()?.recitations ?? VQWidgetSnapshot.fallbackRecitations)
    }
}

struct VQRecitationsEntryView: View {
    let entry: VQRecitationsEntry
    private let palette = VQWidgetPalette(theme: .saved)
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VQRecitationsWidgetView(recitations: entry.recitations, size: family == .systemSmall ? .small : family == .systemMedium ? .medium : .large)
            .widgetURL(entry.recitations.first.map { VQWidgetLink.recite($0.id) } ?? VQWidgetLink.night)
            .containerBackground(for: .widget) { palette.background }
            .environment(\.vqWidgetPalette, palette)
    }
}

struct VQRecitationsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: VQWidgetShared.recitationsKind, provider: VQRecitationsProvider()) { entry in
            VQRecitationsEntryView(entry: entry)
        }
        .configurationDisplayName("Recitations")
        .description("Your routines, Before Sleep, Morning & Evening and Ruqyah: one tap to recite along.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

// MARK: - Daily Ayah

struct VQDailyAyahEntry: TimelineEntry {
    let date: Date
    let ayah: VQWidgetSnapshot.DailyAyah
}

struct VQDailyAyahProvider: TimelineProvider {
    func placeholder(in context: Context) -> VQDailyAyahEntry { entry() }

    func getSnapshot(in context: Context, completion: @escaping (VQDailyAyahEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VQDailyAyahEntry>) -> Void) {
        let now = Date()
        let nextMidnight = Calendar.current.startOfDay(for: VQDayKey.adding(days: 1, to: now))
        completion(Timeline(entries: [entry()], policy: .after(nextMidnight)))
    }

    private func entry() -> VQDailyAyahEntry {
        VQDailyAyahEntry(date: Date(), ayah: VQWidgetShared.load()?.dailyAyah ?? VQWidgetSnapshot.fallbackDailyAyah)
    }
}

struct VQDailyAyahEntryView: View {
    let entry: VQDailyAyahEntry
    private let palette = VQWidgetPalette(theme: .saved)
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VQDailyAyahWidgetView(ayah: entry.ayah, size: family == .systemSmall ? .small : family == .systemMedium ? .medium : .large)
            .widgetURL(VQWidgetLink.dailyAyah(sura: entry.ayah.sura, startAyah: entry.ayah.startAyah, endAyah: entry.ayah.endAyah))
            .containerBackground(for: .widget) { palette.background }
            .environment(\.vqWidgetPalette, palette)
    }
}

struct VQDailyAyahWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: VQWidgetShared.dailyAyahKind, provider: VQDailyAyahProvider()) { entry in
            VQDailyAyahEntryView(entry: entry)
        }
        .configurationDisplayName("Daily Ayah")
        .description("Today’s verse with Arabic, translation, and one tap to watch.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

// MARK: - My Qur'an Journey

struct VQJourneyEntry: TimelineEntry {
    let date: Date
    let journey: VQWidgetSnapshot.Journey
}

struct VQJourneyProvider: TimelineProvider {
    func placeholder(in context: Context) -> VQJourneyEntry { entry() }

    func getSnapshot(in context: Context, completion: @escaping (VQJourneyEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VQJourneyEntry>) -> Void) {
        completion(Timeline(entries: [entry()], policy: .never))
    }

    private func entry() -> VQJourneyEntry {
        VQJourneyEntry(date: Date(), journey: VQWidgetShared.load()?.journey ?? VQWidgetSnapshot.fallbackJourney)
    }
}

struct VQJourneyEntryView: View {
    let entry: VQJourneyEntry
    private let palette = VQWidgetPalette(theme: .saved)
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VQJourneyWidgetView(journey: entry.journey, size: family == .systemSmall ? .small : family == .systemMedium ? .medium : .large)
            .widgetURL(VQWidgetLink.journey)
            .containerBackground(for: .widget) { palette.background }
            .environment(\.vqWidgetPalette, palette)
    }
}

struct VQJourneyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: VQWidgetShared.journeyKind, provider: VQJourneyProvider()) { entry in
            VQJourneyEntryView(entry: entry)
        }
        .configurationDisplayName("My Qur’an Journey")
        .description("Your days with the Qur’an, 7-day activity dots, daily goal, and next milestone.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

@main
struct VideoQuranWidgetBundle: WidgetBundle {
    var body: some Widget {
        VQPrayerTimesWidget()
        VQTodayWidget()
        VQNextPrayerWidget()
        VQRecitationsWidget()
        VQDailyAyahWidget()
        VQJourneyWidget()
    }
}
