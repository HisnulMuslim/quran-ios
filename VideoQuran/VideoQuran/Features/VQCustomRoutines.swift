//
//  VQCustomRoutines.swift
//  VideoQuran
//
//  My routines (Android ReelsCustomRoutines): the user's own recitation routines on the engine. Start
//  empty or from a preset (Before Sleep, Morning & Evening, Ruqyah), add surah ranges, set odd repeats
//  and what follows each recitation, reorder, and send any range to Learning & Hifz Repeat.
//

import QuranKit
import SwiftUI

/// One entry of a routine: a range (or a preset's ranges, like the three Quls).
struct VQCustomItem: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var segments: [VQRecitationSegment]
    var repeats: Int
    var pause: VQRuqyahPause

    /// "Al-Mulk 1–30" / "Al-Baqarah 255".
    static func title(sura: Int, start: Int, end: Int) -> String {
        "\(VQSurahNames.english(sura)) \(start == end ? "\(start)" : "\(start)–\(end)")"
    }

    static func range(sura: Int, start: Int, end: Int) -> VQCustomItem {
        VQCustomItem(
            id: UUID().uuidString, title: title(sura: sura, start: start, end: end),
            segments: [VQRecitationSegment(sura: sura, startAyah: start, endAyah: end)], repeats: 1, pause: .none
        )
    }

    var verses: [AyahNumber] { segments.flatMap(\.verses) }

    /// "×3 · blow & wipe after each".
    func summary(overWater: Bool) -> String {
        let after = pause == .none ? "straight through" : "\(pause.title(overWater: overWater).lowercased()) after each"
        return "×\(repeats) · \(after)"
    }

    func minutes(blowSeconds: Int) -> Int {
        VQRecitationEngine.estimateMinutes(
            segments: segments, repeats: repeats,
            pauseSeconds: pause.recitationPause(blowSeconds: blowSeconds, overWater: false).seconds
        )
    }
}

struct VQCustomRoutine: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var items: [VQCustomItem]
    /// "Blow" blows lightly into water instead of into the hands to wipe (as in Ruqyah).
    var overWater = false
    /// The countdown after each "Blow".
    var blowSeconds = VQRecitationPause.blowSeconds
    /// In the Recitations card on Today. Off for a new routine.
    var showInCard = false

    init(id: String, name: String, items: [VQCustomItem]) {
        self.id = id
        self.name = name
        self.items = items
    }

    // Routines saved before the water option have no overWater / blowSeconds.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        items = try c.decode([VQCustomItem].self, forKey: .items)
        overWater = try c.decodeIfPresent(Bool.self, forKey: .overWater) ?? false
        let seconds = try c.decodeIfPresent(Int.self, forKey: .blowSeconds) ?? VQRecitationPause.blowSeconds
        blowSeconds = VQRuqyah.blowSecondsOptions.contains(seconds) ? seconds : VQRecitationPause.blowSeconds
        // Routines saved before this switch were always in the card: keep them there.
        showInCard = try c.decodeIfPresent(Bool.self, forKey: .showInCard) ?? true
    }

    var hasBlow: Bool { items.contains { $0.pause == .blow } }
    var minutes: Int { items.reduce(0) { $0 + minutes($1) } }
    func minutes(_ item: VQCustomItem) -> Int { item.minutes(blowSeconds: blowSeconds) }
    func summary(_ item: VQCustomItem) -> String { item.summary(overWater: overWater) }
    func recitationPause(_ item: VQCustomItem) -> VQRecitationPause {
        item.pause.recitationPause(blowSeconds: blowSeconds, overWater: overWater)
    }
}

/// Presets a new routine can start from.
enum VQRoutineTemplate: String, CaseIterable, Identifiable {
    case empty, beforeSleep, protection, ruqyah
    var id: String { rawValue }

    var title: String {
        switch self {
        case .empty: "Empty"
        case .beforeSleep: "Before Sleep"
        case .protection: "Morning & Evening"
        case .ruqyah: "Ruqyah"
        }
    }

    @MainActor var items: [VQCustomItem] {
        let routine: VQRecitationRoutine? = switch self {
        case .empty: nil
        case .beforeSleep: VQNightRecitation.shared.routine
        case .protection: VQProtection.shared.routine(.morning)
        case .ruqyah: VQRuqyah.shared.routine
        }
        return routine?.items.map { item in
            let pause: VQRuqyahPause = switch item.pause {
            case .blow, .blowWater: .blow
            case .breather: .breather
            case .none: .none
            }
            return VQCustomItem(id: UUID().uuidString, title: item.roundTitle ?? item.title, segments: item.segments, repeats: item.repeats, pause: pause)
        } ?? []
    }
}

@MainActor
final class VQCustomRoutines: ObservableObject {
    static let shared = VQCustomRoutines()

    private static let storageKey = "vq.custom.routines"

    @Published private(set) var routines: [VQCustomRoutine]

