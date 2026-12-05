//
//  VQBackdrop.swift
//  VideoQuran
//
//  Video Mode / For You backgrounds from the shared `backgrounds.json` catalog
//  (Android RemoteBackgroundRepository): looping muted video, still photo with gentle
//  motion, or the calm emerald gradient.
//

import AVFoundation
import QuranViewFeature
import SwiftUI
import UIKit

enum VQBackdropMedia: Equatable {
    case gradient(Int)
    case video(URL)
    case photo(UIImage)
}

@MainActor
final class VQBackdropStore: ObservableObject {
    static let shared = VQBackdropStore()

    @Published private(set) var items: [RemoteAyahBackgroundItem] = []
    private let service = RemoteBackgroundService.shared

    var videos: [RemoteAyahBackgroundItem] { items.filter(\.isVideo) }
    var photos: [RemoteAyahBackgroundItem] { items.filter { !$0.isVideo } }

    private init() {
        items = service.cachedCatalog() ?? []
    }

    func loadCatalog() async {
        if let fetched = try? await service.fetchCatalog(), !fetched.isEmpty {
            items = fetched
        }
    }

    /// Resolves the Video Mode choice. Auto uses the first ambient loop video, like Android.
    func media(for choice: VQBackdropChoice, gradientIndex: Int) async -> VQBackdropMedia {
        if items.isEmpty { await loadCatalog() }
        switch choice {
        case .calmGradient:
            return .gradient(gradientIndex)
        case .autoAmbient:
            guard let first = videos.first else { return .gradient(gradientIndex) }
            return await media(for: first) ?? .gradient(gradientIndex)
        case .item(let id):
            guard let item = items.first(where: { $0.id == id }) else { return .gradient(gradientIndex) }
            return await media(for: item) ?? .gradient(gradientIndex)
        }
    }

    /// Resolves a feed entry's `backgroundId`, falling back to a deterministic catalog video.
    func media(forBackgroundId id: String?, fallbackIndex: Int) async -> VQBackdropMedia {
        if items.isEmpty { await loadCatalog() }
        if let id, let item = items.first(where: { $0.id == id }), let media = await media(for: item) {
            return media
        }
        let pool = videos
        guard !pool.isEmpty else { return .gradient(fallbackIndex) }
        return await media(for: pool[abs(fallbackIndex) % pool.count]) ?? .gradient(fallbackIndex)
    }

    func media(for item: RemoteAyahBackgroundItem) async -> VQBackdropMedia? {
        if item.isVideo {
            if let url = try? await service.downloadAndCacheVideo(for: item) { return .video(url) }
            return nil
        }
        if let image = try? await service.downloadAndCacheImage(for: item) { return .photo(image) }
        return nil
    }

    func thumbnail(for item: RemoteAyahBackgroundItem) async -> UIImage? {
        if let cached = service.cachedMemoryThumbnail(for: item.id) { return cached }
        return await service.loadThumbnail(for: item)
    }
}

/// Full-bleed backdrop with a readability scrim.
struct VQBackdropView: View {
    let media: VQBackdropMedia?
    var scrim: Double = 0.35

    var body: some View {
        ZStack {
            switch media {
            case .video(let url):
                VQLoopingVideo(url: url)
            case .photo(let image):
                VQGentleMotionImage(image: image)
            case .gradient(let index):
                VQPalette.gradient(index)
            case nil:
                VQPalette.gradient(0)
            }
            Color.black.opacity(scrim)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.4), value: media)
    }
}

/// "Gentle Motion on Still Photos": a slow breathing zoom.
private struct VQGentleMotionImage: View {
    let image: UIImage
    @State private var zoomed = false

    var body: some View {
        GeometryReader { proxy in
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height)
                .scaleEffect(zoomed ? 1.08 : 1.0)
                .clipped()
                .onAppear {
                    withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) { zoomed = true }
                }
        }
    }
}

