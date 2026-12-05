//
//  GeneratedVideosView.swift
//  Quran
//
//  "My Videos" gallery shared by Kannada Quran (Settings, Share Studio) and Video Quran (tab).
//  Android GeneratedVideosActivity: running export card, video grid, play / share / save / delete,
//  Delete All, and an empty state.
//

import AVKit
import Localization
import SwiftUI
import UIKit

@available(iOS 16.0, *)
public struct GeneratedVideosView<EmptyContent: View>: View {
    @ObservedObject private var library = GeneratedVideoLibrary.shared
    @ObservedObject private var exports = AyahVideoExportCoordinator.shared
    @State private var playing: GeneratedVideo?
    @State private var pendingDelete: GeneratedVideo?
    @State private var confirmDeleteAll = false
    @State private var toast: String?

    private let onCreate: (() -> Void)?
    private let emptyContent: EmptyContent

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    /// - Parameters:
    ///   - onCreate: shows a "Create Video" toolbar button once videos exist (Video Quran).
    ///   - emptyContent: replaces the default empty state (Video Quran's ayah picker).
    public init(onCreate: (() -> Void)? = nil, @ViewBuilder emptyContent: () -> EmptyContent) {
        self.onCreate = onCreate
        self.emptyContent = emptyContent()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let job = exports.running {
                    ExportProgressRow(job: job) { exports.cancel() }
                }
                if library.videos.isEmpty {
                    if EmptyContent.self == EmptyView.self {
                        defaultEmptyState
                    } else {
                        emptyContent
                    }
                } else {
                    HStack(spacing: 8) {
                        Text(lChoice(kn: "ರಚಿಸಿದ ವೀಡಿಯೊಗಳು", en: "Generated Videos", ar: "الفيديوهات المُنشأة"))
                            .font(.title3.weight(.bold))
                        Text("\(library.videos.count)")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                    }
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(library.videos) { video in
                            GeneratedVideoTile(video: video)
                                .onTapGesture { playing = video }
                                .contextMenu { actions(for: video) }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityHint(lChoice(kn: "ಪ್ಲೇ ಮಾಡಿ", en: "Play video", ar: "تشغيل الفيديو"))
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .background(Color(UIColor.systemGroupedBackground))
        .navigationTitle(lChoice(kn: "ನನ್ನ ವೀಡಿಯೊಗಳು", en: "My Videos", ar: "فيديوهاتي"))
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if !library.videos.isEmpty {
                    Menu {
                        Button(role: .destructive) { confirmDeleteAll = true } label: {
                            Label(lChoice(kn: "ಎಲ್ಲವನ್ನೂ ಅಳಿಸಿ", en: "Delete All", ar: "حذف الكل"), systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel(lChoice(kn: "ಇನ್ನಷ್ಟು", en: "More", ar: "المزيد"))
                    if let onCreate {
                        Button(action: onCreate) {
                            Label(lChoice(kn: "ವೀಡಿಯೊ ರಚಿಸಿ", en: "Create Video", ar: "إنشاء فيديو"), systemImage: "plus")
                        }
                    }
                }
            }
        }
        .sheet(item: $playing) { video in
            GeneratedVideoPlayerSheet(video: video) { message in showToast(message) }
        }
        .confirmationDialog(
            lChoice(kn: "ವೀಡಿಯೊ ಅಳಿಸಬೇಕೇ?", en: "Delete generated video?", ar: "حذف الفيديو؟"),
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { video in
            Button(lChoice(kn: "ಅಳಿಸಿ", en: "Delete", ar: "حذف"), role: .destructive) { library.delete(video) }
        } message: { _ in
            Text(lChoice(
                kn: "ಇದು ವೀಡಿಯೊವನ್ನು ನನ್ನ ವೀಡಿಯೊಗಳಿಂದ ತೆಗೆದುಹಾಕುತ್ತದೆ. ಫೋಟೋಗಳಲ್ಲಿ ಉಳಿಸಿದ ಪ್ರತಿ ಹಾಗೆಯೇ ಉಳಿಯುತ್ತದೆ.",
                en: "This removes the video from My Videos. Any copy already saved to Photos stays on your device.",
                ar: "سيؤدي هذا إلى إزالة الفيديو من فيديوهاتي. تبقى أي نسخة محفوظة في الصور على جهازك."
            ))
        }
        .confirmationDialog(
            lChoice(kn: "ಎಲ್ಲಾ ವೀಡಿಯೊಗಳನ್ನು ಅಳಿಸಬೇಕೇ?", en: "Delete all generated videos?", ar: "حذف جميع الفيديوهات؟"),
            isPresented: $confirmDeleteAll,
            titleVisibility: .visible
        ) {
            Button(lChoice(kn: "ಎಲ್ಲವನ್ನೂ ಅಳಿಸಿ", en: "Delete All", ar: "حذف الكل"), role: .destructive) {
                library.deleteAll()
                showToast(lChoice(kn: "ಎಲ್ಲಾ ವೀಡಿಯೊಗಳನ್ನು ಅಳಿಸಲಾಗಿದೆ", en: "All generated videos deleted", ar: "تم حذف جميع الفيديوهات"))
            }
        } message: {
            Text(lChoice(
                kn: "ಇದು ನನ್ನ ವೀಡಿಯೊಗಳಿಂದ ಎಲ್ಲಾ \(library.videos.count) ವೀಡಿಯೊಗಳನ್ನು ತೆಗೆದುಹಾಕುತ್ತದೆ. ಫೋಟೋಗಳಲ್ಲಿ ಉಳಿಸಿದ ಪ್ರತಿಗಳು ಉಳಿಯುತ್ತವೆ.",
                en: "This removes all \(library.videos.count) videos from My Videos. Any copies already saved to Photos stay on your device.",
                ar: "سيؤدي هذا إلى إزالة جميع الفيديوهات (\(library.videos.count)) من فيديوهاتي. تبقى النسخ المحفوظة في الصور على جهازك."
            ))
        }
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Color.black.opacity(0.85)))
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(), value: toast)
    }

    @ViewBuilder
    private func actions(for video: GeneratedVideo) -> some View {
        ShareLink(item: video.url) {
            Label(lChoice(kn: "ಹಂಚಿಕೊಳ್ಳಿ", en: "Share", ar: "مشاركة"), systemImage: "square.and.arrow.up")
        }
        Button {
            Task {
                let error = await library.saveToPhotos(video)
                showToast(error ?? lChoice(kn: "ಫೋಟೋಗಳಿಗೆ ಉಳಿಸಲಾಗಿದೆ", en: "Saved to Photos", ar: "تم الحفظ في الصور"))
            }
        } label: {
            Label(lChoice(kn: "ಉಳಿಸಿ", en: "Save", ar: "حفظ"), systemImage: "arrow.down.to.line")
        }
        Button(role: .destructive) { pendingDelete = video } label: {
            Label(lChoice(kn: "ಅಳಿಸಿ", en: "Delete", ar: "حذف"), systemImage: "trash")
        }
    }

    private var defaultEmptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "film.stack")
                .font(.system(size: 44))
                .foregroundColor(.secondary)
            Text(lChoice(kn: "ಇನ್ನೂ ಯಾವುದೇ ವೀಡಿಯೊಗಳಿಲ್ಲ", en: "No generated videos yet", ar: "لا توجد فيديوهات بعد"))
                .font(.title3.weight(.bold))
            Text(lChoice(
                kn: "ರಫ್ತು ಮಾಡಿದ ಮತ್ತು ಉಳಿಸಿದ ವೀಡಿಯೊಗಳು ಇಲ್ಲಿ ಕಾಣಿಸುತ್ತವೆ — ಮತ್ತೆ ಪ್ಲೇ ಮಾಡಲು, ಹಂಚಿಕೊಳ್ಳಲು, ಫೋಟೋಗಳಿಗೆ ಉಳಿಸಲು ಅಥವಾ ಅಳಿಸಲು.",
                en: "Exported and saved videos appear here so you can replay, share, save to Photos, or delete them anytime.",
                ar: "تظهر هنا الفيديوهات المُصدَّرة والمحفوظة لتتمكن من إعادة تشغيلها أو مشاركتها أو حفظها في الصور أو حذفها في أي وقت."
            ))
            .font(.subheadline)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .padding(.horizontal, 24)
    }

    private func showToast(_ message: String) {
        toast = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            if toast == message { toast = nil }
        }
    }
}

