//
//  VQRuqyah.swift
//  VideoQuran
//
//  Ruqyah (Android ReelsRuqyah): an on-demand routine on the recitation engine. The user picks the
//  ayat, recites each an odd number of times, and chooses what follows each recitation: blow and
//  wipe (or blow into water), a pause, or nothing. No window: it is played from Recitations, and from
//  the Recitations card on Today when "Show in Recitations card" is on.
//

import QuranKit
import SwiftUI

/// Ayat to choose from. The first four are the default (Fatihah, Kursi, end of Al-Baqarah, the Quls).
enum VQRuqyahAyat: String, CaseIterable, Identifiable {
    case fatihah, kursi, baqarahEnd = "baqarah_end", quls
    case baqarahStart = "baqarah_start", baqarah102 = "baqarah_102", baqarah163 = "baqarah_163"
    case imran18 = "imran_18", araf117 = "araf_117", yunus79 = "yunus_79", taha65 = "taha_65"
    case muminun115 = "muminun_115", saffat1 = "saffat_1", ahqaf29 = "ahqaf_29", rahman33 = "rahman_33"
    case hashr21 = "hashr_21", jinn1 = "jinn_1"

    var id: String { rawValue }

    static let defaults: [VQRuqyahAyat] = [.fatihah, .kursi, .baqarahEnd, .quls]

    var segments: [VQRecitationSegment] {
        switch self {
        case .fatihah: [.init(sura: 1, startAyah: 1, endAyah: 7)]
        case .kursi: [.init(sura: 2, startAyah: 255, endAyah: 255)]
        case .baqarahEnd: [.init(sura: 2, startAyah: 285, endAyah: 286)]
        case .quls: [.init(sura: 112, startAyah: 1, endAyah: 4), .init(sura: 113, startAyah: 1, endAyah: 5), .init(sura: 114, startAyah: 1, endAyah: 6)]
        case .baqarahStart: [.init(sura: 2, startAyah: 1, endAyah: 5)]
        case .baqarah102: [.init(sura: 2, startAyah: 102, endAyah: 102)]
        case .baqarah163: [.init(sura: 2, startAyah: 163, endAyah: 164)]
        case .imran18: [.init(sura: 3, startAyah: 18, endAyah: 19)]
        case .araf117: [.init(sura: 7, startAyah: 117, endAyah: 122)]
        case .yunus79: [.init(sura: 10, startAyah: 79, endAyah: 82)]
        case .taha65: [.init(sura: 20, startAyah: 65, endAyah: 70)]
        case .muminun115: [.init(sura: 23, startAyah: 115, endAyah: 118)]
        case .saffat1: [.init(sura: 37, startAyah: 1, endAyah: 10)]
        case .ahqaf29: [.init(sura: 46, startAyah: 29, endAyah: 32)]
        case .rahman33: [.init(sura: 55, startAyah: 33, endAyah: 36)]
        case .hashr21: [.init(sura: 59, startAyah: 21, endAyah: 24)]
        case .jinn1: [.init(sura: 72, startAyah: 1, endAyah: 9)]
        }
    }

    var title: String {
        switch self {
        case .fatihah: "Al-Fatihah"
        case .kursi: "Ayat al-Kursi"
        case .baqarahEnd: "Al-Baqarah 285–286"
        case .quls: "Al-Ikhlas, Al-Falaq & An-Nas"
        default:
            segments.map { "\(VQSurahNames.english($0.sura)) \($0.startAyah == $0.endAyah ? "\($0.startAyah)" : "\($0.startAyah)–\($0.endAyah)")" }
                .joined(separator: " · ")
        }
    }

    /// Hadith for the four the Sunnah names; a plain note for those scholars add.
    var reference: String {
        switch self {
        case .fatihah: "Recited as ruqyah; the Prophet ﷺ asked, “How did you know it is a ruqyah?” (Bukhari 2276)"
        case .kursi: "The greatest ayah in the Book of Allah (Muslim 810)"
        case .baqarahEnd: "Whoever recites them at night, they will suffice him (Bukhari 5009)"
        case .quls: "When ill, the Prophet ﷺ recited them over himself and blew (Bukhari 5016)"
        case .baqarah102: "Often included in ruqyah · on magic"
        case .araf117, .yunus79, .taha65: "Often included in ruqyah · Musa and the magicians"
        case .ahqaf29, .jinn1: "Often included in ruqyah · the jinn who heard the Qur’an"
        default: "Often included in ruqyah"
        }
    }

}

/// What follows each recitation in the ruqyah.
enum VQRuqyahPause: String, Codable, CaseIterable, Identifiable {
    case blow, breather, none
    var id: String { rawValue }

