//
//  VQAudioManager.swift
//  VideoQuran
//
//  Offline Audio Manager (Android ReelsAudioManager sheet): per-reciter offline stats, per-surah
//  download / remove, Download All and Remove All. Files live in the shared reciter folders the
//  player and video exporter already read from (Documents/audio_files/<reciter>).
//

import QuranAudio
import QuranKit
import QuranViewFeature
import ReciterService
import SwiftUI

struct VQReciterAudioStats: Equatable {
    var downloaded: Set<Int> = []
    var bytes: Int64 = 0
}

@MainActor
final class VQAudioManager: ObservableObject {
    static let shared = VQAudioManager()

    @Published private(set) var stats: [Int: VQReciterAudioStats] = [:]
    /// reciter id → (sura number → 0…1 progress) for surahs downloading now.
    @Published private(set) var progress: [Int: [Int: Double]] = [:]
    @Published private(set) var downloadAllReciterId: Int?
    @Published var errorMessage: String?

    private let exporter = AyahVideoExporter(appHost: VQConstants.appHost)
    private var downloadAllTask: Task<Void, Never>?

    var totalDownloadedSuras: Int { stats.values.reduce(0) { $0 + $1.downloaded.count } }
    var totalBytes: Int64 { stats.values.reduce(0) { $0 + $1.bytes } }

    func refresh(_ options: [AyahReciterOption]) async {
        for option in options { await refresh(option.reciter, id: option.id) }
    }

    func refresh(_ reciter: Reciter, id: Int) async {
        let result = await Task.detached(priority: .utility) { Self.scan(reciter) }.value
        stats[id] = result
    }

    nonisolated private static func scan(_ reciter: Reciter) -> VQReciterAudioStats {
        let folder = reciter.localFolder().url
        guard FileManager.default.fileExists(atPath: folder.path) else { return VQReciterAudioStats() }
        var downloaded = Set<Int>()
        for sura in VQContainer.quran.suras where isDownloaded(sura, reciter: reciter) {
            downloaded.insert(sura.suraNumber)
        }
        return VQReciterAudioStats(downloaded: downloaded, bytes: VQCacheManager.directorySize(folder))
    }

    nonisolated private static func files(of sura: Sura, reciter: Reciter) -> [URL] {
        switch reciter.audioType {
        case .gapless: [reciter.localURL(sura: sura).url]
        case .gapped: sura.verses.map { reciter.localURL(ayah: $0).url }
        }
    }

    nonisolated private static func isDownloaded(_ sura: Sura, reciter: Reciter) -> Bool {
        files(of: sura, reciter: reciter).allSatisfy { url in
            ((try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0) > 0
        }
    }

    func isDownloading(_ sura: Int, reciterId: Int) -> Bool { progress[reciterId]?[sura] != nil }

    func download(_ sura: Sura, option: AyahReciterOption) async {
        guard !isDownloading(sura.suraNumber, reciterId: option.id) else { return }
        progress[option.id, default: [:]][sura.suraNumber] = 0
        defer { progress[option.id]?[sura.suraNumber] = nil }
        do {
            _ = try await exporter.resolveAudio(for: sura.verses, reciterId: option.id) { [weak self] update in
                if let percent = update.percent {
                    self?.progress[option.id]?[sura.suraNumber] = Double(percent) / 100
                }
            }
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
        await refresh(option.reciter, id: option.id)
    }

    func downloadAll(option: AyahReciterOption) {
        guard downloadAllReciterId == nil else { return }
        downloadAllReciterId = option.id
        downloadAllTask = Task {
            let done = stats[option.id]?.downloaded ?? []
            for sura in VQContainer.quran.suras where !done.contains(sura.suraNumber) {
                if Task.isCancelled { break }
                await download(sura, option: option)
                if errorMessage != nil { break }
            }
            downloadAllReciterId = nil
            downloadAllTask = nil
        }
    }

    func cancelDownloadAll() {
        downloadAllTask?.cancel()
    }

    func remove(_ sura: Sura, option: AyahReciterOption) async {
        for url in Self.files(of: sura, reciter: option.reciter) { try? FileManager.default.removeItem(at: url) }
        await refresh(option.reciter, id: option.id)
    }

    func removeAll(option: AyahReciterOption) async {
        cancelDownloadAll()
        try? FileManager.default.removeItem(at: option.reciter.localFolder().url)
        await refresh(option.reciter, id: option.id)
    }
}

// MARK: - Views

struct VQAudioManagerSheet: View {
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VQAudioManagerList()
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
    }
}

/// Reciters with offline stats; pushes the per-surah detail.
struct VQAudioManagerList: View {
    @EnvironmentObject private var player: VQAudioPlayer
    @ObservedObject private var manager = VQAudioManager.shared
    @Environment(\.vq) private var vq
    @State private var query = ""
    @State private var checkingUpdates = false