    private init() {
        routines = UserDefaults.standard.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode([VQCustomRoutine].self, from: $0) } ?? []
    }

    private func save() {
        if let data = try? JSONEncoder().encode(routines) { UserDefaults.standard.set(data, forKey: Self.storageKey) }
    }

    func routine(_ id: String) -> VQCustomRoutine? { routines.first { $0.id == id } }

    /// Inserts or replaces.
    func save(_ routine: VQCustomRoutine) {
        if let index = routines.firstIndex(where: { $0.id == routine.id }) {
            routines[index] = routine
        } else {
            routines.append(routine)
        }
        save()
    }

    func delete(_ id: String) {
        routines.removeAll { $0.id == id }
        save()
    }

    /// A copy right after the original, named "… (copy)"; returns its id.
    @discardableResult
    func duplicate(_ id: String) -> String? {
        guard let index = routines.firstIndex(where: { $0.id == id }) else { return nil }
        var copy = routines[index]
        copy.id = UUID().uuidString
        copy.name += " (copy)"
        copy.items = copy.items.map { var item = $0; item.id = UUID().uuidString; return item }
        routines.insert(copy, at: index + 1)
        save()
        return copy.id
    }

    static func recitationRoutine(_ routine: VQCustomRoutine) -> VQRecitationRoutine {
        VQRecitationRoutine(
            name: routine.name, icon: "list.bullet.rectangle.fill",
            items: routine.items.map {
                VQRecitationItem(
                    id: $0.id, title: $0.title, approxMinutes: routine.minutes($0), segments: $0.segments,
                    repeats: $0.repeats, pause: routine.recitationPause($0), pauseAfterLast: true
                )
            },
            completion: .plain
        )
    }

    func start(_ id: String, router: VQRouter) {
        guard let routine = routine(id) else { return }
        let session = VQRecitationSession(routine: Self.recitationRoutine(routine), settingsSheet: .custom(id))
        guard let first = session.steps.first?.segment.verses.first else { return }
        router.openVideoMode(VQVideoModeRequest(start: first, range: session.steps[0].segment.verses, recitation: session))
    }
}

// MARK: - Editor

/// New routine (id nil) or edit one. Changes are kept until Save.
struct VQCustomRoutineSheet: View {
    let routineId: String?
    /// Pushed as a page (Recitations) rather than presented as a sheet (Video Mode).
    let asPage: Bool
    @ObservedObject private var store = VQCustomRoutines.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    @State private var draft: VQCustomRoutine
    @State private var editMode: EditMode = .inactive
    @State private var confirmDelete = false
    @State private var addSura = 67
    @State private var addFrom = 1
    @State private var addTo = 30

    init(routineId: String?, asPage: Bool = false) {
        self.routineId = routineId
        self.asPage = asPage
        let existing = routineId.flatMap { VQCustomRoutines.shared.routine($0) }
        _draft = State(initialValue: existing ?? VQCustomRoutine(id: UUID().uuidString, name: "", items: []))
    }

    private var isNew: Bool { routineId == nil || store.routine(draft.id) == nil }
    private var trimmedName: String { draft.name.trimmingCharacters(in: .whitespaces) }
    private var canSave: Bool { !trimmedName.isEmpty && !draft.items.isEmpty }
    private var addCount: Int { VQContainer.quran.suras[addSura - 1].verses.count }

    /// Unsaved changes: the sheet can't be swiped away and the page's back button turns into Cancel.
    private var isDirty: Bool {
        draft != (routineId.flatMap { store.routine($0) } ?? draft) || (isNew && !draft.items.isEmpty)
    }

    private func commit() {
        draft.name = trimmedName
        store.save(draft)
    }