    var title: String { title(overWater: false) }

    /// "Blow & wipe" over yourself; just "Blow" when the ruqyah is recited over water.
    func title(overWater: Bool) -> String {
        switch self {
        case .blow: overWater ? "Blow" : "Blow & wipe"
        case .breather: "Pause"
        case .none: "None"
        }
    }

    var recitationPause: VQRecitationPause { recitationPause(blowSeconds: VQRecitationPause.blowSeconds, overWater: false) }

    func recitationPause(blowSeconds: Int, overWater: Bool) -> VQRecitationPause {
        switch self {
        case .blow: overWater ? .blowWater(seconds: blowSeconds) : .blow(seconds: blowSeconds)
        case .breather: .breather(seconds: 5)
        case .none: .none
        }
    }
}

/// One chosen ayat entry: which, how many times, and what follows each recitation.
struct VQRuqyahEntry: Codable, Equatable, Identifiable {
    var key: String
    var repeats: Int
    var pause: VQRuqyahPause

    var id: String { key }
    var ayat: VQRuqyahAyat? { VQRuqyahAyat(rawValue: key) }

    /// "×3 · Blow & wipe after each".
    func summary(overWater: Bool) -> String {
        let after = pause == .none ? "straight through" : "\(pause.title(overWater: overWater).lowercased()) after each"
        return "×\(repeats) · \(after)"
    }
}

@MainActor
final class VQRuqyah: ObservableObject {
    static let shared = VQRuqyah()

    private static let storageKey = "vq.ruqyah.entries"
    private static let onTodayKey = "vq.ruqyah.onToday"
    private static let overWaterKey = "vq.ruqyah.overWater"
    private static let blowSecondsKey = "vq.ruqyah.blowSeconds"

    /// Seconds to choose from for blowing after each recitation (Continue goes on sooner).
    static let blowSecondsOptions = [5, 8, 10, 15, 20, 30, 45, 60]
    /// Blowing into water and stirring takes longer than into the hands.
    static let waterBlowSeconds = 15

    /// The chosen ayat in recitation order; never empty.
    @Published private(set) var entries: [VQRuqyahEntry]

    /// On the Today Recitations card (off by default: ruqyah has no time of day).
    @Published var showOnToday: Bool {
        didSet { UserDefaults.standard.set(showOnToday, forKey: Self.onTodayKey) }
    }

    /// Recited over water: "Blow" blows lightly into the water instead of into the hands to wipe.
    @Published var overWater: Bool {
        didSet {
            UserDefaults.standard.set(overWater, forKey: Self.overWaterKey)
            let seconds = Self.blowSeconds(blowSeconds, switchingFrom: oldValue, to: overWater)
            if seconds != blowSeconds { blowSeconds = seconds }
        }
    }

    /// The countdown after each "Blow".
    @Published var blowSeconds: Int {
        didSet { UserDefaults.standard.set(blowSeconds, forKey: Self.blowSecondsKey) }
    }

    private init() {
        let defaults = UserDefaults.standard
        let stored = (defaults.data(forKey: Self.storageKey))
            .flatMap { try? JSONDecoder().decode([VQRuqyahEntry].self, from: $0) }?
            .filter { $0.ayat != nil } ?? []
        entries = stored.isEmpty ? Self.defaultEntries : stored
        showOnToday = defaults.bool(forKey: Self.onTodayKey)
        overWater = defaults.bool(forKey: Self.overWaterKey)
        let seconds = defaults.integer(forKey: Self.blowSecondsKey)
        blowSeconds = Self.blowSecondsOptions.contains(seconds) ? seconds : VQRecitationPause.blowSeconds
    }

    /// Follows the default for the new choice (8 s, or 15 over water) unless the user picked their own time.
    nonisolated static func blowSeconds(_ current: Int, switchingFrom wasWater: Bool, to isWater: Bool) -> Int {
        guard wasWater != isWater else { return current }
        let from = wasWater ? waterBlowSeconds : VQRecitationPause.blowSeconds
        return current == from ? (isWater ? waterBlowSeconds : VQRecitationPause.blowSeconds) : current
    }

    func recitationPause(_ pause: VQRuqyahPause) -> VQRecitationPause {
        pause.recitationPause(blowSeconds: blowSeconds, overWater: overWater)
    }

    func summary(_ entry: VQRuqyahEntry) -> String { entry.summary(overWater: overWater) }

    static var defaultEntries: [VQRuqyahEntry] {
        VQRuqyahAyat.defaults.map { VQRuqyahEntry(key: $0.rawValue, repeats: $0 == .quls ? 3 : 1, pause: .blow) }
    }

    var isDefault: Bool { entries == Self.defaultEntries }

