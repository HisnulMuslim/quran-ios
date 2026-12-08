//
//  VQMotivation.swift
//  VideoQuran
//
//  The motivation layer on top of the Reading Plan: hasanat estimates (Tirmidhi 2910), the next
//  landmark ahead ("2 pages to Ayat al-Kursi") and short lines calculated from the user's own plan
//  ("4 pages after each Salah = 1 Juz' a day"). Every number comes from the real plan or text.
//

import Foundation
import QuranKit

// MARK: - Hasanat (Tirmidhi 2910)

/// Letter counts per ayah and hasanat estimates.
///
/// "Whoever reads a letter from the Book of Allah gets a good deed, and a good deed is multiplied by
/// ten. I don't say Alif-Lam-Mim is a letter; Alif is a letter, Lam is a letter and Mim is a letter."
/// (Tirmidhi 2910). Letters are counted as written in the Uthmani mushaf, without vowel marks or
/// small Quranic signs (the small dagger alif is a sign, so it is not counted). The result is shown
/// as an estimate (≈): the reward is Allah's, and He multiplies it for whom He wills (2:261).
@MainActor
final class VQHasanat: ObservableObject {
    static let shared = VQHasanat()

    /// On by default; the user can hide it in My Qur'an Journal.
    static let showKey = "vq.showHasanat"
    static let hadithReference = "Tirmidhi 2910"
    static let hadithText = "“Whoever reads a letter from the Book of Allah gets a good deed, and a good deed is multiplied by ten. I don’t say Alif-Lam-Mim is a letter; Alif is a letter, Lam is a letter and Mim is a letter.”"

    @Published private(set) var isReady = false

    private var counts: [AyahNumber: Int] = [:]
    private var loading = false

    private init() {}

    /// Loads the bundled letter counts (VideoQuran/scripts/generate_letter_counts.py, from the same
    /// Uthmani text the app shows), one per ayah in mushaf order.
    func load() {
        guard !isReady, !loading else { return }
        loading = true
        let verses = VQQuranRepository.shared.quran.verses
        Task {
            let values: [Int] = await Task.detached {
                guard let url = Bundle.main.url(forResource: "letter_counts", withExtension: "json"),
                      let data = try? Data(contentsOf: url) else { return [] }
                return (try? JSONDecoder().decode([Int].self, from: data)) ?? []
            }.value
            loading = false
            guard values.count == verses.count else { return }
            counts = Dictionary(uniqueKeysWithValues: zip(verses, values))
            isReady = true
        }
        // The first version counted on device and cached the result here.
        let old = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("letter_counts_v1.json")
        try? FileManager.default.removeItem(at: old)
    }

    func letters(_ verse: AyahNumber) -> Int? { counts[verse] }

    func hasanat(verses: [AyahNumber]) -> Int? {
        guard isReady, !verses.isEmpty else { return nil }
        return verses.reduce(0) { $0 + (counts[$1] ?? 0) } * 10
    }

    func hasanat(pages: ClosedRange<Int>) -> Int? {
        let repository = VQQuranRepository.shared
        let verses = pages.flatMap { repository.page($0)?.verses ?? [] }
        return hasanat(verses: verses)
    }

    nonisolated static func format(_ value: Int) -> String {
        value.formatted(.number.locale(Locale(identifier: "en")))
    }
}

// MARK: - Landmarks

/// A meaningful place in the Qur'an the reader is heading towards.
struct VQLandmark: Equatable {
    let title: String
    /// The page that has to be read to reach it.
    let page: Int
    /// Named places beat plain Juz' starts on the same page.
    let isNamed: Bool
}

enum VQMilestones {
    /// Named landmarks plus every Juz' start, sorted by page.
    static let all: [VQLandmark] = {
        let repository = VQQuranRepository.shared
        func page(_ sura: Int, _ ayah: Int) -> Int? { repository.verse(sura: sura, ayah: ayah)?.page.pageNumber }
        let named: [(String, Int, Int)] = [
            ("Ayat al-Kursi", 2, 255),
            ("the end of Al-Baqarah", 2, 286),
            ("the end of Al ‘Imran", 3, 200),
            ("Surah Yusuf", 12, 1),
            ("Surah Al-Isra", 17, 1),
            ("Surah Al-Kahf", 18, 1),
            ("Surah Maryam", 19, 1),
            ("Surah As-Sajdah", 32, 1),
            ("Surah Ya-Sin", 36, 1),
            ("Surah Al-Fath", 48, 1),
            ("Surah Ar-Rahman", 55, 1),
            ("Surah Al-Waqi’ah", 56, 1),
            ("Surah Al-Jumu‘ah", 62, 1),
            ("Surah Al-Mulk", 67, 1),
            ("Juz’ ‘Amma", 78, 1),
            ("the end of the Qur’an", 114, 6),
        ]
        var result = named.compactMap { title, sura, ayah in page(sura, ayah).map { VQLandmark(title: title, page: $0, isNamed: true) } }
        result.append(VQLandmark(title: "a quarter of the Qur’an", page: VQKhatmahEngine.totalPages / 4, isNamed: true))
        result.append(VQLandmark(title: "the halfway point of the Qur’an", page: VQKhatmahEngine.totalPages / 2, isNamed: true))
        for juz in repository.quran.juzs where juz.juzNumber > 1 && juz.juzNumber != 30 {
            result.append(VQLandmark(title: "Juz’ \(juz.juzNumber)", page: juz.page.pageNumber, isNamed: false))
        }
        return result.sorted { $0.page != $1.page ? $0.page < $1.page : $0.isNamed && !$1.isNamed }
    }()

