//
//  SalahTimesWidgets.swift
//  SalahTimesWidgets
//

import SwiftUI
import WidgetKit

private var systemIs24Hour: Bool {
    let fmt = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
    return !fmt.contains("a")
}

// MARK: - Widget 1: Prayer Times (Bands)

struct SalahPrayerTimesEntry: TimelineEntry {
    let date: Date
    let state: SalahWidgetScheduleState
}

struct SalahPrayerTimesProvider: TimelineProvider {
    func placeholder(in context: Context) -> SalahPrayerTimesEntry { entry(at: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (SalahPrayerTimesEntry) -> Void) {
        completion(entry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SalahPrayerTimesEntry>) -> Void) {
        let snapshot = SalahWidgetSnapshot.load()
        let now = Date()
        let changes = SalahWidgetScheduleState.changeDates(snapshot, from: now)
        let entries = ([now] + changes).map { SalahPrayerTimesEntry(date: $0, state: .make(snapshot, at: $0)) }
        completion(Timeline(entries: entries, policy: .after(changes.last ?? now.addingTimeInterval(6 * 3600))))
    }

    private func entry(at date: Date) -> SalahPrayerTimesEntry {
        SalahPrayerTimesEntry(date: date, state: .make(SalahWidgetSnapshot.load(), at: date))
    }
}

struct SalahPrayerTimesEntryView: View {
    let entry: SalahPrayerTimesEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        SalahPrayerTimesWidgetView(
            state: entry.state,
            size: family == .systemMedium ? .medium : .large,
            is24Hour: systemIs24Hour
        )
        .widgetURL(SalahWidgetConfig.prayersURL)
        .containerBackground(for: .widget) {
            SalahWidgetPalette.backgroundView(for: entry.state.snapshot.widgetTheme)
        }
    }
}

struct SalahPrayerTimesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SalahWidgetConfig.prayerTimesKind, provider: SalahPrayerTimesProvider()) { entry in
            SalahPrayerTimesEntryView(entry: entry)
        }
        .configurationDisplayName("Prayer Times")
        .description("Full daily prayer schedule with Hijri date, highlighted bands, and live countdown.")
        .supportedFamilies([.systemLarge, .systemMedium])
        .contentMarginsDisabled()
    }
}

// MARK: - Widget 2: Small Upcoming Salah

struct SalahUpcomingEntryView: View {
    let entry: SalahPrayerTimesEntry

    var body: some View {
        SalahUpcomingWidgetView(state: entry.state, is24Hour: systemIs24Hour)
            .widgetURL(SalahWidgetConfig.prayersURL)
            .containerBackground(for: .widget) {
                SalahWidgetPalette.backgroundView(for: entry.state.snapshot.widgetTheme)
            }
    }
}

struct SalahUpcomingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SalahWidgetConfig.upcomingKind, provider: SalahPrayerTimesProvider()) { entry in
            SalahUpcomingEntryView(entry: entry)
        }
        .configurationDisplayName("Upcoming Salah")
        .description("Compact widget showing only the next prayer time and live countdown.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

// MARK: - Widget 3: Small Hijri & Gregorian Date + Big Time

struct SalahDateTimeEntry: TimelineEntry {
    let date: Date
    let snapshot: SalahWidgetSnapshot
}

struct SalahDateTimeProvider: TimelineProvider {
    func placeholder(in context: Context) -> SalahDateTimeEntry {
        SalahDateTimeEntry(date: Date(), snapshot: SalahWidgetSnapshot.load())
    }

    func getSnapshot(in context: Context, completion: @escaping (SalahDateTimeEntry) -> Void) {
        completion(SalahDateTimeEntry(date: Date(), snapshot: SalahWidgetSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SalahDateTimeEntry>) -> Void) {
        let snapshot = SalahWidgetSnapshot.load()
        let cal = Calendar.current
        let now = Date()
        let startMinute = cal.date(
            bySetting: .second,
            value: 0,
            of: now
        ) ?? now
        var entries: [SalahDateTimeEntry] = [SalahDateTimeEntry(date: now, snapshot: snapshot)]
        for offset in 1 ... 180 {
            if let entryDate = cal.date(byAdding: .minute, value: offset, to: startMinute), entryDate > now {
                entries.append(SalahDateTimeEntry(date: entryDate, snapshot: snapshot))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct SalahDateTimeEntryView: View {
    let entry: SalahDateTimeEntry

    var body: some View {
        SalahDateTimeWidgetView(
            date: entry.date,
            snapshot: entry.snapshot,
            is24Hour: systemIs24Hour
        )
        .widgetURL(SalahWidgetConfig.calendarURL)
        .containerBackground(for: .widget) {
            SalahWidgetPalette.backgroundView(for: entry.snapshot.widgetTheme)
        }
    }
}

struct SalahDateTimeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SalahWidgetConfig.dateTimeKind, provider: SalahDateTimeProvider()) { entry in
            SalahDateTimeEntryView(entry: entry)
        }
        .configurationDisplayName("Date & Time")
        .description("Compact live clock with Hijri and Gregorian dates.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

// MARK: - Bundle

@main
struct SalahTimesWidgetBundle: WidgetBundle {
    var body: some Widget {
        SalahPrayerTimesWidget()
        SalahUpcomingWidget()
        SalahDateTimeWidget()
    }
}