    private var filtered: [AyahReciterOption] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return player.reciters }
        return player.reciters.filter { VQAudioPlayer.displayName($0).localizedCaseInsensitiveContains(trimmed) }
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Offline Audio", systemImage: "arrow.down.circle.fill").font(.headline).foregroundStyle(vq.textPrimary)
                    Text(summary).font(.subheadline).foregroundStyle(vq.textSecondary)
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(vq.card)

            Section("Reciters") {
                ForEach(filtered, id: \.id) { option in
                    NavigationLink {
                        VQReciterAudioDetail(option: option)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(VQAudioPlayer.displayName(option)).foregroundStyle(vq.textPrimary)
                                if option.id == player.selectedReciterId {
                                    Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(.tint)
                                }
                            }
                            if let stats = manager.stats[option.id], !stats.downloaded.isEmpty {
                                Text(stats.downloaded.count == 1
                                    ? "1 surah • \(VQCacheManager.format(stats.bytes))"
                                    : "\(stats.downloaded.count) surahs • \(VQCacheManager.format(stats.bytes))")
                                    .font(.caption).foregroundStyle(vq.textSecondary)
                            }
                        }
                    }
                }
            }
            .listRowBackground(vq.card)
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .searchable(text: $query, prompt: "Search reciters…")
        .navigationTitle("Offline Audio Manager")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if checkingUpdates {
                    ProgressView()
                } else {
                    Button { Task { await checkForUpdates() } } label: { Image(systemName: "arrow.clockwise") }
                        .accessibilityLabel("Check for updates")
                }
            }
        }
        .task {
            if player.reciters.isEmpty { await player.loadReciters() }
            await manager.refresh(player.reciters)
        }
    }

    /// Android ReelsAudioManager refresh button: reciter catalog, then outdated audio/timings.
    private func checkForUpdates() async {
        checkingUpdates = true
        defer { checkingUpdates = false }
        await DynamicReciterCatalog.shared.fetchAndCacheIfNeeded(baseURL: VQConstants.appHost, forceRefresh: true)
        do {
            let result = try await VQContainer.shared.audioUpdater.checkNow()
            await player.loadReciters()
            await manager.refresh(player.reciters)
            let cleared = result.removedDatabases + result.removedAudioFiles
            VQRouter.shared.showToast(result.hasAnyUpdates
                ? "Refreshed \(cleared) outdated audio/timing file(s). They will re-download automatically on next play."
                : "Audio & timings are up to date")
        } catch {
            VQRouter.shared.showToast(error.localizedDescription)
        }
    }

    private var summary: String {
        let count = manager.totalDownloadedSuras
        if count == 0 { return "Download reciters for offline playback & free up storage anytime" }
        let size = VQCacheManager.format(manager.totalBytes)
        return count == 1 ? "1 surah downloaded • \(size)" : "\(count) surahs downloaded • \(size)"
    }
}

