//
//  VQSearchEngine.swift
//  VideoQuran
//
//  Port of ReelsSearchEngine: surah name/number, verse keys like `2:255`, and
//  full-text search over the active translation.
//

import Foundation
import QuranKit

enum VQSearchResult: Identifiable, Hashable {
    case surah(VQSurahInfo)
    case verse(AyahNumber, snippet: String)

    var id: String {
        switch self {
        case .surah(let info): "s\(info.number)"
        case .verse(let verse, _): "v\(verse.sura.suraNumber):\(verse.ayah)"
        }
    }
}

actor VQSearchEngine {
    static let shared = VQSearchEngine()

    private var cachedTranslationId: Int?
    private var cachedAyahs: [VQAyah] = []

    func search(_ rawQuery: String, translationId: Int?) async -> [VQSearchResult] {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        let repository = VQQuranRepository.shared
        var results: [VQSearchResult] = []

        // Verse key: 2:255, 2 255, 2.255
        let parts = query.split(whereSeparator: { ":. ".contains($0) }).compactMap { Int($0) }
        if parts.count == 2, let verse = repository.verse(sura: parts[0], ayah: parts[1]) {
            results.append(.verse(verse, snippet: ""))
        }

        let surahs = repository.surahs
        if let number = Int(query), (1 ... 114).contains(number) {
            results.append(.surah(surahs[number - 1]))
        } else if query.count >= 2 {
            let folded = Self.fold(query)
            results += surahs
                .filter { Self.fold($0.name).contains(folded) }
                .map(VQSearchResult.surah)
        }

        if query.count >= 3, Int(query) == nil, parts.count != 2 {
            results += await translationMatches(query, translationId: translationId)
        }
        return results
    }

    private func translationMatches(_ query: String, translationId: Int?) async -> [VQSearchResult] {
        if cachedTranslationId != translationId || cachedAyahs.isEmpty {
            let all = VQContainer.quran.verses
            cachedAyahs = (try? await VQQuranRepository.shared.ayahs(all, translationId: translationId)) ?? []
            cachedTranslationId = translationId
        }
        let folded = Self.fold(query)
        var matches: [VQSearchResult] = []
        for ayah in cachedAyahs {
            let haystack = ayah.translation ?? ayah.arabic
            if Self.fold(haystack).contains(folded) {
                matches.append(.verse(ayah.number, snippet: haystack))
                if matches.count >= 50 { break }
            }
        }
        return matches
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "'", with: "")
    }
}
