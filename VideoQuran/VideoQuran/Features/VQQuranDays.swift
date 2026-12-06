//
//  VQQuranDays.swift
//  VideoQuran
//
//  "Days with the Qur'an": a count that never resets (no streaks). A day counts when the reader
//  spends a minute with the Qur'an (My Qur'an Journal), finishes a Reading Plan block, recites
//  Before Sleep or Al-Kahf on Friday. Plus the end-of-day moment: "Alhamdulillah", the week,
//  a closing ayah and "Which ayah stayed with you?" leading into the Share Studio.
//

import QuranKit
import QuranViewFeature
import SwiftUI

@MainActor
final class VQQuranDays: ObservableObject {
    static let shared = VQQuranDays()

    /// Journal seconds that make a day count on their own.
    static let journalThresholdSeconds = 60
    static let consistencyHadith = "“The most beloved deeds to Allah are the most consistent, even if small.” · Bukhari 6464, Muslim 783"

    private let defaults = UserDefaults.standard
    private let key = "vq.quranDays"

    @Published private(set) var markedDays: Set<String>
    /// Surahs read or listened to, per day (kept 60 days) and ever.
    @Published private(set) var surahLog: [String: [Int]]
    @Published private(set) var surahsEver: Set<Int>
    /// Hasanat estimated for Reading Plan pages read, per day (Tirmidhi 2910).
    @Published private(set) var hasanatLog: [String: Int]
    /// "Which ayah stayed with you?" answers: date key → "sura:ayah", for the monthly recap.
    @Published private(set) var keptAyahs: [String: String]

    private init() {
        markedDays = Set((defaults.string(forKey: key) ?? "").split(separator: ",").map(String.init))
        surahLog = defaults.dictionary(forKey: "vq.surahLog") as? [String: [Int]] ?? [:]
        surahsEver = Set(defaults.array(forKey: "vq.surahsEver") as? [Int] ?? [])
        hasanatLog = defaults.dictionary(forKey: "vq.hasanatLog") as? [String: Int] ?? [:]
        keptAyahs = defaults.dictionary(forKey: "vq.keptAyahs") as? [String: String] ?? [:]
    }

    func keepAyah(_ verse: AyahNumber, date: Date = Date()) {
        keptAyahs[VQKhatmahEngine.dateKey(date)] = "\(verse.sura.suraNumber):\(verse.ayah)"
        let cutoff = VQKhatmahEngine.addDays(VQKhatmahEngine.dateKey(date), -400)
        keptAyahs = keptAyahs.filter { $0.key >= cutoff }
        defaults.set(keptAyahs, forKey: "vq.keptAyahs")
    }

    /// Ayahs kept in a month ("2026-12"), most recent first.
    func keptAyahs(monthPrefix: String) -> [AyahNumber] {
        keptAyahs.filter { $0.key.hasPrefix(monthPrefix) }.sorted { $0.key > $1.key }.compactMap { entry in
            let parts = entry.value.split(separator: ":").compactMap { Int($0) }
            return parts.count == 2 ? VQQuranRepository.shared.verse(sura: parts[0], ayah: parts[1]) : nil
        }
    }

    // MARK: Journey records

    func recordSurah(_ sura: Int, date: Date = Date()) {
        guard (1 ... 114).contains(sura) else { return }
        let today = VQKhatmahEngine.dateKey(date)
        if !surahsEver.contains(sura) {
            surahsEver.insert(sura)
            defaults.set(surahsEver.sorted(), forKey: "vq.surahsEver")
        }
        guard !(surahLog[today] ?? []).contains(sura) else { return }
        surahLog[today, default: []].append(sura)
        let cutoff = VQKhatmahEngine.addDays(today, -60)
        surahLog = surahLog.filter { $0.key >= cutoff }
        defaults.set(surahLog, forKey: "vq.surahLog")
    }

    func recordPage(_ page: Int) {
        guard let verses = VQQuranRepository.shared.page(page)?.verses else { return }
        for sura in Set(verses.map(\.sura.suraNumber)) { recordSurah(sura) }
    }

    /// Reading Plan pages read now: their surahs, and their hasanat estimate.
    func recordPlanPages(_ pages: ClosedRange<Int>) {
        for page in pages { recordPage(page) }
        guard let hasanat = VQHasanat.shared.hasanat(pages: pages), hasanat > 0 else { return }
        hasanatLog[VQKhatmahEngine.dateKey(Date()), default: 0] += hasanat
        defaults.set(hasanatLog, forKey: "vq.hasanatLog")
    }