    var available: [VQRuqyahAyat] {
        let chosen = Set(entries.map(\.key))
        return VQRuqyahAyat.allCases.filter { !chosen.contains($0.rawValue) }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) { UserDefaults.standard.set(data, forKey: Self.storageKey) }
    }

    func add(_ ayat: VQRuqyahAyat) {
        guard !entries.contains(where: { $0.key == ayat.rawValue }) else { return }
        entries.append(VQRuqyahEntry(key: ayat.rawValue, repeats: 1, pause: .blow))
        save()
    }

    /// Returns false when it would leave the ruqyah empty.
    @discardableResult
    func remove(_ key: String) -> Bool {
        guard entries.count > 1 else { return false }
        entries.removeAll { $0.key == key }
        save()
        return true
    }

    func move(from source: IndexSet, to destination: Int) {
        entries.move(fromOffsets: source, toOffset: destination)
        save()
    }

    func update(_ key: String, repeats: Int? = nil, pause: VQRuqyahPause? = nil) {
        guard let index = entries.firstIndex(where: { $0.key == key }) else { return }
        if let repeats { entries[index].repeats = VQRecitationItem.oddRepeats(repeats) }
        if let pause { entries[index].pause = pause }
        save()
    }

    func reset() {
        entries = Self.defaultEntries
        save()
    }

    /// About 6 seconds an ayah (at least 25 a range, for long ayat like Al-Kursi), plus the pauses.
    static func minutes(_ entry: VQRuqyahEntry) -> Int {
        guard let ayat = entry.ayat else { return 0 }
        return VQRecitationEngine.estimateMinutes(segments: ayat.segments, repeats: entry.repeats, pauseSeconds: shared.recitationPause(entry.pause).seconds)
    }

    var totalMinutes: Int { entries.reduce(0) { $0 + Self.minutes($1) } }

    var routine: VQRecitationRoutine {
        VQRecitationRoutine(
            name: "Ruqyah", icon: "hands.sparkles.fill",
            items: entries.compactMap { entry in
                guard let ayat = entry.ayat else { return nil }
                return VQRecitationItem(
                    id: ayat.rawValue, title: ayat.title, reference: ayat.reference, approxMinutes: Self.minutes(entry),
                    segments: ayat.segments, repeats: entry.repeats, pause: recitationPause(entry.pause), pauseAfterLast: true
                )
            },
            completion: .dua(.healing)
        )
    }

    func start(router: VQRouter) {
        let session = VQRecitationSession(routine: routine, settingsSheet: .ruqyah)
        guard let first = session.steps.first?.segment.verses.first else { return }
        router.openVideoMode(VQVideoModeRequest(start: first, range: session.steps[0].segment.verses, recitation: session))
    }
}

// MARK: - Editor

struct VQRuqyahSheet: View {
    /// Pushed as a page (Recitations) rather than presented as a sheet (Video Mode).
    var asPage = false
    @ObservedObject private var store = VQRuqyah.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss
    @State private var editMode: EditMode = .inactive
    @State private var confirmReset = false

    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }

    var body: some View {
        VQSheetStack(asPage: asPage) {
            Form {
                Section {
                    Button {
                        dismiss()
                        store.start(router: router)
                    } label: {
                        HStack {
                            Label("Recite along", systemImage: "play.fill").font(.headline)
                            Spacer()
                            Text("~\(store.totalMinutes) min").font(.subheadline).foregroundStyle(vq.textSecondary)
                        }
                    }
                } footer: {
                    Text(store.overWater
                         ? "Recite over water for yourself or someone who is unwell. After each recitation, blow lightly into the water; it is then drunk or used to wash."
                         : "Recite over yourself or someone who is unwell. After each recitation, blow lightly into your hands and wipe over the body, as the Prophet ﷺ did with the Mu’awwidhat (Bukhari 5016).")
                }
                .listRowBackground(vq.card)

                VQBlowSettingsSection(overWater: $store.overWater, blowSeconds: $store.blowSeconds)

                Section {
                    Toggle(isOn: $store.showOnToday) {
                        Label("Show in Recitations card", systemImage: "rectangle.stack")
                    }
                } footer: {
                    Text("Keeps Ruqyah in the Recitations card on Today, for someone reciting it every day.")
                }
                .listRowBackground(vq.card)

                Section {
                    ForEach(store.entries) { entry in
                        NavigationLink {
                            VQRuqyahEntryEditor(key: entry.key)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.ayat?.title ?? entry.key)
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                                Text("\(store.summary(entry)) · ~\(VQRuqyah.minutes(entry)) min")
                                    .font(.caption).foregroundStyle(vq.textSecondary)
                            }
                        }
                    }
                    .onMove { store.move(from: $0, to: $1) }
                    .onDelete { offsets in
                        for key in offsets.map({ store.entries[$0].key }) where !store.remove(key) {
                            router.showToast("Keep at least one recitation")
                        }
                    }
                } header: {
                    Text("Your ruqyah · in this order")
                } footer: {
                    Text("Tap one to set how many times and what follows it. Edit to reorder or remove.")
                }
                .listRowBackground(vq.card)

                if !store.available.isEmpty {
                    Section {
                        ForEach(store.available) { ayat in
                            Button { withAnimation { store.add(ayat) } } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(.tint)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ayat.title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                                        Text(ayat.reference).font(.caption).foregroundStyle(vq.textSecondary)
                                    }
                                }
                            }
                        }
                    } header: {
                        Text("Add ayat")
                    }
                    .listRowBackground(vq.card)
                }

                if !store.isDefault {
                    Section {
                        Button("Reset to the Sunnah four", role: .destructive) { confirmReset = true }
                    }
                    .listRowBackground(vq.card)
                }
            }
            .environment(\.editMode, $editMode)
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle("Ruqyah")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: asPage ? .topBarTrailing : .topBarLeading) {
                    Button(editMode.isEditing ? "Done Editing" : "Edit") {
                        withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    }
                }
                if !asPage { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
            .confirmationDialog("Go back to Al-Fatihah, Ayat al-Kursi, Al-Baqarah 285–286 and the three Quls?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset", role: .destructive) { withAnimation { store.reset() } }
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.large])
    }
}

