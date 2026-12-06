//
//  VQRuqyah.swift
//  VideoQuran
//
//  Ruqyah (Android ReelsRuqyah): an on-demand routine on the recitation engine. The user picks the
//  ayat, recites each an odd number of times, and chooses what follows each recitation: blow and
//  wipe, a pause, or nothing. No Today card and no window: it is played from the Recitations card.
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

    var title: String {
        switch self {
        case .blow: "Blow & wipe"
        case .breather: "Pause"
        case .none: "None"
        }
    }

    var recitationPause: VQRecitationPause {
        switch self {
        case .blow: .blow(seconds: VQRecitationPause.blowSeconds)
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
    var summary: String {
        let after = pause == .none ? "straight through" : "\(pause.title.lowercased()) after each"
        return "×\(repeats) · \(after)"
    }
}

@MainActor
final class VQRuqyah: ObservableObject {
    static let shared = VQRuqyah()

    private static let storageKey = "vq.ruqyah.entries"

    /// The chosen ayat in recitation order; never empty.
    @Published private(set) var entries: [VQRuqyahEntry]

    private init() {
        let stored = (UserDefaults.standard.data(forKey: Self.storageKey))
            .flatMap { try? JSONDecoder().decode([VQRuqyahEntry].self, from: $0) }?
            .filter { $0.ayat != nil } ?? []
        entries = stored.isEmpty ? Self.defaultEntries : stored
    }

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
        let round = ayat.segments.reduce(0) { $0 + max(25, ($1.endAyah - $1.startAyah + 1) * 6) }
        let seconds = entry.repeats * (round + entry.pause.recitationPause.seconds)
        return max(1, Int((Double(seconds) / 60).rounded(.up)))
    }

    var totalMinutes: Int { entries.reduce(0) { $0 + Self.minutes($1) } }

    var routine: VQRecitationRoutine {
        VQRecitationRoutine(
            name: "Ruqyah", icon: "hands.sparkles.fill",
            items: entries.compactMap { entry in
                guard let ayat = entry.ayat else { return nil }
                return VQRecitationItem(
                    id: ayat.rawValue, title: ayat.title, reference: ayat.reference, approxMinutes: Self.minutes(entry),
                    segments: ayat.segments, repeats: entry.repeats, pause: entry.pause.recitationPause, pauseAfterLast: true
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
    @ObservedObject private var store = VQRuqyah.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss
    @State private var editMode: EditMode = .inactive
    @State private var confirmReset = false

    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }

    var body: some View {
        NavigationStack {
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
                    Text("Recite over yourself or someone who is unwell. After each recitation, blow lightly into your hands and wipe over the body, as the Prophet ﷺ did with the Mu’awwidhat (Bukhari 5016).")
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
                                Text("\(entry.summary) · ~\(VQRuqyah.minutes(entry)) min")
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
                ToolbarItem(placement: .topBarLeading) {
                    Button(editMode.isEditing ? "Done Editing" : "Edit") {
                        withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Go back to Al-Fatihah, Ayat al-Kursi, Al-Baqarah 285–286 and the three Quls?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset", role: .destructive) { withAnimation { store.reset() } }
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.large])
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
                        ForEach(VQRuqyahPause.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("After each recitation")
                } footer: {
                    switch entry.pause {
                    case .blow: Text("An \(VQRecitationPause.blowSeconds)-second countdown to blow into your hands and wipe, with Continue to go on sooner.")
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
