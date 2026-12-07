//
//  VQAppUpdate.swift
//  VideoQuran
//
//  Optional and mandatory app update checks backed by Firebase Remote Config.
//

import FirebaseRemoteConfig
import SwiftUI
import UIKit
import VLogging

struct VQAppUpdatePrompt: Equatable {
    let isForced: Bool
    let targetVersion: String
    let message: String?
    let storeURL: URL?
}

@MainActor
final class VQAppUpdate: ObservableObject {
    static let shared = VQAppUpdate()

    private static let keyMinVersion = "ios_min_version"
    private static let keyLatestVersion = "ios_latest_version"
    private static let keyPostponeDays = "update_postpone_days"
    private static let keyUpdateMessage = "update_message"
    private static let keyStoreURL = "ios_store_url"

    private static let prefPostponedVersion = "vq.update.postponedVersion"
    private static let prefPostponeUntil = "vq.update.postponeUntil"

    static let defaultPostponeDays = 3
    private static let minPostponeDays = 1
    private static let maxPostponeDays = 30
    private static let releaseFetchInterval: TimeInterval = 6 * 60 * 60

    @Published private(set) var prompt: VQAppUpdatePrompt?

    private var configured = false
    private var debugOverrideActive = false

    private init() {}

    static func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        func parts(_ version: String) -> [Int] {
            let core = version.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: true).first ?? Substring(version)
            return core.split(separator: ".").map { Int($0.trimmingCharacters(in: .whitespaces)) ?? 0 }
        }
        let left = parts(lhs)
        let right = parts(rhs)
        let count = max(left.count, right.count)
        for index in 0 ..< count {
            let a = index < left.count ? left[index] : 0
            let b = index < right.count ? right[index] : 0
            if a < b { return .orderedAscending }
            if a > b { return .orderedDescending }
        }
        return .orderedSame
    }

    static func clampPostponeDays(_ raw: Int) -> Int {
        raw <= 0 ? defaultPostponeDays : min(max(raw, minPostponeDays), maxPostponeDays)
    }

    static func evaluate(
        currentVersion: String,
        minVersion: String,
        latestVersion: String,
        message: String,
        storeURLString: String,
        postponedVersion: String?,
        postponeUntil: Date?,
        now: Date
    ) -> VQAppUpdatePrompt? {
        let cleanMin = minVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanLatest = latestVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedMessage = cleanMessage.isEmpty ? nil : cleanMessage
        let cleanURLString = storeURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedURL = cleanURLString.isEmpty ? nil : URL(string: cleanURLString)

        if !cleanMin.isEmpty, compareVersions(currentVersion, cleanMin) == .orderedAscending {
            return VQAppUpdatePrompt(
                isForced: true,
                targetVersion: cleanMin,
                message: resolvedMessage,
                storeURL: resolvedURL
            )
        }

        if !cleanLatest.isEmpty, compareVersions(currentVersion, cleanLatest) == .orderedAscending {
            let isSnoozed = postponedVersion == cleanLatest && (postponeUntil.map { now < $0 } ?? false)
            if !isSnoozed {
                return VQAppUpdatePrompt(
                    isForced: false,
                    targetVersion: cleanLatest,
                    message: resolvedMessage,
                    storeURL: resolvedURL
                )
            }
        }

        return nil
    }

    func check() async {
        guard !debugOverrideActive, VQFirebase.shared.isConfigured else { return }

        let rc = RemoteConfig.remoteConfig()
        if !configured {
            configured = true
            let settings = RemoteConfigSettings()
            #if DEBUG
            settings.minimumFetchInterval = 0
            #else
            settings.minimumFetchInterval = Self.releaseFetchInterval
            #endif
            rc.configSettings = settings
            rc.setDefaults([
                Self.keyMinVersion: "" as NSObject,
                Self.keyLatestVersion: "" as NSObject,
                Self.keyPostponeDays: Self.defaultPostponeDays as NSNumber,
                Self.keyUpdateMessage: "" as NSObject,
                Self.keyStoreURL: "" as NSObject,
            ])
        }

        // Apply cached values right away so mandatory updates apply offline too.
        applyConfig(rc)

        do {
            _ = try await rc.fetchAndActivate()
            applyConfig(rc)
        } catch {
            logger.warning("Remote Config fetchAndActivate failed: \(error)")
        }
    }

    func postpone() {
        guard let current = prompt, !current.isForced else { return }
        let rawDays = VQFirebase.shared.isConfigured
            ? RemoteConfig.remoteConfig().configValue(forKey: Self.keyPostponeDays).numberValue.intValue
            : Self.defaultPostponeDays
        let days = Self.clampPostponeDays(rawDays)
        let until = Date().addingTimeInterval(TimeInterval(days) * 86_400)
        UserDefaults.standard.set(current.targetVersion, forKey: Self.prefPostponedVersion)
        UserDefaults.standard.set(until, forKey: Self.prefPostponeUntil)
        prompt = nil
    }

    func resolveStoreURL() -> URL {
        if let override = prompt?.storeURL {
            return override
        }
        if let appStoreId = VQAppInfo.appStoreId,
           let url = URL(string: "https://apps.apple.com/app/id\(appStoreId)") {
            return url
        }
        return URL(string: "https://apps.apple.com/search?term=Video%20Quran")!
    }

    #if DEBUG
    func applyDebugOverride(_ mode: String) {
        switch mode.lowercased() {
        case "mandatory":
            debugOverrideActive = true
            prompt = VQAppUpdatePrompt(
                isForced: true,
                targetVersion: "99.0.0",
                message: "Debug mandatory update prompt.",
                storeURL: nil
            )
            VQRouter.shared.sheet = nil
            VQRouter.shared.videoMode = nil
        case "optional":
            debugOverrideActive = true
            prompt = VQAppUpdatePrompt(
                isForced: false,
                targetVersion: "99.0.0",
                message: "Debug optional update prompt.",
                storeURL: nil
            )
        default:
            break
        }
    }
    #endif

    private func applyConfig(_ rc: RemoteConfig) {
        let minVersion = rc.configValue(forKey: Self.keyMinVersion).stringValue
        let latestVersion = rc.configValue(forKey: Self.keyLatestVersion).stringValue
        let message = rc.configValue(forKey: Self.keyUpdateMessage).stringValue
        let storeURLString = rc.configValue(forKey: Self.keyStoreURL).stringValue
        let postponedVersion = UserDefaults.standard.string(forKey: Self.prefPostponedVersion)
        let postponeUntil = UserDefaults.standard.object(forKey: Self.prefPostponeUntil) as? Date

        let next = Self.evaluate(
            currentVersion: VQAppInfo.version,
            minVersion: minVersion,
            latestVersion: latestVersion,
            message: message,
            storeURLString: storeURLString,
            postponedVersion: postponedVersion,
            postponeUntil: postponeUntil,
            now: Date()
        )
        prompt = next
        if next?.isForced == true {
            VQRouter.shared.sheet = nil
            VQRouter.shared.videoMode = nil
        }
    }
}