/// Blow over yourself or water, and how long the countdown after each "Blow" lasts. Shared by Ruqyah
/// and My routines.
struct VQBlowSettingsSection: View {
    @Binding var overWater: Bool
    @Binding var blowSeconds: Int
    @Environment(\.vq) private var vq

    var body: some View {
        Section {
            Picker("Blow over", selection: $overWater) {
                Text("Yourself").tag(false)
                Text("Water").tag(true)
            }
            .pickerStyle(.segmented)
            Picker("Time to blow", selection: $blowSeconds) {
                ForEach(VQRuqyah.blowSecondsOptions, id: \.self) { Text("\($0) seconds").tag($0) }
            }
        } header: {
            Text("After each “Blow”")
        } footer: {
            Text(overWater
                 ? "Blow lightly (nafth: a light breath with a trace of moisture, not spitting) into the water. Many scholars allow reciting over water; it is a practice of the Salaf rather than a stated Sunnah of the Prophet ﷺ. Continue goes on sooner."
                 : "Blow lightly (nafth: a light breath with a trace of moisture, not spitting) into your hands and wipe. Continue goes on sooner.")
        }
        .listRowBackground(vq.card)
    }
}

/// How many times, and what follows each recitation.
private struct VQRuqyahEntryEditor: View {
    let key: String
    @ObservedObject private var store = VQRuqyah.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    private var entry: VQRuqyahEntry? { store.entries.first { $0.key == key } }

    var body: some View {
        Form {
            if let entry, let ayat = entry.ayat {
                Section {
                    Picker("Times", selection: Binding(get: { entry.repeats }, set: { store.update(key, repeats: $0) })) {
                        ForEach(VQRecitationItem.repeatOptions, id: \.self) { Text("×\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("How many times")
                } footer: {
                    Text("Odd counts: “Allah is Witr (One) and loves what is odd” (Bukhari 6410).")
                }
                .listRowBackground(vq.card)

                Section {
                    Picker("After each", selection: Binding(get: { entry.pause }, set: { store.update(key, pause: $0) })) {
                        ForEach(VQRuqyahPause.allCases) { Text($0.title(overWater: store.overWater)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("After each recitation")
                } footer: {
                    switch entry.pause {
                    case .blow: Text(store.overWater
                                     ? "Counts down \(store.blowSeconds) seconds to blow into the water, with Continue to go on sooner. Set the time on the Ruqyah page."
                                     : "Counts down \(store.blowSeconds) seconds to blow into your hands and wipe, with Continue to go on sooner. Set the time on the Ruqyah page.")
                    case .breather: Text("A 5-second pause between recitations.")
                    case .none: Text("Recited straight through.")
                    }
                }
                .listRowBackground(vq.card)

                Section {
                    Text(ayat.reference).font(.footnote).foregroundStyle(vq.textSecondary)
                    if store.entries.count > 1 {
                        Button("Remove from Ruqyah", role: .destructive) {
                            store.remove(key)
                            dismiss()
                        }
                    }
                }
                .listRowBackground(vq.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .navigationTitle(entry?.ayat?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }
}
