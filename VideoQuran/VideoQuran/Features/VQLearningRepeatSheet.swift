//
//  VQLearningRepeatSheet.swift
//  VideoQuran
//
//  Learning & Hifz Repeat (Android ReelsLearningRepeatSheet): ayah range, repeat each ayah,
//  repeat range, recite-after-me pause and playback speed.
//

import QuranKit
import SwiftUI

struct VQLearningRepeatSheet: View {
    let anchor: AyahNumber
    let pageVerses: [AyahNumber]
    /// Called with the chosen range after the config is applied to the player.
    let onApply: ([AyahNumber]) -> Void

    @EnvironmentObject private var player: VQAudioPlayer
    @EnvironmentObject private var settings: VQSettings
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    @State private var from: Int
    @State private var to: Int
    @State private var config: VQLearningConfig
    @State private var speed: Float
    /// Android draftRestrictToRange: off = play on past the range to the end of the surah.
    @State private var restrictToRange: Bool
    @State private var picking: PickTarget?

    private enum PickTarget: String, Identifiable {
        case from, to
        var id: String { rawValue }
    }

    private static let speeds: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5]
    private static let playOptions = [1, 2, 3, 5, 7, 10, 15, 20, 25, -1]

    init(anchor: AyahNumber, range: [AyahNumber], pageVerses: [AyahNumber], onApply: @escaping ([AyahNumber]) -> Void) {
        self.anchor = anchor
        self.pageVerses = pageVerses
        self.onApply = onApply
        let start = range.first?.ayah ?? anchor.ayah
        _from = State(initialValue: start)
        _to = State(initialValue: range.last?.ayah ?? start)
        _config = State(initialValue: VQAudioPlayer.shared.learning)
        _speed = State(initialValue: VQSettings.shared.playbackSpeed)
        _restrictToRange = State(initialValue: !range.isEmpty)
    }

    private var sura: Sura { anchor.sura }
    private var count: Int { sura.verses.count }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            preset("This Ayah") { restrictToRange = true; from = anchor.ayah; to = anchor.ayah }
                            preset("Next 5") { restrictToRange = true; from = anchor.ayah; to = min(count, anchor.ayah + 4) }
                            if let first = pageVerses.first(where: { $0.sura == sura }),
                               let last = pageVerses.last(where: { $0.sura == sura }) {
                                preset("This Page") { restrictToRange = true; from = first.ayah; to = last.ayah }
                            }
                            preset("Full Surah") { restrictToRange = config.rangePlays != 1; from = 1; to = count }
                        }
                    }
                    Stepper(value: Binding(get: { from }, set: { from = $0; restrictToRange = true }), in: 1 ... count) {
                        ayahValueRow("From", "\(sura.vqName) \(sura.suraNumber):\(from)", .from)
                    }
                    .onChange(of: from) { _, value in if to < value { to = value } }
                    Stepper(value: Binding(get: { to }, set: { to = $0; restrictToRange = true }), in: from ... count) {
                        ayahValueRow("To", "\(sura.suraNumber):\(to)", .to)
                    }
                    Toggle("Restrict playback to range", isOn: $restrictToRange)
                        .onChange(of: restrictToRange) { _, restricted in
                            if !restricted, config.rangePlays != 1 { config.rangePlays = 1 }
                        }
                } header: {
                    Text("Ayah Range")
                } footer: {
                    Text((from == to ? "Ayah \(sura.suraNumber):\(from)" : "Range \(sura.suraNumber):\(from)–\(to) • \(to - from + 1) ayahs")
                        + (restrictToRange ? "" : " • then continues to the end of the surah"))
                }
                .listRowBackground(vq.card)

                Section("Repeat") {
                    Picker("Repeat Each Ayah", selection: $config.ayahPlays) {
                        ForEach(Self.playOptions, id: \.self) { Text(VQLearningConfig.label($0)).tag($0) }
                    }
                    Picker("Repeat Range", selection: Binding(get: { config.rangePlays }, set: {
                        config.rangePlays = $0
                        if $0 != 1 { restrictToRange = true }
                    })) {
                        ForEach(Self.playOptions, id: \.self) { Text(VQLearningConfig.label($0)).tag($0) }
                    }
                }
                .listRowBackground(vq.card)

                Section("Recite-After-Me Pause") {
                    Picker("Pause", selection: $config.pause) {
                        ForEach(VQRecitePause.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(vq.card)

                Section("Playback Speed") {
                    Picker("Speed", selection: $speed) {
                        ForEach(Self.speeds, id: \.self) { Text(String(format: "%g×", $0)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(vq.card)
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle("Learning & Hifz Repeat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset") {
                        config = .off
                        speed = 1
                        from = anchor.ayah
                        to = anchor.ayah
                        restrictToRange = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply & Play") {
                        player.learning = config
                        settings.playbackSpeed = speed
                        dismiss()
                        onApply(VQQuranRepository.shared.verses(sura: sura.suraNumber, from: from, to: restrictToRange ? to : count))
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.medium, .large])
        .sheet(item: $picking) { target in
            VQAyahPickerSheet(
                range: target == .from ? 1 ... count : from ... count,
                selected: target == .from ? from : to
            ) { chosen in
                restrictToRange = true
                if target == .from { from = chosen } else { to = chosen }
            }
        }
    }

    /// Tapping the number opens Android's "Choose Ayah" grid; the stepper still nudges ±1.
    private func ayahValueRow(_ title: String, _ value: String, _ target: PickTarget) -> some View {
        HStack(spacing: 6) {
            Text(title).foregroundStyle(vq.textSecondary)
            Button { picking = target } label: {
                HStack(spacing: 2) {
                    Text(value).fontWeight(.semibold).foregroundStyle(vq.textPrimary)
                    Image(systemName: "chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(vq.textSecondary)
                }
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("\(title) \(value), choose ayah")
        }
    }

    private func preset(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.footnote.weight(.semibold))
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
    }
}

/// Android AyahNumberPickerDialog: a grid of ayah numbers, scrolled to the current one.
struct VQAyahPickerSheet: View {
    let range: ClosedRange<Int>
    let selected: Int
    let onSelect: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.vq) private var vq

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                        ForEach(Array(range), id: \.self) { number in
                            Button {
                                onSelect(number)
                                dismiss()
                            } label: {
                                Text("\(number)")
                                    .font(.callout.weight(number == selected ? .bold : .medium)).monospacedDigit()
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .background(number == selected ? (vq.isDark ? hex(0x6FD3B8) : vq.accent) : vq.card,
                                                in: RoundedRectangle(cornerRadius: 10))
                                    .foregroundStyle(number == selected ? (vq.isDark ? Color.black : .white) : vq.textPrimary)
                            }
                            .buttonStyle(.plain)
                            .id(number)
                        }
                    }
                    .padding()
                }
                .onAppear { proxy.scrollTo(selected, anchor: .center) }
            }
            .background(vq.background)
            .navigationTitle("Choose Ayah")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }
}

/// Live status while a learning session plays: "Ayah 2/3 · Range 1/∞" or the recite countdown.
struct VQLearningStatus: View {
    @EnvironmentObject private var player: VQAudioPlayer
    var color: Color

    var body: some View {
        if let remaining = player.recitePauseRemaining {
            Button { player.skipRecitePause() } label: {
                Label("Recite… \(remaining)s", systemImage: "mic")
                    .font(.footnote.weight(.semibold).monospacedDigit())
            }
            .foregroundStyle(color)
        } else if player.learning.isActive, player.phase.isActive {
            let ayahTotal = player.learning.ayahPlays == -1 ? "∞" : "\(player.learning.ayahPlays)"
            let rangeTotal = player.learning.rangePlays == -1 ? "∞" : "\(player.learning.rangePlays)"
            Text("Ayah \(player.ayahPlayIndex)/\(ayahTotal) · Range \(player.rangePlayIndex)/\(rangeTotal)")
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundStyle(color.opacity(0.8))
        }
    }
}
