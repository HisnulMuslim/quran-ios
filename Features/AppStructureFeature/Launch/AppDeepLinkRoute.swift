//
//  AppDeepLinkRoute.swift
//  AppStructureFeature
//

import Foundation

public enum AppDeepLinkRoute: Equatable, Sendable {
    case translations
    case surah(suraNumber: Int, ayahNumber: Int)
    case juz(juzNumber: Int)
    case page(pageNumber: Int)
    case audio
    case bookmarks
    case search
    case settings
    case shareImage(suraNumber: Int, startAyah: Int, endAyah: Int, backgroundId: String?)
    case shareVideo(suraNumber: Int, startAyah: Int, endAyah: Int, qariId: Int?, backgroundId: String?)
    case message(title: String?, body: String)
    case url(URL)
    case home

    // MARK: Public

    public static func parse(
        userInfo: [AnyHashable: Any],
        fallbackTitle: String? = nil,
        fallbackBody: String? = nil
    ) -> AppDeepLinkRoute? {
        guard let rawTarget = userInfo["target"] as? String else {
            return nil
        }
        let target = rawTarget.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !target.isEmpty else {
            return nil
        }

        switch target {
        case "translations":
            return .translations
        case "audio":
            return .audio
        case "bookmarks":
            return .bookmarks
        case "search":
            return .search
        case "settings":
            return .settings
        case "home":
            return .home
        case "surah":
            guard let sura = parseInt(userInfo["surah"]),
                  (1 ... 114).contains(sura)
            else {
                return nil
            }
            let ayah = max(1, parseInt(userInfo["ayah"]) ?? 1)
            return .surah(suraNumber: sura, ayahNumber: ayah)
        case "juz":
            guard let juz = parseInt(userInfo["juz"]),
                  (1 ... 30).contains(juz)
            else {
                return nil
            }
            return .juz(juzNumber: juz)
        case "page":
            guard let page = parseInt(userInfo["page"]),
                  (1 ... 604).contains(page)
            else {
                return nil
            }
            return .page(pageNumber: page)
        case "share_image", "share_video":
            let sura: Int
            if let rawSura = userInfo["surah"] {
                if let rawString = rawSura as? String,
                   rawString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    sura = 1
                } else if let parsed = parseInt(rawSura), (1 ... 114).contains(parsed) {
                    sura = parsed
                } else {
                    return nil
                }
            } else {
                sura = 1
            }
            let startAyah = max(1, parseInt(userInfo["ayah"]) ?? 1)
            let endAyah = max(startAyah, parseInt(userInfo["end_ayah"]) ?? startAyah)
            let qariId = parseInt(userInfo["qari_id"]).flatMap { $0 >= 0 ? $0 : nil }
            let backgroundId = trimmedNonEmpty(userInfo["background_id"] as? String)
            return target == "share_video"
                ? .shareVideo(
                    suraNumber: sura,
                    startAyah: startAyah,
                    endAyah: endAyah,
                    qariId: qariId,
                    backgroundId: backgroundId
                )
                : .shareImage(
                    suraNumber: sura,
                    startAyah: startAyah,
                    endAyah: endAyah,
                    backgroundId: backgroundId
                )
        case "message", "eid", "announcement":
            let title = trimmedNonEmpty(userInfo["title"] as? String) ?? trimmedNonEmpty(fallbackTitle)
            let body = trimmedNonEmpty(userInfo["message"] as? String)
                ?? trimmedNonEmpty(userInfo["body"] as? String)
                ?? trimmedNonEmpty(fallbackBody)
            guard let body else {
                return nil
            }
            return .message(title: title, body: body)
        case "url":
            guard let rawUrl = trimmedNonEmpty(userInfo["url"] as? String),
                  let url = URL(string: rawUrl),
                  url.scheme?.lowercased() == "https",
                  let host = url.host,
                  !host.isEmpty
            else {
                return nil
            }
            return .url(url)
        default:
            return nil
        }
    }

    // MARK: Private

    private static func parseInt(_ value: Any?) -> Int? {
        if let intValue = value as? Int {
            return intValue
        }
        if let stringValue = value as? String {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }

    private static func trimmedNonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