    func hasanat(lastDays days: Int?) -> Int {
        guard let days else { return hasanatLog.values.reduce(0, +) }
        let cutoff = VQKhatmahEngine.addDays(VQKhatmahEngine.dateKey(), -(days - 1))
        return hasanatLog.filter { $0.key >= cutoff }.values.reduce(0, +)
    }

    /// Surahs logged on a specific date key ("yyyy-MM-dd").
    func surahs(onDateKey key: String) -> [Int] {
        surahLog[key] ?? []
    }

    /// Surahs touched in the last `days` days, most recent first.
    func surahs(lastDays days: Int) -> [Int] {
        let cutoff = VQKhatmahEngine.addDays(VQKhatmahEngine.dateKey(), -(days - 1))
        var seen: [Int] = []
        for key in surahLog.keys.sorted(by: >) where key >= cutoff {
            for sura in surahLog[key] ?? [] where !seen.contains(sura) { seen.append(sura) }
        }
        return seen
    }

    func clearJourney() {
        surahLog = [:]
        surahsEver = []
        hasanatLog = [:]
        keptAyahs = [:]
        markedDays = []
        for key in ["vq.surahLog", "vq.surahsEver", "vq.hasanatLog", "vq.keptAyahs", key] { defaults.removeObject(forKey: key) }
    }

    func markToday(_ date: Date = Date()) {
        let today = VQKhatmahEngine.dateKey(date)
        guard !markedDays.contains(today) else { return }
        markedDays.insert(today)
        defaults.set(markedDays.sorted().joined(separator: ","), forKey: key)
    }

    /// Every day that counts: marked days plus Journal days with at least a minute.
    var allDays: Set<String> {
        let journal = RecitationMilestoneTracker.shared.journalDailySeconds
            .filter { $0.value >= Self.journalThresholdSeconds }.keys
        return markedDays.union(journal)
    }

    func counts(_ date: Date) -> Bool { allDays.contains(VQKhatmahEngine.dateKey(date)) }

    var totalDays: Int { allDays.count }

    /// "2026-12" prefix of a date key.
    static func monthPrefix(_ date: Date) -> String { String(VQKhatmahEngine.dateKey(date).prefix(7)) }

    var daysThisMonth: Int {
        let prefix = Self.monthPrefix(Date())
        return allDays.filter { $0.hasPrefix(prefix) }.count
    }

    /// Counted days in the rolling last `lastDays` days (inclusive of today).
    func daysInLast(_ lastDays: Int) -> Int {
        let cutoff = VQKhatmahEngine.addDays(VQKhatmahEngine.dateKey(), -max(0, lastDays - 1))
        return allDays.filter { $0 >= cutoff }.count
    }

    /// The month with the most days, e.g. ("Ramadan 1447", 29) — Hijri months, as worship is counted.
    var bestMonth: (label: String, days: Int)? {
        let hijri = Calendar(identifier: .islamicUmmAlQura)
        let formatter = DateFormatter()
        formatter.calendar = hijri
        formatter.locale = Locale(identifier: "en")
        formatter.dateFormat = "MMMM y"
        var byMonth: [String: Int] = [:]
        for key in allDays {
            guard let date = VQKhatmahEngine.date(fromKey: key) else { continue }
            byMonth[formatter.string(from: date), default: 0] += 1
        }
        return byMonth.max { $0.value < $1.value }.map { ($0.key, $0.value) }
    }

    /// This week, Monday to Sunday.
    func week(now: Date = Date()) -> [(date: Date, counts: Bool, isToday: Bool)] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let days = allDays
        return (0 ..< 7).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            return (date, days.contains(VQKhatmahEngine.dateKey(date)), calendar.isDate(date, inSameDayAs: now))
        }
    }
}

// MARK: - Week dots

struct VQWeekDots: View {
    @ObservedObject private var days = VQQuranDays.shared
    @ObservedObject private var journal = RecitationMilestoneTracker.shared
    @Environment(\.vq) private var vq
    var compact = false

    var body: some View {
        let _ = journal.journalDailySeconds.count // refresh when the Journal adds a day
        HStack(spacing: compact ? 6 : 10) {
            ForEach(days.week(), id: \.date) { day in
                VStack(spacing: 3) {
                    Text(day.date.formatted(.dateTime.weekday(.narrow)))
                        .font(.system(size: compact ? 9 : 11, weight: .semibold))
                        .foregroundStyle(day.isToday ? vq.textPrimary : vq.textSecondary)
                    ZStack {
                        Circle().fill(day.counts ? vqGold : vq.pillBg)
                        if day.counts {
                            Image(systemName: "checkmark").font(.system(size: compact ? 8 : 10, weight: .bold)).foregroundStyle(hex(0x07221C))
                        }
                    }
                    .frame(width: compact ? 18 : 26, height: compact ? 18 : 26)
                    .overlay(Circle().stroke(day.isToday ? vq.activeBorder : .clear, lineWidth: 1.5))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(day.date.formatted(.dateTime.weekday(.wide))): \(day.counts ? "with the Qur’an" : "not yet")")
            }
        }
    }
}

// MARK: - End of the day's reading

/// Shown when a Reading Plan block is read in the reader (with Next Block), and once when the
/// day's blocks are all done (with a closing ayah).
struct VQDayCompleteSheet: View {
    let verses: [AyahNumber]
    var block: VQBlockComplete?