    /// The first landmark on or after `page`, the next page to read.
    static func next(from page: Int) -> VQLandmark? {
        all.first { $0.page >= page }
    }

    /// "Today you reach Ayat al-Kursi" / "6 pages to Juz’ 4 · ~2 days".
    static func line(for day: VQKhatmahDay) -> String? {
        guard !day.plan.isPaused, !day.plan.justCompletedKhatmah,
              let landmark = next(from: max(day.plan.currentPage, 1)) else { return nil }
        if let todayEnd = day.blocks.last?.endPage, !day.isAllTodayDone, landmark.page <= todayEnd {
            return "Today you reach \(landmark.title)"
        }
        let pages = landmark.page - day.plan.currentPage + 1
        let days = Int((Double(pages) / Double(max(1, day.effectivePagesPerDay))).rounded(.up))
        let when = days <= 1 ? "tomorrow" : "~\(days) days"
        return "\(pages) page\(pages == 1 ? "" : "s") to \(landmark.title) · \(when)"
    }
}

// MARK: - Virtues

/// An authentic virtue of a surah or ayah, shown when it falls in the pages being read.
struct VQVirtue {
    let sura: Int
    /// Nil: anywhere in the surah.
    let ayahs: ClosedRange<Int>?
    let line: String

    /// Specific ayahs first, so Ayat al-Kursi wins over Al-Baqarah on the same page.
    static let all: [VQVirtue] = [
        VQVirtue(sura: 2, ayahs: 255 ... 255, line: "Ayat al-Kursi is in these pages: the greatest ayah in the Book of Allah · Muslim 810"),
        VQVirtue(sura: 2, ayahs: 285 ... 286, line: "The last two ayahs of Al-Baqarah: whoever recites them at night, they suffice him · Bukhari 5009"),
        VQVirtue(sura: 18, ayahs: 1 ... 10, line: "The first ten ayahs of Al-Kahf: whoever memorises them is protected from the Dajjal · Muslim 809"),
        VQVirtue(sura: 1, ayahs: nil, line: "Al-Fatihah: the greatest surah in the Qur’an · Bukhari 4474"),
        VQVirtue(sura: 67, ayahs: nil, line: "Al-Mulk: a surah of thirty ayahs that interceded for a man until he was forgiven · Tirmidhi 2891"),
        VQVirtue(sura: 112, ayahs: nil, line: "Al-Ikhlas is equal to a third of the Qur’an · Bukhari 5013"),
        VQVirtue(sura: 113, ayahs: nil, line: "Al-Falaq and An-Nas: ayahs the like of which have never been seen · Muslim 814"),
        VQVirtue(sura: 114, ayahs: nil, line: "Al-Falaq and An-Nas: ayahs the like of which have never been seen · Muslim 814"),
        VQVirtue(sura: 2, ayahs: nil, line: "Shaytan flees from the house in which Surah Al-Baqarah is recited · Muslim 780"),
        VQVirtue(sura: 3, ayahs: nil, line: "Al-Baqarah and Al ‘Imran come on the Day of Resurrection like two clouds shading their companions · Muslim 804"),
        VQVirtue(sura: 17, ayahs: nil, line: "The Prophet ﷺ would not sleep until he recited Al-Isra and Az-Zumar · Tirmidhi 2920"),
        VQVirtue(sura: 39, ayahs: nil, line: "The Prophet ﷺ would not sleep until he recited Al-Isra and Az-Zumar · Tirmidhi 2920"),
        VQVirtue(sura: 32, ayahs: nil, line: "As-Sajdah: the Prophet ﷺ used to recite it in Fajr on Friday · Bukhari 891"),
        VQVirtue(sura: 48, ayahs: nil, line: "Al-Fath: “A surah was revealed to me tonight that is dearer to me than all the sun rises upon” · Bukhari 4177"),
        VQVirtue(sura: 62, ayahs: nil, line: "Al-Jumu‘ah: the Prophet ﷺ used to recite it in the Friday prayer · Muslim 877"),
    ]

