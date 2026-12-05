//
//  VQCommunity.swift
//  VideoQuran
//
//  Anonymous community counts from the Hisnul Muslim Laravel backend (VideoQuranCommunity module):
//  "N reading the Qur'an now", "Together today: N ayahs read" and Al-Kahf completions on Friday.
//  The app sends only a random install id it made itself. Numbers are always real: when the
//  server is unreachable or the count is small, the line is simply hidden.
//

import Foundation
import SwiftUI

@MainActor
final class VQCommunity: ObservableObject {
    static let shared = VQCommunity()

    struct Stats: Decodable, Equatable {
        let readingNow: Int
        let ayahsToday: Int
        let kahfToday: Int

        enum CodingKeys: String, CodingKey {
            case readingNow = "reading_now", ayahsToday = "ayahs_today", kahfToday = "kahf_today"
        }
    }

    /// Below these the line stays hidden, so it never reads as "only 2 people".
    static let minReadingNow = 20
    static let minAyahsToday = 500
    static let minKahfToday = 10

    private static let baseURL = URL(string: "https://api.hisnulmuslimdua.com/api/vq/")!
    private static let heartbeatSeconds: UInt64 = 60
    private static let maxAyahsPerReport = 700

    @Published private(set) var stats: Stats?

    private let installId: String
    private var lastFetch: Date?
    private var presence = 0
    private var heartbeatTask: Task<Void, Never>?
    private var pendingAyahs = 0
    private var pendingKahf = false

    private init() {
        let key = "vq.community.installId"
        if let saved = UserDefaults.standard.string(forKey: key) {
            installId = saved
        } else {
            installId = UUID().uuidString.lowercased()
            UserDefaults.standard.set(installId, forKey: key)
        }
    }

    // MARK: Lines

    /// "🟢 1,240 reading the Qur’an now", or the day's total, or nil.
    var homeLine: String? {
        guard let stats else { return nil }
        if stats.readingNow >= Self.minReadingNow {
            return "\(VQHasanat.format(stats.readingNow)) reading the Qur’an now"
        }
        if stats.ayahsToday >= Self.minAyahsToday {
            return "Together today: \(VQHasanat.format(stats.ayahsToday)) ayahs read"
        }
        return nil
    }

    var isLive: Bool { (stats?.readingNow ?? 0) >= Self.minReadingNow }

    var kahfLine: String? {
        guard let count = stats?.kahfToday, count >= Self.minKahfToday else { return nil }
        return "\(VQHasanat.format(count)) completed Al-Kahf today"
    }

    // MARK: Presence

    /// The Reader or Video Mode came on screen.
    func enter() {
        presence += 1
        guard heartbeatTask == nil else { return }
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.beat()
                try? await Task.sleep(nanoseconds: Self.heartbeatSeconds * 1_000_000_000)
            }
        }
    }

    /// The Reader or Video Mode left the screen: stop the heartbeat and send what was read.
    func leave() {
        presence = max(0, presence - 1)
        guard presence == 0 else { return }
        heartbeatTask?.cancel()
        heartbeatTask = nil
        Task { await flush() }
    }

    // MARK: Reading

    func recordAyahs(_ count: Int) {
        guard count > 0 else { return }
        pendingAyahs += count
    }

    func recordKahfComplete() {
        pendingKahf = true
        Task { await flush() }
    }

    /// Home appeared: refresh the counts if they are more than a minute old.
    func refreshIfStale() {
        if let lastFetch, Date().timeIntervalSince(lastFetch) < 60 { return }
        Task { await send(path: "stats", body: nil) }
    }

    // MARK: Network

    private func beat() async {
        if pendingAyahs > 0 || pendingKahf { await flush() }
        await send(path: "heartbeat", body: ["install_id": installId, "platform": "ios"])
    }

    private func flush() async {
        guard pendingAyahs > 0 || pendingKahf else { return }
        let count = min(pendingAyahs, Self.maxAyahsPerReport)
        let kahf = pendingKahf
        pendingAyahs -= count
        pendingKahf = false
        let ok = await send(path: "ayahs-read", body: ["install_id": installId, "count": count, "kahf_complete": kahf])
        if !ok { // keep it for the next try
            pendingAyahs += count
            pendingKahf = pendingKahf || kahf
        }
    }

    @discardableResult
    private func send(path: String, body: [String: Any]?) async -> Bool {
        var request = URLRequest(url: Self.baseURL.appendingPathComponent(path), timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        struct Envelope: Decodable { let data: Stats }
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return false }
            let stats = try JSONDecoder().decode(Envelope.self, from: data).data
            if self.stats != stats { self.stats = stats }
            lastFetch = Date()
            return true
        } catch {
            return false
        }
    }
}

// MARK: - Line

/// A quiet line with a live dot; hidden when there is nothing real to show.
struct VQCommunityLine: View {
    @ObservedObject private var community = VQCommunity.shared
    @Environment(\.vq) private var vq
    var kahf = false

    var body: some View {
        if let line = kahf ? community.kahfLine : community.homeLine {
            HStack(spacing: 6) {
                Circle().fill(kahf || community.isLive ? hex(0x1C9C7B) : vqGold).frame(width: 7, height: 7)
                Text(line).font(.caption.weight(.semibold)).foregroundStyle(vq.textSecondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