@available(iOS 16.0, *)
public extension GeneratedVideosView where EmptyContent == EmptyView {
    init(onCreate: (() -> Void)? = nil) {
        self.init(onCreate: onCreate) { EmptyView() }
    }
}

/// Presents the gallery modally (Kannada Quran Settings / Share Studio).
@available(iOS 16.0, *)
public final class GeneratedVideosViewController: UIHostingController<AnyView> {
    public init() {
        var dismissAction: (() -> Void)?
        super.init(rootView: AnyView(
            NavigationStack {
                GeneratedVideosView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(lChoice(kn: "ಮುಗಿದಿದೆ", en: "Done", ar: "تم")) { dismissAction?() }
                        }
                    }
            }
        ))
        dismissAction = { [weak self] in self?.dismiss(animated: true) }
    }

    @available(*, unavailable)
    @MainActor
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// MARK: - Pieces

struct ExportProgressRow: View {
    let job: AyahVideoExportCoordinator.Job
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ProgressView()
                VStack(alignment: .leading, spacing: 2) {
                    Text(lChoice(kn: "\(job.title) ರಚಿಸಲಾಗುತ್ತಿದೆ", en: "Creating \(job.title)", ar: "جارٍ إنشاء \(job.title)"))
                        .font(.subheadline.weight(.semibold))
                    Text(job.progress?.message ?? lChoice(kn: "ತಯಾರಿಸಲಾಗುತ್ತಿದೆ...", en: "Preparing...", ar: "جارٍ التحضير..."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(lChoice(kn: "ರದ್ದುಮಾಡಿ", en: "Cancel", ar: "إلغاء"), role: .destructive, action: onCancel)
                    .font(.subheadline.weight(.semibold))
            }
            if let percent = job.progress?.percent {
                ProgressView(value: Double(min(max(percent, 0), 100)), total: 100)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(UIColor.secondarySystemGroupedBackground)))
    }
}

