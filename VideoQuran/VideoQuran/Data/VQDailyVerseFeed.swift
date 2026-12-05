//
//  VQDailyVerseFeed.swift
//  VideoQuran
//
//  Port of ReelsDailyVerseCatalog + ForYouReelsCatalog: the bundled/remote `daily_verses.json`
//  drives the Daily Verse card and the Preview feed.
//

import Foundation
import SwiftUI
import VLogging

struct VQVerseEntry: Identifiable, Hashable, Decodable {
    let sura: Int
    let startAyah: Int
    let endAyah: Int
    let tag: String?
    let backgroundId: String?
    let qariId: Int?

    var id: String { "\(tag ?? "all")_\(sura)_\(startAyah)_\(endAyah)" }
    var reference: String { startAyah == endAyah ? "\(sura):\(startAyah)" : "\(sura):\(startAyah)–\(endAyah)" }
}

enum VQFeedTopic: String, CaseIterable, Identifiable {
    case all, mercy, patience, dua, short
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: "All"
        case .mercy: "Mercy"
        case .patience: "Sabr & Peace"
        case .dua: "Dua & Tawbah"
        case .short: "Short Surahs"
        }
    }

    /// Mirrors ForYouTopic.fromTag.
    static func from(tag: String?) -> VQFeedTopic {
        switch tag?.trimmingCharacters(in: .whitespaces).lowercased() {
        case "mercy", "rahmah": .mercy
        case "patience", "sabr", "peace", "sabr_peace": .patience
        case "dua", "prayer", "tawbah", "dua_tawbah": .dua
        case "short", "shorts", "short_surahs", "short-surahs": .short
        default: .all
        }
    }
}

@MainActor
final class VQDailyVerseFeed: ObservableObject {
    static let shared = VQDailyVerseFeed()

    @Published private(set) var feed: Feed

    struct Feed: Decodable {
        let version: Int?
        let cacheTtlHours: Int?
        let pinned: VQVerseEntry?
        let schedule: [String: VQVerseEntry]?
        let preview: [VQVerseEntry]?
        let verses: [VQVerseEntry]?

        static let empty = Feed(version: nil, cacheTtlHours: nil, pinned: nil, schedule: nil, preview: nil, verses: nil)
    }

    private let cacheURL = VQConstants.databasesURL.appendingPathComponent("daily_verses.json")
    private let lastFetchKey = "vq.dailyVerses.lastFetch"

    private init() {
        let candidates = [cacheURL, Bundle.main.url(forResource: "daily_verses", withExtension: "json")].compactMap { $0 }
        feed = candidates.lazy
            .compactMap { try? Data(contentsOf: $0) }
            .compactMap { try? JSONDecoder().decode(Feed.self, from: $0) }
            .first ?? .empty
    }

    /// Today's verse: pinned > Friday schedule > deterministic day-of-year pick.
    var todaysVerse: VQVerseEntry? { verse(for: Date()) }

    /// The Jumu'ah card (VQFriday) takes over Friday's Al-Kahf reminder while it is on.
    private var fridayCardOn: Bool { UserDefaults.standard.object(forKey: "vq.friday.enabled") as? Bool ?? true }

    func verse(for date: Date) -> VQVerseEntry? {
        if let pinned = feed.pinned { return pinned }
        let calendar = Calendar.current
        if !fridayCardOn, calendar.component(.weekday, from: date) == 6, let friday = feed.schedule?["friday"] {
            return friday
        }
        guard let verses = feed.verses, !verses.isEmpty else { return feed.preview?.first }
        let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        return verses[(day - 1) % verses.count]
    }

    /// Card label, matching Android's reels_friday_reminder / featured_verse / daily_verse.
    var todaysLabel: String {
        if feed.pinned != nil { return "FEATURED" }
        if !fridayCardOn, Calendar.current.component(.weekday, from: Date()) == 6, feed.schedule?["friday"] != nil {
            return "FRIDAY REMINDER"
        }
        return "DAILY VERSE"
    }

    func previewEntries(topic: VQFeedTopic) -> [VQVerseEntry] {
        let all = feed.preview ?? feed.verses ?? []
        guard topic != .all else { return all }
        return all.filter { VQFeedTopic.from(tag: $0.tag) == topic }
    }

    func randomVerse() -> VQVerseEntry? {
        (feed.verses ?? feed.preview)?.randomElement()
    }

    func refreshIfNeeded() async {
        let ttl = TimeInterval((feed.cacheTtlHours ?? 24) * 3600)
        let last = UserDefaults.standard.double(forKey: lastFetchKey)
        guard Date().timeIntervalSince1970 - last > ttl else { return }

        let url = VQConstants.apiBase.appendingPathComponent("daily_verses.json")
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }
            let decoded = try JSONDecoder().decode(Feed.self, from: data)
            feed = decoded
            try? data.write(to: cacheURL, options: .atomic)
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastFetchKey)
        } catch {
            logger.warning("VideoQuran: daily verse refresh failed: \(error)")
        }
    }
}
