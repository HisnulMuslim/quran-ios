//
//  GeneratedVideoLibrary.swift
//  Quran
//
//  "My Videos" library shared by Kannada Quran and Video Quran (Android GeneratedVideoLibrary):
//  every video the Share Studio exports is kept here to replay, share, save to Photos or delete.
//

import AVFoundation
import Combine
import Localization
import Photos
import UIKit

public struct GeneratedVideo: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public let title: String
    public let fileName: String
    public let createdAt: Date
    /// Set once the user saved this video to Photos from the studio or the gallery.
    public var savedToPhotos: Bool?

    public var url: URL { GeneratedVideoLibrary.directory.appendingPathComponent(fileName) }
}

@MainActor
public final class GeneratedVideoLibrary: ObservableObject {
    public static let shared = GeneratedVideoLibrary()

    /// Documents/MyVideos (the folder Video Quran already used, so existing videos carry over).
    public nonisolated static let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("MyVideos", isDirectory: true)

    @Published public private(set) var videos: [GeneratedVideo] = []

    private var indexURL: URL { Self.directory.appendingPathComponent("index.json") }
    private var thumbnails: [UUID: UIImage] = [:]

    private init() {
        try? FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: indexURL),
           let decoded = try? JSONDecoder().decode([GeneratedVideo].self, from: data) {
            videos = decoded.filter { FileManager.default.fileExists(atPath: $0.url.path) }
        }
    }

    /// Copies a finished export into the library; returns the stored video.
    @discardableResult
    public func add(exportedURL: URL, title: String, savedToPhotos: Bool = false) -> GeneratedVideo? {
        let id = UUID()
        let ext = exportedURL.pathExtension.isEmpty ? "mp4" : exportedURL.pathExtension
        let video = GeneratedVideo(id: id, title: title, fileName: "\(id.uuidString).\(ext)", createdAt: Date(), savedToPhotos: savedToPhotos)
        do {
            try FileManager.default.copyItem(at: exportedURL, to: video.url)
        } catch {
            return nil
        }
        videos.insert(video, at: 0)
        persist()
        return video
    }

    public func video(at url: URL) -> GeneratedVideo? {
        videos.first { $0.url.standardizedFileURL == url.standardizedFileURL }
    }

    public func markSaved(_ video: GeneratedVideo) {
        guard let index = videos.firstIndex(where: { $0.id == video.id }) else { return }
        videos[index].savedToPhotos = true
        persist()
    }

    public func delete(_ video: GeneratedVideo) {
        try? FileManager.default.removeItem(at: video.url)
        videos.removeAll { $0.id == video.id }
        thumbnails[video.id] = nil
        persist()
    }

    public func deleteAll() {
        for video in videos { try? FileManager.default.removeItem(at: video.url) }
        videos = []
        thumbnails = [:]
        persist()
    }

    /// Saves a library video to Photos. Returns an error message, or nil on success.
    public func saveToPhotos(_ video: GeneratedVideo) async -> String? {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            return lChoice(
                kn: "ವೀಡಿಯೊ ಉಳಿಸಲು ಫೋಟೋಗಳ ಅನುಮತಿ ಅಗತ್ಯವಿದೆ.",
                en: "Photos permission is required to save videos.",
                ar: "يلزم إذن الصور لحفظ الفيديو."
            )
        }
        do {
            let url = video.url
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }
            markSaved(video)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    public func thumbnail(for video: GeneratedVideo) async -> UIImage? {
        if let cached = thumbnails[video.id] { return cached }
        let url = video.url
        let image = await Task.detached(priority: .utility) { () -> UIImage? in
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 360, height: 640)
            guard let cg = try? generator.copyCGImage(at: CMTime(seconds: 1, preferredTimescale: 600), actualTime: nil) else { return nil }
            return UIImage(cgImage: cg)
        }.value
        thumbnails[video.id] = image
        return image
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(videos) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }
}