struct VQReciterAudioDetail: View {
    let option: AyahReciterOption
    @ObservedObject private var manager = VQAudioManager.shared
    @Environment(\.vq) private var vq
    @State private var query = ""
    @State private var confirmRemoveAll = false

    private var stats: VQReciterAudioStats { manager.stats[option.id] ?? VQReciterAudioStats() }
    private var allDownloaded: Bool { stats.downloaded.count == VQContainer.quran.suras.count }
    private var downloadingAll: Bool { manager.downloadAllReciterId == option.id }

    private var surahs: [VQSurahInfo] {
        let all = VQQuranRepository.shared.surahs
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return all }
        return all.filter { "\($0.number)" == trimmed || $0.name.localizedCaseInsensitiveContains(trimmed) }
    }

    var body: some View {
        List {
            Section {
                Text("\(stats.downloaded.count) of \(VQContainer.quran.suras.count) surahs • \(VQCacheManager.format(stats.bytes))")
                    .foregroundStyle(vq.textSecondary)
                if downloadingAll {
                    HStack {
                        ProgressView()
                        Text("\(stats.downloaded.count)/\(VQContainer.quran.suras.count) • \(VQCacheManager.format(stats.bytes))")
                            .font(.subheadline.monospacedDigit())
                        Spacer()
                        Button("Cancel") { manager.cancelDownloadAll() }
                    }
                } else if allDownloaded {
                    Label("All 114 Downloaded", systemImage: "checkmark.circle.fill").foregroundStyle(.tint)
                } else {
                    Button { manager.downloadAll(option: option) } label: { Label("Download All", systemImage: "arrow.down.circle") }
                }
                if !stats.downloaded.isEmpty {
                    Button(role: .destructive) { confirmRemoveAll = true } label: { Label("Remove All", systemImage: "trash") }
                }
            }
            .listRowBackground(vq.card)

            Section("Surahs") {
                ForEach(surahs) { surah in
                    row(surah)
                }
            }
            .listRowBackground(vq.card)
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .searchable(text: $query, prompt: "Filter surah by name or number…")
        .navigationTitle(VQAudioPlayer.displayName(option))
        .navigationBarTitleDisplayMode(.inline)
        .task { await manager.refresh(option.reciter, id: option.id) }
        .confirmationDialog("Remove Offline Audio?", isPresented: $confirmRemoveAll, titleVisibility: .visible) {
            Button("Remove All", role: .destructive) { Task { await manager.removeAll(option: option) } }
        } message: {
            Text("Delete all downloaded surahs for \(VQAudioPlayer.displayName(option)) (\(VQCacheManager.format(stats.bytes)))?")
        }
        .alert("Download failed. Check your connection and try again.", isPresented: Binding(
            get: { manager.errorMessage != nil }, set: { if !$0 { manager.errorMessage = nil } }
        )) { Button("OK", role: .cancel) {} } message: { Text(manager.errorMessage ?? "") }
    }

    @ViewBuilder
    private func row(_ surah: VQSurahInfo) -> some View {
        let number = surah.number
        let downloaded = stats.downloaded.contains(number)
        HStack(spacing: 12) {
            Text("\(number)").font(.footnote.monospacedDigit()).foregroundStyle(vq.textSecondary).frame(width: 28)
            Text(surah.name).foregroundStyle(vq.textPrimary)
            Spacer()
            if let value = manager.progress[option.id]?[number] {
                ProgressView(value: value).frame(width: 60)
            } else if downloaded {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint).accessibilityLabel("Downloaded")
            } else {
                Button { Task { await manager.download(surah.sura, option: option) } } label: {
                    Image(systemName: "arrow.down.circle").font(.title3)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Download \(surah.name)")
            }
        }
        .swipeActions {
            if downloaded {
                Button(role: .destructive) { Task { await manager.remove(surah.sura, option: option) } } label: {
                    Label("Remove", systemImage: "trash")
                }
            }
        }
    }
}