    var body: some View {
        VQSheetStack(asPage: asPage) {
            Form {
                Section {
                    TextField("Name, e.g. Daily Al-Mulk", text: $draft.name)
                        .textInputAutocapitalization(.words)
                } header: {
                    Text("Name")
                }
                .listRowBackground(vq.card)

                Section {
                    Toggle(isOn: $draft.showInCard) {
                        Label("Show in Recitations card", systemImage: "rectangle.stack")
                    }
                } footer: {
                    Text("Keeps this routine in the Recitations card on Today. It is always in All recitations and the Recitations widget.")
                }
                .listRowBackground(vq.card)

                if isNew && draft.items.isEmpty {
                    Section {
                        ForEach(VQRoutineTemplate.allCases.filter { $0 != .empty }) { template in
                            Button {
                                withAnimation {
                                    draft.items = template.items
                                    if template == .ruqyah {
                                        draft.overWater = VQRuqyah.shared.overWater
                                        draft.blowSeconds = VQRuqyah.shared.blowSeconds
                                    }
                                    if trimmedName.isEmpty { draft.name = "My \(template.title)" }
                                }
                            } label: {
                                Label("Copy \(template.title)", systemImage: "doc.on.doc")
                            }
                        }
                    } header: {
                        Text("Start from a preset")
                    } footer: {
                        Text("Or add your own ranges below.")
                    }
                    .listRowBackground(vq.card)
                }

                if !draft.items.isEmpty {
                    Section {
                        ForEach($draft.items) { $item in
                            NavigationLink {
                                VQCustomItemEditor(
                                    item: $item, overWater: draft.overWater, canRemove: draft.items.count > 1,
                                    onRemove: { draft.items.removeAll { $0.id == item.id } },
                                    // Leaving for the reader closes this sheet: keep what was set.
                                    onLeave: { if canSave { commit() } }
                                )
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                                    Text("\(draft.summary(item)) · ~\(draft.minutes(item)) min").font(.caption).foregroundStyle(vq.textSecondary)
                                }
                            }
                        }
                        .onMove { draft.items.move(fromOffsets: $0, toOffset: $1) }
                        .onDelete { draft.items.remove(atOffsets: $0) }
                    } header: {
                        Text("Recitations · in this order · ~\(draft.minutes) min")
                    } footer: {
                        Text("Tap one to set how many times, what follows it, or to practise it in Hifz mode. Edit to reorder or remove.")
                    }
                    .listRowBackground(vq.card)
                }

                if draft.hasBlow {
                    VQBlowSettingsSection(
                        overWater: Binding(
                            get: { draft.overWater },
                            set: { water in
                                draft.blowSeconds = VQRuqyah.blowSeconds(draft.blowSeconds, switchingFrom: draft.overWater, to: water)
                                draft.overWater = water
                            }
                        ),
                        blowSeconds: $draft.blowSeconds
                    )
                }

                Section {
                    Picker("Surah", selection: $addSura) {
                        ForEach(1 ... 114, id: \.self) { Text("\($0). \(VQSurahNames.english($0))").tag($0) }
                    }
                    .onChange(of: addSura) { _, _ in addFrom = 1; addTo = addCount }
                    Stepper(value: $addFrom, in: 1 ... addCount) {
                        LabeledContent("From ayah", value: "\(addFrom)")
                    }
                    .onChange(of: addFrom) { _, value in if addTo < value { addTo = value } }
                    Stepper(value: $addTo, in: addFrom ... addCount) {
                        LabeledContent("To ayah", value: "\(addTo)")
                    }
                    Button {
                        withAnimation { draft.items.append(.range(sura: addSura, start: addFrom, end: addTo)) }
                    } label: {
                        Label("Add \(VQCustomItem.title(sura: addSura, start: addFrom, end: addTo))", systemImage: "plus.circle.fill")
                    }
                } header: {
                    Text("Add a range")
                }
                .listRowBackground(vq.card)

                if !isNew {
                    Section {
                        Button("Duplicate") {
                            commit()
                            if store.duplicate(draft.id) != nil { router.showToast("Copy added to Recitations") }
                            dismiss()
                        }
                        Button("Delete Routine", role: .destructive) { confirmDelete = true }
                    }
                    .listRowBackground(vq.card)
                }
            }
            .environment(\.editMode, $editMode)
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle(isNew ? "New Routine" : "Edit Routine")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if canSave {
                    Button {
                        commit()
                        dismiss()
                        store.start(draft.id, router: router)
                    } label: {
                        Label("Save & Recite along · ~\(draft.minutes) min", systemImage: "play.fill")
                            .font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                            .foregroundStyle(vq.onAccentFill)
                            .background(vq.accentFill, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16).padding(.bottom, 8)
                }
            }
            .toolbar {
                if !asPage || isDirty { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        commit()
                        dismiss()
                    }
                    .disabled(!canSave)
                }
                ToolbarItem(placement: .bottomBar) {
                    if !draft.items.isEmpty {
                        Button(editMode.isEditing ? "Done Reordering" : "Reorder or Remove") {
                            withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                        }
                    }
                }
            }
            .confirmationDialog("Delete “\(trimmedName)”?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    store.delete(draft.id)
                    dismiss()
                }
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.large])
        .interactiveDismissDisabled(isDirty)
        .navigationBarBackButtonHidden(asPage && isDirty)
    }
}

/// How many times, what follows each recitation, Hifz practice, remove.
private struct VQCustomItemEditor: View {
    @Binding var item: VQCustomItem
    let overWater: Bool
    let canRemove: Bool
    let onRemove: () -> Void
    let onLeave: () -> Void
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                Picker("Times", selection: Binding(get: { item.repeats }, set: { item.repeats = VQRecitationItem.oddRepeats($0) })) {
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
                Picker("After each", selection: $item.pause) {
                    ForEach(VQRuqyahPause.allCases) { Text($0.title(overWater: overWater)).tag($0) }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("After each recitation")
            } footer: {
                if item.pause == .blow {
                    Text(overWater ? "Blow into the water. Set the time on the routine's page." : "Blow into your hands and wipe. Over water, and the time, are set on the routine's page.")
                }
            }
            .listRowBackground(vq.card)

            Section {
                Button {
                    onLeave()
                    router.practiceHifz(item.verses)
                } label: {
                    Label("Practice in Hifz mode", systemImage: "brain.head.profile")
                }
            } footer: {
                Text("Opens the reader on \(item.title) with Learning & Hifz Repeat: repeat each ayah, recite-after-me pauses and speed. This routine is saved first.")
            }
            .listRowBackground(vq.card)

            if canRemove {
                Section {
                    Button("Remove from Routine", role: .destructive) {
                        onRemove()
                        dismiss()
                    }
                }
                .listRowBackground(vq.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
