//
//  VQMyVideosView.swift
//  VideoQuran
//
//  Port of the My Videos tab: "Generated Videos" plus the Select Ayahs builder that opens
//  the Edit Studio for a new video.
//

import AVKit
import QuranKit
import QuranViewFeature
import SwiftUI

struct VQMyVideosView: View {
    @Environment(\.vq) private var vq
    @State private var showCreateSheet = false

    var body: some View {
        NavigationStack {
            // Shared with Kannada Quran (QuranViewFeature GeneratedVideosView). Video Quran adds the
            // ayah picker as the empty state and a "+" that opens it as a sheet once videos exist.
            GeneratedVideosView(onCreate: { showCreateSheet = true }) {
                VQCreateVideoCard(isFirst: true, ctaTitle: "Create Video") { verses in
                    VQShare.present(verses: verses, asVideo: true)
                }
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
        }
        .onReceive(NotificationCenter.default.publisher(for: GeneratedVideoLibrary.willPlayNotification)) { _ in
            VQAudioPlayer.shared.stop()
        }
        .sheet(isPresented: $showCreateSheet) {
            NavigationStack {
                ScrollView {
                    VQCreateVideoCard(isFirst: false, ctaTitle: "Open in Edit Studio") { verses in
                        showCreateSheet = false
                        // Present the studio once the sheet has gone.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                            VQShare.present(verses: verses, asVideo: true)
                        }
                    }
                    .padding(16)
                }
                .background(vq.background)
                .navigationTitle("Create Video")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showCreateSheet = false } }
                }
            }
            .presentationDetents([.medium, .large])
            .vqThemed()
        }
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.environment["VQ_CREATE_SHEET"] != nil, !GeneratedVideoLibrary.shared.videos.isEmpty {
                showCreateSheet = true
            }
        }
        #endif
    }
}

/// "Create your first Quran video" — Select Ayahs builder.
private struct VQCreateVideoCard: View {
    let isFirst: Bool
    let ctaTitle: String
    let onCreate: ([AyahNumber]) -> Void

    @EnvironmentObject private var settings: VQSettings
    @Environment(\.vq) private var vq
    @State private var sura = 1
    @State private var start = 1
    @State private var end = 1
    @State private var didSeed = false

    private var info: VQSurahInfo { VQQuranRepository.shared.surahs[sura - 1] }
    private var count: Int { end - start + 1 }

    var body: some View {
        VStack(spacing: 16) {
            if isFirst {
                VStack(spacing: 6) {
                    Image(systemName: "film.stack").font(.largeTitle).foregroundStyle(vq.textSecondary).padding(.bottom, 4)
                    Text("Create your first Quran video").font(.title3.weight(.bold)).foregroundStyle(vq.textPrimary)
                    Text("Select a Surah and ayah range below to customize in Edit Studio")
                        .font(.subheadline).foregroundStyle(vq.textSecondary).multilineTextAlignment(.center)
                }
                .padding(.top, 8)
            }

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Select Ayahs").font(.headline).foregroundStyle(vq.textPrimary)
                        Text("\(count) selected · Surah has \(info.ayahCount) ayahs").font(.caption).foregroundStyle(vq.textSecondary)
                    }
                    Spacer()
                    VQBadge(text: count == 1 ? "\(sura):\(start)" : "\(sura):\(start)–\(end)")
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Surah").font(.caption.weight(.semibold)).foregroundStyle(vq.textSecondary)
                    HStack {
                        Menu {
                            ForEach(VQQuranRepository.shared.surahs) { surah in
                                Button("\(surah.number). \(surah.name)") { setSura(surah.number) }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text("\(sura). \(info.name)").font(.subheadline.weight(.semibold))
                                Text(info.arabicName).font(.custom(.arabic, size: 16))
                                Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                            }
                            .foregroundStyle(vq.textPrimary)
                        }
                        .accessibilityLabel("Select Surah")
                        Spacer()
                        stepper(value: sura, range: 1 ... 114) { setSura($0) }
                    }
                }

                row("Start Ayah", value: start, range: 1 ... info.ayahCount) { value in
                    start = value
                    if end < start { end = start }
                }
                row("End Ayah", value: end, range: start ... info.ayahCount) { end = $0 }

                HStack(spacing: 8) {
                    ForEach([1, 2, 3, 5], id: \.self) { size in
                        let selected = count == size
                        Button { end = min(info.ayahCount, start + size - 1) } label: {
                            Text(size == 1 ? "1 Ayah" : "\(size) Ayahs")
                                .font(.footnote.weight(.semibold))
                                .frame(maxWidth: .infinity).padding(.vertical, 9)
                                .foregroundStyle(selected ? vq.onAccentFill : vq.textPrimary)
                                .background(selected ? vq.accentFill : vq.pillBg, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                VQPill(filled: true, action: {
                    onCreate(VQQuranRepository.shared.verses(sura: sura, from: start, to: end))
                }) {
                    Label(ctaTitle, systemImage: "film")
                }
            }
            .padding(16)
            .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(vq.stroke, lineWidth: 1))
        }
        .onAppear {
            guard !didSeed else { return }
            didSeed = true
            if let first = VQQuranRepository.shared.page(settings.lastReadPage)?.firstVerse {
                sura = first.sura.suraNumber
                start = first.ayah
                end = first.ayah
            }
        }
    }

    private func setSura(_ value: Int) {
        sura = value
        start = 1
        end = 1
    }

    private func row(_ title: String, value: Int, range: ClosedRange<Int>, set: @escaping (Int) -> Void) -> some View {
        HStack {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
            Spacer()
            stepper(value: value, range: range, set: set)
        }
    }

    private func stepper(value: Int, range: ClosedRange<Int>, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 12) {
            Button { set(max(range.lowerBound, value - 1)) } label: { Image(systemName: "minus") }
                .disabled(value <= range.lowerBound)
                .accessibilityLabel("Decrease")
            Text("\(value)").font(.subheadline.weight(.bold)).monospacedDigit().frame(minWidth: 30)
            Button { set(min(range.upperBound, value + 1)) } label: { Image(systemName: "plus") }
                .disabled(value >= range.upperBound)
                .accessibilityLabel("Increase")
        }
        .buttonStyle(.plain)
        .foregroundStyle(vq.textPrimary)
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(vq.pillBg, in: Capsule())
    }
}