    func contains(_ verse: AyahNumber) -> Bool {
        verse.sura.suraNumber == sura && (ayahs?.contains(verse.ayah) ?? true)
    }

    /// The first virtue found in these pages.
    @MainActor
    static func first(in pages: ClosedRange<Int>) -> VQVirtue? {
        let repository = VQQuranRepository.shared
        let verses = pages.flatMap { repository.page($0)?.verses ?? [] }
        return all.first { virtue in verses.contains(where: virtue.contains) }
    }
}

// MARK: - Plan math

@MainActor
enum VQMotivation {
    nonisolated static let consistencyHadith = "“The most beloved deeds to Allah are the most consistent, even if small.” · Bukhari 6464"

    /// What the chosen pace adds up to, in the spirit of "4 pages after each Salah = 1 Juz' a day".
    nonisolated static func paceLine(pace: VQKhatmahPace, style: VQKhatmahStyle, pagesPerDay: Int, finishLabel: String = "") -> String {
        let total = Double(VQKhatmahEngine.totalPages)
        let perDay = max(1, pagesPerDay)
        let days = Int((total / Double(perDay)).rounded(.up))
        let perYear = Int(365 * Double(perDay) / total)
        let pagesText = "\(perDay) page\(perDay == 1 ? "" : "s")"

        if pace == .targetDate {
            return finishLabel.isEmpty ? "\(pagesText) a day reaches your target" : "\(pagesText) a day = done by \(finishLabel)"
        }
        if pace.isGentle {
            let months = Int((Double(days) / 30.4).rounded())
            return "Just \(pagesText) a day = the whole Qur’an in about \(months) months"
        }
        if style == .fiveSalah, pace.pagesPerSalah > 0 {
            let perSalah = "\(pace.pagesPerSalah) page\(pace.pagesPerSalah == 1 ? "" : "s") after each Salah"
            if perDay == 20 { return "\(perSalah) = 1 Juz’ a day = the whole Qur’an in a month" }
            if perYear >= 2 { return "\(perSalah) = \(perYear) Khatmahs a year" }
            return "\(perSalah) = the whole Qur’an in \(days) days"
        }
        if perDay == 20 { return "1 Juz’ a day = the whole Qur’an in a month" }
        if perYear >= 2 { return "\(pagesText) a day = \(perYear) Khatmahs a year" }
        return "\(pagesText) a day = the whole Qur’an in \(days) days"
    }

    /// Rotating lines for the Home plan card, calculated from today's plan.
    static func lines(for day: VQKhatmahDay, showHasanat: Bool) -> [String] {
        var result = [paceLine(pace: day.plan.pace, style: day.plan.style, pagesPerDay: day.effectivePagesPerDay, finishLabel: day.tentativeFinishLabel)]
        if let block = day.nextPending {
            if let virtue = VQVirtue.first(in: block.resumePage ... block.endPage) { result.append(virtue.line) }
            let pages = block.endPage - block.resumePage + 1
            let minutes = max(1, pages * 2)
            result.append("This block is about \(minutes) minute\(minutes == 1 ? "" : "s") with the Qur’an")
            if showHasanat, let hasanat = VQHasanat.shared.hasanat(pages: block.resumePage ... block.endPage) {
                result.append("≈ \(VQHasanat.format(hasanat)) hasanat in this block · every letter is ten (\(VQHasanat.hadithReference))")
            }
        }
        result.append(consistencyHadith)
        return result
    }

    /// One extra line for a plan reminder: a virtue in its pages, else the hasanat estimate, else the plan math.
    static func reminderLine(for block: VQKhatmahBlock, day: VQKhatmahDay, showHasanat: Bool) -> String {
        let pages = block.resumePage ... max(block.resumePage, block.endPage)
        if let virtue = VQVirtue.first(in: pages) { return virtue.line }
        if showHasanat, let hasanat = VQHasanat.shared.hasanat(pages: pages) {
            return "≈ \(VQHasanat.format(hasanat)) hasanat in these pages · \(VQHasanat.hadithReference)"
        }
        return paceLine(pace: day.plan.pace, style: day.plan.style, pagesPerDay: day.effectivePagesPerDay, finishLabel: day.tentativeFinishLabel)
    }

    /// One line, changing every hour so the card stays fresh without flickering.
    static func line(for day: VQKhatmahDay, showHasanat: Bool, now: Date = Date()) -> String? {
        let all = lines(for: day, showHasanat: showHasanat)
        guard !all.isEmpty else { return nil }
        let calendar = Calendar.current
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: now) ?? 0
        let hour = calendar.component(.hour, from: now)
        return all[(dayOfYear * 24 + hour) % all.count]
    }
}
