//
//  VQRecitation.swift
//  VideoQuran
//
//  The recitation-routine engine (Android ReelsRecitation): a routine is an ordered list of items,
//  each one or more ayah ranges recited an odd number of times, with an optional pause between
//  rounds (blow into the hands and wipe, or a plain breather). Video Mode follows the expanded
//  playlist step by step. Before Sleep is the first routine; presets and user routines build on it.
//

import QuranKit
import SwiftUI

/// One contiguous ayah range, played as a single Video Mode step.
struct VQRecitationSegment: Equatable, Codable {
    let sura: Int
    let startAyah: Int
    let endAyah: Int

    var verses: [AyahNumber] { VQQuranRepository.shared.verses(sura: sura, from: startAyah, to: endAyah) }
}

/// What happens between one round of an item and the next.
enum VQRecitationPause: Equatable, Codable {
    /// Straight on to the next round.
    case none
    /// Blow into the hands and wipe over the body (the Quls before sleep, ruqyah), with a countdown.
    case blow(seconds: Int)
    /// Blow lightly (nafth) into water, for ruqyah recited over water.
    case blowWater(seconds: Int)
    /// A quiet breather with a countdown.
    case breather(seconds: Int)

    static let blowSeconds = 8

    var seconds: Int {
        switch self {
        case .none: 0
        case .blow(let seconds), .blowWater(let seconds), .breather(let seconds): seconds
        }
    }

    /// The line shown on the pause card.
    var note: String? {
        switch self {
        case .none: nil
        case .blow: "Blow into your hands and wipe over your body"
        case .blowWater: "Blow lightly into the water"
        case .breather: "Take a breath"
        }
    }
}

/// One entry of a routine: what to recite, how many times, and what happens between rounds.
struct VQRecitationItem: Equatable, Codable, Identifiable {
    /// Stable key ("kursi", "quls", or a generated one for user ranges).
    let id: String
    let title: String
    /// Shown in place of the title while the item repeats ("The three Quls · Round 2 of 3").
    let roundTitle: String?
    let reference: String?
    /// Minutes for all rounds together.
    let approxMinutes: Int
    let segments: [VQRecitationSegment]
    /// Odd counts only (1, 3, 5, 7, 9, …).
    let repeats: Int
    /// After each round but the last (the Quls before sleep), or after every round with `pauseAfterLast`
    /// (ruqyah: blow after each recitation, the last one included).
    let pause: VQRecitationPause
    let pauseAfterLast: Bool

    static let maxRepeats = 999
    static let repeatOptions = [1, 3, 5, 7]

    init(id: String, title: String, roundTitle: String? = nil, reference: String? = nil, approxMinutes: Int,
         segments: [VQRecitationSegment], repeats: Int = 1, pause: VQRecitationPause = .none, pauseAfterLast: Bool = false) {
        self.id = id
        self.title = title
        self.roundTitle = roundTitle
        self.reference = reference
        self.approxMinutes = approxMinutes
        self.segments = segments
        self.repeats = Self.oddRepeats(repeats)
        self.pause = pause
        self.pauseAfterLast = pauseAfterLast
    }

    /// Clamps to 1…maxRepeats and rounds an even count up to the next odd one.
    static func oddRepeats(_ count: Int) -> Int {
        let clamped = min(max(count, 1), maxRepeats)
        return clamped.isMultiple(of: 2) ? clamped + 1 : clamped
    }
}

/// A du'a shown when a routine ends.
struct VQRecitationDua: Equatable {
    let arabic: String
    let transliteration: String
    let meaning: String
    let reference: String

    /// Before Sleep.
    static let sleep = VQRecitationDua(
        arabic: "بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا",
        transliteration: "Bismika Allāhumma amūtu wa aḥyā",
        meaning: "In Your name, O Allah, I die and I live.",
        reference: "Al-Bukhari 6324"
    )

    /// Ruqyah: the Prophet's ﷺ du'a for the sick.
    static let healing = VQRecitationDua(
        arabic: "أَذْهِبِ الْبَاسَ رَبَّ النَّاسِ، اشْفِ وَأَنْتَ الشَّافِي، لَا شِفَاءَ إِلَّا شِفَاؤُكَ، شِفَاءً لَا يُغَادِرُ سَقَمًا",
        transliteration: "Adhhibil-ba’sa Rabban-nās, ishfi wa antash-Shāfī, lā shifā’a illā shifā’uk, shifā’an lā yughādiru saqamā",
        meaning: "Remove the harm, Lord of mankind, and heal, for You are the Healer. There is no healing but Your healing, a healing that leaves no illness.",
        reference: "Al-Bukhari 5743, Muslim 2191"
    )
}