    @ObservedObject private var days = VQQuranDays.shared
    @EnvironmentObject private var settings: VQSettings
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss
    @State private var closing: VQAyah?
    @State private var ayahs: [VQAyah] = []

    /// Closing ayahs, rotated by day: 29:69, 13:28, 94:5–6 (5), 2:152.
    private static let closingVerses: [(Int, Int)] = [(29, 69), (13, 28), (94, 5), (2, 152)]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "book.pages.fill").font(.system(size: 40)).foregroundStyle(vqGold).padding(.top, 6)
                        Text("Alhamdulillah").font(.largeTitle.weight(.bold)).foregroundStyle(vq.textPrimary)
                        if let block {
                            Text(block.title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.isDark ? vqGold : hex(0x8A6A1F))
                        }
                        Text(days.daysThisMonth == 1 ? "Your first day with the Qur’an this month" : "\(days.daysThisMonth) days with the Qur’an this month")
                            .font(.headline).foregroundStyle(vq.textSecondary).multilineTextAlignment(.center)
                        VQWeekDots().padding(.top, 4)
                        Text(VQQuranDays.consistencyHadith).font(.caption).foregroundStyle(vq.textSecondary)
                            .multilineTextAlignment(.center).padding(.top, 4)
                        // The intention written before the plan, shown back on the day's finish.
                        if let intention = VQPlanIntention.active {
                            Text("You started this: “\(intention)”")
                                .font(.subheadline).italic().foregroundStyle(vq.isDark ? vqGold : hex(0x8A6A1F))
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)

                if let closing {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(closing.arabic).font(.title3).frame(maxWidth: .infinity, alignment: .trailing)
                                .environment(\.layoutDirection, .rightToLeft).foregroundStyle(vq.textPrimary)
                            if let translation = closing.translation {
                                Text(translation).font(.subheadline).foregroundStyle(vq.textSecondary)
                            }
                            Text(closing.number.vqReference).font(.caption.weight(.semibold)).foregroundStyle(vqGold)
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(vq.card)
                }

                if !ayahs.isEmpty {
                    Section {
                        ForEach(ayahs) { ayah in
                            Button { share(ayah) } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(ayah.arabic).font(.body).lineLimit(2)
                                        .frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(vq.textPrimary)
                                    if let translation = ayah.translation {
                                        Text(translation).font(.caption).lineLimit(2).foregroundStyle(vq.textSecondary)
                                    }
                                    Text(ayah.number.vqReference).font(.caption2.weight(.semibold)).foregroundStyle(vq.textSecondary)
                                }
                            }
                        }
                    } header: {
                        Text("Which ayah stayed with you?")
                    } footer: {
                        Text("Tap it to share as a video. “Whoever guides to good gets a reward like the one who does it” · Muslim 1893")
                    }
                    .listRowBackground(vq.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                if let page = block?.nextPage {
                    ToolbarItem(placement: .bottomBar) {
                        Button {
                            dismiss()
                            VQRouter.shared.readerJumpPage = page
                        } label: {
                            Label("Next Block", systemImage: "arrow.right").font(.headline)
                        }
                        .buttonStyle(.borderedProminent).tint(hex(0x0E5A47))
                    }
                }
            }
        }
        .task { await load() }
        .presentationDetents([.large])
    }

    private func load() async {
        let repository = VQQuranRepository.shared
        let dayIndex = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        let (sura, ayah) = Self.closingVerses[dayIndex % Self.closingVerses.count]
        if block == nil, let verse = repository.verse(sura: sura, ayah: ayah) {
            closing = try? await repository.ayahs([verse], translationId: settings.activeTranslationId).first
        }
        ayahs = (try? await repository.ayahs(Array(verses.prefix(300)), translationId: settings.activeTranslationId)) ?? []
    }

    private func share(_ ayah: VQAyah) {
        VQQuranDays.shared.keepAyah(ayah.number)
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450)) // let the sheet close before the studio opens
            VQShare.present(verses: [ayah.number], asVideo: true)
        }
    }
}
