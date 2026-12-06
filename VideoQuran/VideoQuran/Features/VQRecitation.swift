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
    /// A quiet breather with a countdown.
    case breather(seconds: Int)

    static let blowSeconds = 8

    var seconds: Int {
        switch self {
        case .none: 0
        case .blow(let seconds), .breather(let seconds): seconds
        }
    }

    /// The line shown on the pause card.
    var note: String? {
        switch self {
        case .none: nil
        case .blow: "Blow into your hands and wipe over your body"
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
    /// Odd counts only (1, 3, 5, 7).
    let repeats: Int
    let pause: VQRecitationPause

    static let repeatOptions = [1, 3, 5, 7]

    init(id: String, title: String, roundTitle: String? = nil, reference: String? = nil, approxMinutes: Int,
         segments: [VQRecitationSegment], repeats: Int = 1, pause: VQRecitationPause = .none) {
        self.id = id
        self.title = title
        self.roundTitle = roundTitle
        self.reference = reference
        self.approxMinutes = approxMinutes
        self.segments = segments
        self.repeats = Self.oddRepeats(repeats)
        self.pause = pause
    }

    /// Clamps to 1…7 and rounds an even count up to the next odd one.
    static func oddRepeats(_ count: Int) -> Int {
        let clamped = min(max(count, 1), 7)
        return clamped.isMultiple(of: 2) ? clamped + 1 : clamped
    }
}

/// How a routine closes once its last step ends.
enum VQRecitationCompletion: Equatable {
    /// The sleeping du'a (Before Sleep).
    case sleepDua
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
    /// Pause before this step (before each repeat round of an item).
    let pauseBefore: VQRecitationPause
    /// Index into the routine's items.
    let itemIndex: Int
    /// 0-based round.
    let pass: Int
}

enum VQRecitationEngine {
    /// Expands items into play steps in order, repeating each item's segments `repeats` times with its
    /// pause before every round after the first.
    static func playlist(_ items: [VQRecitationItem]) -> [VQRecitationStep] {
        items.enumerated().flatMap { itemIndex, item in
            (0 ..< item.repeats).flatMap { pass in
                item.segments.enumerated().map { index, segment in
                    VQRecitationStep(
                        segment: segment,
                        pauseBefore: pass > 0 && index == 0 ? item.pause : .none,
                        itemIndex: itemIndex,
                        pass: pass
                    )
                }
            }
        }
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
enum VQRecitationSettings {
    case beforeSleep, protection
}

// MARK: - Video Mode cards

/// Between rounds of an item: the note (e.g. blow and wipe) and a countdown, so the silence never
/// looks like the end. Android: RecitationPauseCard.
struct VQRecitationPauseCard: View {
    let icon: String
    let note: String
    let round: Int
    let rounds: Int
    let endsAt: Date
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.title2).foregroundStyle(vqGold).accessibilityHidden(true)
            Text(note)
                .font(.headline).multilineTextAlignment(.center)
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                let seconds = max(0, Int(ceil(endsAt.timeIntervalSince(context.date))))
                Text("Round \(round) of \(rounds) starts in \(seconds)")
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

/// After the last step: a quiet card (with the sleeping du'a for Before Sleep). Nothing plays and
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
                if routine.completion == .sleepDua {
                    Text("بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا")
                        .font(.system(size: 26)).multilineTextAlignment(.center).padding(.top, 18)
                    Text("Bismika Allāhumma amūtu wa aḥyā")
                        .font(.subheadline).italic().foregroundStyle(vqGold).padding(.top, 6)
                    Text("In Your name, O Allah, I die and I live.")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center).padding(.top, 4)
                    Text("Al-Bukhari 6324").font(.caption2).foregroundStyle(.white.opacity(0.5)).padding(.top, 4)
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