/// How a routine closes once its last step ends.
enum VQRecitationCompletion: Equatable {
    /// "<Name> complete" with a du'a (Before Sleep, Ruqyah).
    case dua(VQRecitationDua)
    /// "<Name> complete".
    case plain
    /// "<Name> complete" with a closing line (a hadith and its source).
    case line(String)
}

/// A routine as Video Mode plays it.
struct VQRecitationRoutine: Equatable {
    let name: String
    /// SF Symbol for the step chip, the pause card and the completion card.
    let icon: String
    let items: [VQRecitationItem]
    let completion: VQRecitationCompletion

    /// Each item's estimate already covers all its rounds.
    var totalMinutes: Int { items.reduce(0) { $0 + $1.approxMinutes } }
}

/// One step of the expanded playlist.
struct VQRecitationStep: Equatable {
    let segment: VQRecitationSegment
    /// Pause after this step (after a round of an item).
    let pauseAfter: VQRecitationPause
    /// Index into the routine's items.
    let itemIndex: Int
    /// 0-based round.
    let pass: Int
}

enum VQRecitationEngine {
    /// About 6 seconds an ayah (at least 25 a range, for long ayat like Al-Kursi), plus the pauses,
    /// for every round. Android: ReelsRecitationEngine.estimateMinutes.
    static func estimateMinutes(segments: [VQRecitationSegment], repeats: Int, pauseSeconds: Int) -> Int {
        let round = segments.reduce(0) { $0 + max(25, ($1.endAyah - $1.startAyah + 1) * 6) }
        let seconds = VQRecitationItem.oddRepeats(repeats) * (round + pauseSeconds)
        return max(1, Int((Double(seconds) / 60).rounded(.up)))
    }

    /// Expands items into play steps in order, repeating each item's segments `repeats` times with its
    /// pause after every round but the last (or after every round with `pauseAfterLast`).
    static func playlist(_ items: [VQRecitationItem]) -> [VQRecitationStep] {
        items.enumerated().flatMap { itemIndex, item in
            (0 ..< item.repeats).flatMap { pass in
                item.segments.enumerated().map { index, segment in
                    let roundEnds = index == item.segments.count - 1
                    let pauses = roundEnds && (pass < item.repeats - 1 || item.pauseAfterLast)
                    return VQRecitationStep(
                        segment: segment,
                        pauseAfter: pauses ? item.pause : .none,
                        itemIndex: itemIndex,
                        pass: pass
                    )
                }
            }
        }
    }

    /// The countdown line on the pause card after `index`: the next round, the next item, or the end.
    static func countdown(routine: VQRecitationRoutine, steps: [VQRecitationStep], after index: Int, seconds: Int) -> String {
        guard steps.indices.contains(index + 1) else { return "Finishing in \(seconds)" }
        let next = steps[index + 1]
        let item = routine.items[next.itemIndex]
        if next.itemIndex == steps[index].itemIndex {
            return "Round \(next.pass + 1) of \(item.repeats) starts in \(seconds)"
        }
        return "Next: \(item.title) in \(seconds)"
    }

    /// "Before Sleep · 3 of 5 · Ayat al-Kursi" / "Before Sleep · 5 of 5 · The three Quls · Round 2 of 3".
    static func title(routine: VQRecitationRoutine, step: VQRecitationStep) -> String {
        let item = routine.items[step.itemIndex]
        var parts = [routine.name, "\(step.itemIndex + 1) of \(routine.items.count)"]
        if item.repeats > 1 {
            parts += [item.roundTitle ?? item.title, "Round \(step.pass + 1) of \(item.repeats)"]
        } else {
            parts.append(item.title)
        }
        return parts.joined(separator: " · ")
    }
}

/// The playlist Video Mode follows; ends when the user plays something else.
final class VQRecitationSession {
    let routine: VQRecitationRoutine
    let steps: [VQRecitationStep]
    /// Opens the routine's settings from the step chip, if it has any.
    let settingsSheet: VQRecitationSettings?
    /// Called once when the last step ends (Before Sleep marks the night done).
    let onComplete: @MainActor () -> Void
    var index = 0

    init(routine: VQRecitationRoutine, settingsSheet: VQRecitationSettings? = nil, onComplete: @escaping @MainActor () -> Void = {}) {
        self.routine = routine
        steps = VQRecitationEngine.playlist(routine.items)
        self.settingsSheet = settingsSheet
        self.onComplete = onComplete
    }