private struct GeneratedVideoTile: View {
    let video: GeneratedVideo
    @State private var thumbnail: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Rectangle().fill(Color(UIColor.tertiarySystemFill))
                if let thumbnail {
                    Image(uiImage: thumbnail).resizable().scaledToFill()
                }
                Image(systemName: "play.circle.fill")
                    .font(.largeTitle)
                    .foregroundColor(.white.opacity(0.9))
                    .shadow(radius: 4)
            }
            .aspectRatio(9 / 16, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(alignment: .topTrailing) {
                if video.savedToPhotos == true {
                    Text(lChoice(kn: "ಉಳಿಸಲಾಗಿದೆ", en: "Saved", ar: "محفوظ"))
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                        .padding(6)
                }
            }
            Text(video.title).font(.subheadline.weight(.semibold)).lineLimit(1)
            Text(video.createdAt, style: .date).font(.caption).foregroundColor(.secondary)
        }
        .task { thumbnail = await GeneratedVideoLibrary.shared.thumbnail(for: video) }
    }
}

@available(iOS 16.0, *)
private struct GeneratedVideoPlayerSheet: View {
    let video: GeneratedVideo
    let onMessage: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            VideoPlayer(player: player)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(video.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(lChoice(kn: "ಮುಗಿದಿದೆ", en: "Done", ar: "تم")) { dismiss() }
                    }
                    ToolbarItemGroup(placement: .primaryAction) {
                        ShareLink(item: video.url)
                        Button {
                            Task {
                                let error = await GeneratedVideoLibrary.shared.saveToPhotos(video)
                                onMessage(error ?? lChoice(kn: "ಫೋಟೋಗಳಿಗೆ ಉಳಿಸಲಾಗಿದೆ", en: "Saved to Photos", ar: "تم الحفظ في الصور"))
                            }
                        } label: { Image(systemName: "arrow.down.to.line") }
                            .accessibilityLabel(lChoice(kn: "ಉಳಿಸಿ", en: "Save", ar: "حفظ"))
                        Button(role: .destructive) { confirmDelete = true } label: { Image(systemName: "trash") }
                            .accessibilityLabel(lChoice(kn: "ಅಳಿಸಿ", en: "Delete", ar: "حذف"))
                    }
                }
                .confirmationDialog(
                    lChoice(kn: "ವೀಡಿಯೊ ಅಳಿಸಬೇಕೇ?", en: "Delete generated video?", ar: "حذف الفيديو؟"),
                    isPresented: $confirmDelete,
                    titleVisibility: .visible
                ) {
                    Button(lChoice(kn: "ಅಳಿಸಿ", en: "Delete", ar: "حذف"), role: .destructive) {
                        GeneratedVideoLibrary.shared.delete(video)
                        dismiss()
                    }
                }
        }
        .onAppear {
            NotificationCenter.default.post(name: GeneratedVideoLibrary.willPlayNotification, object: nil)
            let player = AVPlayer(url: video.url)
            self.player = player
            player.play()
        }
        .onDisappear { player?.pause() }
    }
}

extension GeneratedVideoLibrary {
    /// Posted before a library video plays, so apps can stop their own recitation audio.
    public nonisolated static let willPlayNotification = Notification.Name("GeneratedVideoLibraryWillPlay")
}