/// Muted, seamlessly looping aspect-fill video.
struct VQLoopingVideo: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        view.load(url)
        return view
    }

    func updateUIView(_ view: PlayerView, context: Context) {
        if view.currentURL != url { view.load(url) }
    }

    static func dismantleUIView(_ view: PlayerView, coordinator: ()) {
        view.stop()
    }

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        let player = AVQueuePlayer()
        private var looper: AVPlayerLooper?
        private(set) var currentURL: URL?

        override init(frame: CGRect) {
            super.init(frame: frame)
            player.isMuted = true
            player.preventsDisplaySleepDuringVideoPlayback = false
            (layer as? AVPlayerLayer)?.player = player
            (layer as? AVPlayerLayer)?.videoGravity = .resizeAspectFill
            backgroundColor = .black
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        private var observers: [NSObjectProtocol] = []
        private var statusObservation: NSKeyValueObservation?
        private var isDismantled = false

        func load(_ url: URL) {
            currentURL = url
            isDismantled = false
            player.removeAllItems()
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
            player.play()
            observeResumeTriggers()
        }

        func stop() {
            isDismantled = true
            player.pause()
        }

        /// iOS pauses video players when the app backgrounds, on audio interruptions (calls, Siri),
        /// and when a streamed item stalls; without this the backdrop froze on one frame.
        private func observeResumeTriggers() {
            guard observers.isEmpty else { return }
            let center = NotificationCenter.default
            let names: [Notification.Name] = [
                UIApplication.didBecomeActiveNotification,
                AVAudioSession.interruptionNotification,
                .AVPlayerItemPlaybackStalled,
                .AVPlayerItemFailedToPlayToEndTime,
            ]
            observers = names.map { name in
                center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self?.resumeIfNeeded() }
                }
            }
            statusObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
                guard player.timeControlStatus == .paused else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self?.resumeIfNeeded() }
            }
        }

        private func resumeIfNeeded() {
            guard !isDismantled, window != nil, UIApplication.shared.applicationState == .active,
                  player.timeControlStatus == .paused else { return }
            if player.items().isEmpty, let currentURL {
                load(currentURL)
            } else {
                player.play()
            }
        }

        deinit {
            observers.forEach(NotificationCenter.default.removeObserver)
        }
    }
}

/// "Video & Photo Background" sheet.
struct VQBackdropPickerSheet: View {
    @EnvironmentObject private var settings: VQSettings
    @StateObject private var store = VQBackdropStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vq) private var vq

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    option(
                        .autoAmbient, "Auto Ambient Video",
                        "Automatically uses a calm looping studio video when available", "sparkles.tv"
                    )
                    option(
                        .calmGradient, "Calm Gradient (Max Battery Saver)",
                        "Serene emerald & gold gradient with zero background media decoding", "circle.lefthalf.filled"
                    )
                    if !store.photos.isEmpty {
                        VQSectionLabel(text: "Still Photos (Battery Saver)")
                        grid(store.photos)
                    }
                    if !store.videos.isEmpty {
                        VQSectionLabel(text: "Ambient Loop Videos")
                        grid(store.videos)
                    }
                }
                .padding()
            }
            .background(vq.background)
            .navigationTitle("Video & Photo Background")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task { await store.loadCatalog() }
        }
        .presentationDetents([.medium, .large])
    }

    private func option(_ choice: VQBackdropChoice, _ title: String, _ subtitle: String, _ icon: String) -> some View {
        let selected = settings.backdrop == choice
        return Button { settings.backdrop = choice } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.title3).frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(subtitle).font(.caption).foregroundStyle(vq.textSecondary)
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            }
            .foregroundStyle(vq.textPrimary)
            .padding(12)
            .background(vq.card, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? vq.activeBorder : vq.stroke, lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
    }

    private func grid(_ items: [RemoteAyahBackgroundItem]) -> some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(items) { item in
                VQBackdropThumb(item: item, selected: settings.backdrop == .item(item.id))
                    .onTapGesture { settings.backdrop = .item(item.id) }
            }
        }
    }
}

private struct VQBackdropThumb: View {
    let item: RemoteAyahBackgroundItem
    let selected: Bool
    @State private var image: UIImage?
    @Environment(\.vq) private var vq

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Rectangle().fill(vq.elevated)
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            }
            if item.isVideo {
                Image(systemName: "play.fill").font(.caption2).foregroundStyle(.white).padding(6)
            }
        }
        .aspectRatio(9 / 14, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? vq.activeBorder : .clear, lineWidth: 3))
        .accessibilityLabel(item.name)
        .task { image = await VQBackdropStore.shared.thumbnail(for: item) }
    }
}
