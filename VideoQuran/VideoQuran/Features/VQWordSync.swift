//
//  VQWordSync.swift
//  VideoQuran
//
//  Word-by-word highlighting (Android ReelsWordTimingEngine): schema-v2 gapless timing DBs carry
//  per-word timings (`timings.words` = "word:startMs:endMs,…", absolute in the surah file), and
//  the bundled word_alignment.db maps each audio word to Uthmani glyph words.
//

import Foundation
import QuranAudio
import ReciterService
import SQLite3
import SwiftUI

struct VQWordTiming: Equatable {
    let word: Int
    let startMs: Int
    let endMs: Int
}

struct VQAyahWordTimings {
    /// Ayah start in the surah file (`timings.time`).
    let startMs: Int
    let words: [VQWordTiming]
}

enum VQWordSync {
    private static let maxSmoothGapHoldMs = 280
    private static let upstreamPrefix = "https://files.quran.app/hafs/databases/audio/"
    /// Reciters whose upstream gapless DB zip includes schema-v2 `timings.words`.
    static let upstreamWordStems: Set<String> = [
        "idrees_abkar", "minshawi_murattal", "yasser_dussary", "shatri", "husary_muallim",
        "nabil_rifa3i", "tawfeeq_as_sawaigh", "khalid_jalil", "muhammad_al_luhaidan",
    ]

    private static let alignmentURL = Bundle.main.url(forResource: "word_alignment", withExtension: "db")

    // MARK: Timing DB

    static func databaseStem(_ reciter: Reciter) -> String? {
        guard case .gapless(let name) = reciter.audioType else { return nil }
        return name
    }

    static func hasWordTimings(_ dbURL: URL) -> Bool {
        withDatabase(dbURL) { db in
            var hasColumn = false
            query(db, "PRAGMA table_info(timings)") { stmt in
                if text(stmt, 1)?.lowercased() == "words" { hasColumn = true }
            }
            guard hasColumn else { return false }
            var any = false
            query(db, "SELECT 1 FROM timings WHERE words IS NOT NULL AND words != '' LIMIT 1") { _ in any = true }
            return any
        } ?? false
    }

