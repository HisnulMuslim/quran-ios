//
//  VQQuranRepository.swift
//  VideoQuran
//
//  Port of ReelsQuranRepository: surah metadata, Madani page layout and ayah text
//  (Arabic + one translation with footnotes).
//

import AppDependencies
import Foundation
import QuranKit
import QuranText
import QuranTextKit

/// A piece of translation text: plain text or a footnote marker with its note.
enum VQTranslationSegment: Hashable {
    case text(String)
    case footnote(number: Int, note: String)
}

struct VQAyah: Identifiable, Hashable {
    let number: AyahNumber
    let arabic: String
    let segments: [VQTranslationSegment]

    var id: AyahNumber { number }

    /// Translation without footnotes (search, share, copy).
    var translation: String? {
        let text = segments.compactMap { segment -> String? in
            if case .text(let value) = segment { return value }
            return nil
        }.joined()
        return text.isEmpty ? nil : text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var arabicWithMarker: String { VQArabic.withEndMarker(arabic, ayah: number.ayah) }
}

struct VQSurahInfo: Identifiable, Hashable {
    let sura: Sura
    let juz: Int
    let ayahCount: Int

    var id: Int { sura.suraNumber }
    var number: Int { sura.suraNumber }
    var name: String { VQSurahNames.english(number) }
    var arabicName: String { VQSurahNames.arabic(number) }
    var revelation: String { sura.isMakki ? "Makki" : "Madani" }
}

extension Sura {
    var vqName: String { VQSurahNames.english(suraNumber) }
    var vqArabicName: String { VQSurahNames.arabic(suraNumber) }
}

extension AyahNumber {
    /// `Al-Kahf • 18:10`
    var vqReference: String { "\(sura.vqName) • \(sura.suraNumber):\(ayah)" }
}

actor VQQuranRepository {
    static let shared = VQQuranRepository()

    nonisolated let quran = VQContainer.quran
    nonisolated static let pageCount = 604

    nonisolated var surahs: [VQSurahInfo] {
        quran.suras.map { sura in
            VQSurahInfo(sura: sura, juz: sura.page.startJuz.juzNumber, ayahCount: sura.verses.count)
        }
    }

    private let textService = VQContainer.shared.textDataService()

    func ayahs(_ verses: [AyahNumber], translationId: Int?) async throws -> [VQAyah] {
        let translation = await VQTranslationCatalog.shared.activeTranslation(id: translationId)
        let texts = try await textService.textForVerses(verses, translations: translation.map { [$0] } ?? [])
        return verses.map { verse in
            let text = texts[verse]
            return VQAyah(
                number: verse,
                arabic: text?.arabicText ?? "",
                segments: text?.translations.first.map(Self.segments) ?? []
            )
        }
    }

    func ayahs(of sura: Sura, translationId: Int?) async throws -> [VQAyah] {
        try await ayahs(sura.verses, translationId: translationId)
    }

    func ayahs(onPage pageNumber: Int, translationId: Int?) async throws -> [VQAyah] {
        guard let page = page(pageNumber) else { return [] }
        return try await ayahs(page.verses, translationId: translationId)
    }

    // MARK: - Lookup

    nonisolated func page(_ number: Int) -> Page? {
        quran.pages.first { $0.pageNumber == number }
    }

    nonisolated func verse(sura: Int, ayah: Int) -> AyahNumber? {
        AyahNumber(quran: quran, sura: sura, ayah: ayah)
    }

    nonisolated func verses(sura: Int, from start: Int, to end: Int) -> [AyahNumber] {
        guard let first = verse(sura: sura, ayah: start) else { return [] }
        let last = verse(sura: sura, ayah: max(start, end)) ?? first.sura.lastVerse
        return first.array(to: last)
    }

    // MARK: - Translation segments

    private static func segments(_ text: TranslationText) -> [VQTranslationSegment] {
        switch text {
        case .reference(let verse):
            return [.text("(See \(verse.sura.suraNumber):\(verse.ayah))")]
        case .string(let string):
            var result: [VQTranslationSegment] = []
            var cursor = string.text.startIndex
            for (index, range) in string.footnoteRanges.sorted(by: { $0.lowerBound < $1.lowerBound }).enumerated() {
                if cursor < range.lowerBound {
                    result.append(.text(String(string.text[cursor ..< range.lowerBound])))
                }
                let note = index < string.footnotes.count ? String(string.footnotes[index]) : String(string.text[range])
                result.append(.footnote(number: index + 1, note: cleanFootnote(note)))
                cursor = range.upperBound
            }
            if cursor < string.text.endIndex {
                result.append(.text(String(string.text[cursor...])))
            }
            return result
        }
    }

    private static func cleanFootnote(_ note: String) -> String {
        note.trimmingCharacters(in: CharacterSet(charactersIn: "[] ").union(.whitespacesAndNewlines))
    }
}