struct VQAppUpdateOverlay: View {
    @ObservedObject private var updates = VQAppUpdate.shared
    @ObservedObject private var settings = VQSettings.shared
    @ObservedObject private var router = VQRouter.shared
    @Environment(\.vq) private var vq
    @Environment(\.openURL) private var openURL

    private var visiblePrompt: VQAppUpdatePrompt? {
        guard let prompt = updates.prompt else { return nil }
        if prompt.isForced { return prompt }
        guard settings.hasOnboarded, router.videoMode == nil else { return nil }
        return prompt
    }

    var body: some View {
        if let active = visiblePrompt {
            ZStack {
                Color.black.opacity(0.72)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if !active.isForced {
                            updates.postpone()
                        }
                    }

                VStack(spacing: 12) {
                    Image(systemName: "arrow.down.app.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(vq.accentFill)
                        .accessibilityHidden(true)

                    Text(active.isForced ? "Update Required" : "Update Available")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(vq.textPrimary)
                        .multilineTextAlignment(.center)

                    Text(
                        active.message
                            ?? (active.isForced
                                ? "A new version of Video Quran is required to continue. Please update to the latest version."
                                : "A new version of Video Quran is available with improvements and fixes.")
                    )
                    .font(.subheadline)
                    .foregroundStyle(vq.textSecondary)
                    .multilineTextAlignment(.center)

                    if active.isForced {
                        Button {
                            openURL(updates.resolveStoreURL())
                        } label: {
                            Text("Update Now")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(vq.accentFill, in: RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(vq.onAccentFill)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 8)
                    } else {
                        VStack(spacing: 8) {
                            Button {
                                let url = updates.resolveStoreURL()
                                updates.postpone()
                                openURL(url)
                            } label: {
                                Text("Update")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                                    .background(vq.accentFill, in: RoundedRectangle(cornerRadius: 14))
                                    .foregroundStyle(vq.onAccentFill)
                            }
                            .buttonStyle(.plain)

                            Button {
                                updates.postpone()
                            } label: {
                                Text("Later")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .foregroundStyle(vq.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
                .frame(maxWidth: 360)
                .background(vq.card, in: RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(vq.stroke, lineWidth: 1))
                .padding(.horizontal, 24)
            }
        }
    }
}