    /// Replaces a legacy schema-v1 timing DB with the upstream schema-v2 one, for reciters known to
    /// have word timings (the app's own host may still serve v1). Returns whether words are available.
    static func prepare(_ reciter: Reciter) async -> Bool {
        guard let stem = databaseStem(reciter), let dbURL = reciter.localDatabasePath?.url,
              let zipURL = reciter.localZipPath?.url else { return false }
        if FileManager.default.fileExists(atPath: dbURL.path), hasWordTimings(dbURL) { return true }
        guard upstreamWordStems.contains(stem), let remote = URL(string: upstreamPrefix + stem + ".zip") else { return false }
        do {
            let (temp, response) = try await URLSession.shared.download(from: remote)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return false }
            try FileManager.default.createDirectory(at: reciter.localFolder().url, withIntermediateDirectories: true)
            try? FileManager.default.removeItem(at: zipURL)
            try FileManager.default.moveItem(at: temp, to: zipURL)
            try? FileManager.default.removeItem(at: dbURL)
            try await AudioUnzipper().unzip(reciter: reciter)
        } catch {
            return false
        }
        return hasWordTimings(dbURL)
    }

    static func loadSurah(_ dbURL: URL, sura: Int) -> [Int: VQAyahWordTimings] {
        withDatabase(dbURL) { db in
            var out: [Int: VQAyahWordTimings] = [:]
            query(db, "SELECT ayah, time, words FROM timings WHERE sura = \(sura) AND words IS NOT NULL AND words != ''") { stmt in
                let ayah = Int(sqlite3_column_int(stmt, 0))
                let words = parseWords(text(stmt, 2))
                if ayah > 0, !words.isEmpty {
                    out[ayah] = VQAyahWordTimings(startMs: Int(sqlite3_column_int(stmt, 1)), words: words)
                }
            }
            return out
        } ?? [:]
    }

    static func parseWords(_ raw: String?) -> [VQWordTiming] {
        guard let raw, !raw.isEmpty else { return [] }
        let parsed = raw.split(separator: ",").compactMap { part -> VQWordTiming? in
            let fields = part.trimmingCharacters(in: .whitespaces).split(separator: ":")
            guard fields.count == 3, let word = Int(fields[0]), word > 0,
                  let start = millis(fields[1]), start >= 0, let end = millis(fields[2]) else { return nil }
            return VQWordTiming(word: word, startMs: start, endMs: max(start, end))
        }
        return parsed.sorted { ($0.startMs, $0.word) < ($1.startMs, $1.word) }
    }

    private static func millis(_ raw: Substring) -> Int? {
        Int(raw) ?? Double(raw).flatMap { $0.isFinite ? Int($0.rounded()) : nil }
    }

    /// The word being recited at `positionMs`, holding through short gaps between words.
    static func activeWord(_ timings: [VQWordTiming], positionMs: Int) -> Int? {
        guard let first = timings.first, let last = timings.last,
              positionMs >= first.startMs, positionMs <= last.endMs else { return nil }
        var lo = 0, hi = timings.count - 1, candidate = 0
        while lo <= hi {
            let mid = (lo + hi) / 2
            if timings[mid].startMs <= positionMs { candidate = mid; lo = mid + 1 } else { hi = mid - 1 }
        }
        let current = timings[candidate]
        if positionMs < current.endMs || (candidate == timings.count - 1 && positionMs <= current.endMs) {
            return current.word
        }
        if candidate + 1 < timings.count, timings[candidate + 1].startMs - current.endMs <= maxSmoothGapHoldMs {
            return current.word
        }
        return nil
    }

    // MARK: Glyph alignment

    /// ayah → audio word → 1-based glyph word numbers.
    static func loadAlignment(sura: Int) -> [Int: [Int: [Int]]] {
        guard let alignmentURL else { return [:] }
        return withDatabase(alignmentURL) { db in
            var out: [Int: [Int: [Int]]] = [:]
            query(db, "SELECT ayah, audio_word_number, glyph_word_numbers FROM word_alignment WHERE sura = \(sura)") { stmt in
                let glyphs = (text(stmt, 2) ?? "").split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                if !glyphs.isEmpty {
                    out[Int(sqlite3_column_int(stmt, 0)), default: [:]][Int(sqlite3_column_int(stmt, 1))] = glyphs
                }
            }
            return out
        } ?? [:]
    }

    /// Whitespace-split Uthmani glyph words as UTF-16 ranges, without a leading Rub el Hizb mark,
    /// splitting the five merged tokens in quran.ar.uthmani.v2.db.
    static func glyphRanges(sura: Int, ayah: Int, text: String) -> [NSRange] {
        let units = Array(text.utf16)
        var ranges: [NSRange] = []
        var i = 0
        func isSpace(_ unit: UInt16) -> Bool { unit == 0x20 || unit == 0x0A || unit == 0x09 || unit == 0xA0 || unit == 0x0D }
        while i < units.count {
            while i < units.count, isSpace(units[i]) { i += 1 }
            guard i < units.count else { break }
            let start = i
            while i < units.count, !isSpace(units[i]) { i += 1 }
            let clean = start + 1 < i && units[start] == 0x06DE ? start + 1 : start
            if clean < i { ranges.append(NSRange(location: clean, length: i - clean)) }
        }
        guard let (index, split) = mergedSplit(sura: sura, ayah: ayah, units: units, ranges: ranges) else { return ranges }
        let original = ranges[index]
        guard split > original.location, split < original.location + original.length else { return ranges }
        ranges[index] = NSRange(location: original.location, length: split - original.location)
        ranges.insert(NSRange(location: split, length: original.location + original.length - split), at: index + 1)
        return ranges
    }

    private static func mergedSplit(sura: Int, ayah: Int, units: [UInt16], ranges: [NSRange]) -> (Int, Int)? {
        let meem: UInt16 = 0x0645, lam: UInt16 = 0x0644
        func nth(_ token: Int, _ target: UInt16, _ occurrence: Int, skipFirst: Bool) -> Int? {
            guard ranges.indices.contains(token) else { return nil }
            let range = ranges[token]
            var count = 0
            for idx in (range.location + (skipFirst ? 1 : 0)) ..< (range.location + range.length) where units[idx] == target {
                count += 1
                if count == occurrence { return idx }
            }
            return nil
        }
        switch (sura, ayah, ranges.count) {
        case (15, 7, 7): return nth(0, meem, 1, skipFirst: true).map { (0, $0) }
        case (27, 20, 11): return nth(3, lam, 1, skipFirst: true).map { (3, $0) }
        case (36, 22, 7): return nth(0, lam, 1, skipFirst: true).map { (0, $0) }
        case (37, 164, 5): return nth(0, meem, 2, skipFirst: false).map { (0, $0) }
        case (41, 47, 27): return nth(24, meem, 2, skipFirst: false).map { (24, $0) }
        default: return nil
        }
    }

    /// audio word → UTF-16 ranges to highlight.
    static func audioWordRanges(sura: Int, ayah: Int, text: String, alignment: [Int: [Int]]) -> [Int: [NSRange]] {
        let glyphs = glyphRanges(sura: sura, ayah: ayah, text: text)
        guard !glyphs.isEmpty else { return [:] }
        if alignment.isEmpty {
            return Dictionary(uniqueKeysWithValues: glyphs.enumerated().map { ($0.offset + 1, [$0.element]) })
        }
        return alignment.compactMapValues { numbers in
            let ranges = numbers.compactMap { glyphs.indices.contains($0 - 1) ? glyphs[$0 - 1] : nil }
            return ranges.isEmpty ? nil : ranges
        }
    }

    /// Ayah text + end marker, with the recited audio word in amber (Android ReelsVideoModeStage).
    @MainActor
    static func highlighted(_ ayah: VQAyah, alignment: [Int: [Int: [Int]]], active: Bool) -> AttributedString {
        var text = AttributedString(ayah.arabic)
        let player = VQAudioPlayer.shared
        if active, VQSettings.shared.wordHighlight, player.phase == .playing, player.currentAyah == ayah.number,
           let word = player.activeWord {
            let number = ayah.number
            let ranges = audioWordRanges(
                sura: number.sura.suraNumber, ayah: number.ayah, text: ayah.arabic,
                alignment: alignment[number.ayah] ?? [:]
            )[word] ?? []
            for nsRange in ranges {
                if let range = Range(nsRange, in: text) { text[range].foregroundColor = activeColor }
            }
        }
        text += AttributedString("\u{00A0}" + VQArabic.number(ayah.number.ayah))
        return text
    }

    static let activeColor = Color(red: 1, green: 0xC1 / 255, blue: 0x07 / 255)

    // MARK: SQLite

    private static func withDatabase<T>(_ url: URL, _ body: (OpaquePointer) -> T) -> T? {
        var db: OpaquePointer?
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db else {
            sqlite3_close(db)
            return nil
        }
        defer { sqlite3_close(db) }
        return body(db)
    }

    private static func query(_ db: OpaquePointer, _ sql: String, row: (OpaquePointer) -> Void) {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return }
        defer { sqlite3_finalize(stmt) }
        while sqlite3_step(stmt) == SQLITE_ROW { row(stmt) }
    }

    private static func text(_ stmt: OpaquePointer, _ column: Int32) -> String? {
        sqlite3_column_text(stmt, column).map { String(cString: $0) }
    }
}