    func title(at index: Int) -> String? {
        guard steps.indices.contains(index) else { return nil }
        return VQRecitationEngine.title(routine: routine, step: steps[index])
    }

    func item(at index: Int) -> VQRecitationItem? {
        guard steps.indices.contains(index) else { return nil }
        return routine.items[steps[index].itemIndex]
    }
}

/// Routine settings Video Mode can open from the step chip.
enum VQRecitationSettings: Hashable {
    case beforeSleep, protection, ruqyah
    /// One of My routines, by id.
    case custom(String)
}

// MARK: - Video Mode cards

/// After a round: the note (e.g. blow and wipe) and a countdown, so the silence never looks like the
/// end. Android: RecitationPauseCard.
struct VQRecitationPauseCard: View {
    let icon: String
    let note: String
    /// "Round 2 of 3 starts in 5" / "Next: Ayat al-Kursi in 5" / "Finishing in 5".
    let countdown: (Int) -> String
    let endsAt: Date
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.title2).foregroundStyle(vqGold).accessibilityHidden(true)
            Text(note)
                .font(.headline).multilineTextAlignment(.center)
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                let seconds = max(0, Int(ceil(endsAt.timeIntervalSince(context.date))))
                Text(countdown(seconds))
                    .font(.subheadline).foregroundStyle(.white.opacity(0.75)).monospacedDigit()
            }
            Button("Continue", action: onContinue)
                .font(.subheadline.weight(.bold)).foregroundStyle(vqGold)
                .padding(.top, 4)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 22).padding(.vertical, 20)
        .frame(maxWidth: 420)
        .background(hex(0x0B2A23), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(vqGold.opacity(0.35), lineWidth: 1))
        .padding(.horizontal, 28)
    }
}

/// After the last step: a quiet card (with a du'a for Before Sleep and Ruqyah). Nothing plays and
/// nothing moves on its own; Done closes Video Mode. Android: RecitationCompletionCard.
struct VQRecitationCompletionCard: View {
    let routine: VQRecitationRoutine
    let onDone: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
                .contentShape(Rectangle()).onTapGesture {}
            VStack(spacing: 0) {
                Image(systemName: routine.icon).font(.largeTitle).foregroundStyle(vqGold).accessibilityHidden(true)
                Text("\(routine.name) complete").font(.title3.weight(.bold)).padding(.top, 10)
                if case .dua(let dua) = routine.completion {
                    Text(dua.arabic)
                        .font(.system(size: 26)).multilineTextAlignment(.center).padding(.top, 18)
                    Text(dua.transliteration)
                        .font(.subheadline).italic().foregroundStyle(vqGold).multilineTextAlignment(.center).padding(.top, 6)
                    Text(dua.meaning)
                        .font(.subheadline).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center).padding(.top, 4)
                    Text(dua.reference).font(.caption2).foregroundStyle(.white.opacity(0.5)).padding(.top, 4)
                }
                if case .line(let line) = routine.completion {
                    Text(line)
                        .font(.subheadline).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center).padding(.top, 12)
                }
                Button(action: onDone) {
                    Text("Done").font(.headline).frame(maxWidth: .infinity).frame(height: 48)
                        .background(vqGold, in: RoundedRectangle(cornerRadius: 14))
                        .foregroundStyle(hex(0x07221C))
                }
                .buttonStyle(.plain)
                .padding(.top, 22)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 24).padding(.vertical, 26)
            .frame(maxWidth: 440)
            .background(hex(0x0B2A23), in: RoundedRectangle(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(vqGold.opacity(0.35), lineWidth: 1))
            .padding(.horizontal, 24)
        }
    }
}

/// Odd (+2) repeat stepper with quick presets (`×1`, `×3`, `×5`, `×7`) and no cap at 7.
struct VQRecitationRepeatControl: View {
    @Binding var repeats: Int
    @Environment(\.vq) private var vq

    private var current: Int { VQRecitationItem.oddRepeats(repeats) }

    var body: some View {
        Stepper(
            value: Binding(get: { current }, set: { repeats = VQRecitationItem.oddRepeats($0) }),
            in: 1 ... VQRecitationItem.maxRepeats,
            step: 2
        ) {
            Text("×\(current)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(vq.textPrimary)
        }
        HStack(spacing: 8) {
            ForEach(VQRecitationItem.repeatOptions, id: \.self) { times in
                let selected = current == times
                Button {
                    repeats = times
                } label: {
                    Text("×\(times)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .foregroundStyle(selected ? vq.onAccentFill : vq.textPrimary)
                        .background(selected ? vq.accentFill : vq.pillBg, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
