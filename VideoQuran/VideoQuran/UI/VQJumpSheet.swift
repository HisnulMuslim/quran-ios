//
//  VQJumpSheet.swift
//  VideoQuran
//
//  "Jump to Ayah" (Android reels_jump_*): Page Number (1 – 604) or Surah & Ayah,
//  with Share as Video and Go.
//

import QuranKit
import SwiftUI

struct VQJumpSheet: View {
    let current: AyahNumber?

    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    private enum Mode: String, CaseIterable, Identifiable {
        case surah = "Surah & Ayah", page = "Page Number"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .surah
    @State private var page = 1
    @State private var sura = 1
    @State private var ayah = 1

    private var info: VQSurahInfo { VQQuranRepository.shared.surahs[sura - 1] }

    private var destination: AyahNumber? {
        switch mode {
        case .page: VQQuranRepository.shared.page(page)?.firstVerse
        case .surah: VQQuranRepository.shared.verse(sura: sura, ayah: min(ayah, info.ayahCount))
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Jump by", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                switch mode {
                case .page:
                    Section {
                        Stepper(value: $page, in: 1 ... VQQuranRepository.pageCount) {
                            numberField("Page", value: $page, range: 1 ... VQQuranRepository.pageCount)
                        }
                    } footer: {
                        Text("1 – \(VQQuranRepository.pageCount)")
                    }
                    .listRowBackground(vq.card)
                case .surah:
                    Section {
                        Picker("Surah", selection: $sura) {
                            ForEach(VQQuranRepository.shared.surahs) { surah in
                                HStack {
                                    Text("\(surah.number). \(surah.name)")
                                    Spacer()
                                    Text(surah.arabicName).font(.custom(.arabic, size: 16)).foregroundStyle(vq.textSecondary)
                                }
                                .tag(surah.number)
                            }
                        }
                        .pickerStyle(.navigationLink)
                        .onChange(of: sura) { _, _ in ayah = 1 }
                        Stepper(value: $ayah, in: 1 ... info.ayahCount) {
                            numberField("Ayah", value: $ayah, range: 1 ... info.ayahCount)
                        }
                    } footer: {
                        Text("Ayah 1 – \(info.ayahCount)")
                    }
                    .listRowBackground(vq.card)
                }

                if let destination {
                    Section("Destination") {
                        LabeledContent("\(destination.sura.vqName) : \(destination.ayah)", value: "Page \(destination.page.pageNumber)")
                        Button {
                            dismiss()
                            VQShare.present(verses: [destination], asVideo: true)
                        } label: {
                            Label("Share as Video", systemImage: "film")
                        }
                    }
                    .listRowBackground(vq.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle("Jump to Ayah")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Go", action: go).fontWeight(.semibold) }
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.medium, .large])
        .onAppear {
            guard let start = current ?? VQQuranRepository.shared.verse(sura: 1, ayah: 1) else { return }
            sura = start.sura.suraNumber
            ayah = start.ayah
            page = start.page.pageNumber
        }
    }

    private func numberField(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack {
            Text(title)
            TextField(title, value: Binding(
                get: { value.wrappedValue },
                set: { value.wrappedValue = min(max($0, range.lowerBound), range.upperBound) }
            ), format: .number)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
        }
    }

    private func go() {
        guard let destination else { return }
        dismiss()
        switch mode {
        case .page: router.openReader(VQReaderTarget(page: page))
        case .surah: router.openReader(VQReaderTarget(verse: destination, select: true))
        }
    }
}
