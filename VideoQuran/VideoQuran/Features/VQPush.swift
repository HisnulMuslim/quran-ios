//
//  VQPush.swift
//  VideoQuran
//
//  Where a Firebase push tap goes (Android ReelsPush.translate). Campaigns are sent from the
//  Firebase console (project com-quran-video) to the `all_users` topic (release builds) or
//  `debug_testers` (debug builds), with custom data `target` and the keys below — the same keys
//  on Android.
//
//  | target                       | keys                                              | opens |
//  | home                         | —                                                 | Today |
//  | quran                        | —                                                 | Quran tab (surah index) |
//  | surah                        | surah, ayah                                       | the reader at that ayah |
//  | preview                      | surah, ayah, end_ayah, qari_id, background_id     | For You on that reel |
//  | share_video / share_image    | same as preview                                   | the share studio |
//  | plan                         | —                                                 | Reading Plan (a new user lands on the survey) |
//  | prayer_times                 | —                                                 | Prayer Times |
//  | friday_kahf                  | —                                                 | Friday Al-Kahf |
//  | night                        | —                                                 | Night Recitation setup (before sleep, reminder) |
//  | protection                   | —                                                 | Morning & Evening Protection setup |
//  | ruqyah                       | —                                                 | Ruqyah |
//  | routine                      | —                                                 | a new routine of their own |
//  | journey                      | —                                                 | My Qur'an Journey |
//  | daily_verse                  | —                                                 | Settings, with the Daily Verse Reminder |
//  | message (eid, announcement)  | title, message                                    | an in-app message with Share |
//  | url                          | url (https only)                                  | the browser |
//

import UIKit
import VLogging

@MainActor
enum VQPush {
    /// True for a Firebase push (with or without a `target`): handled here.
    static func isPush(_ userInfo: [AnyHashable: Any]) -> Bool {
        string(userInfo, "target") != nil || userInfo["gcm.message_id"] != nil
    }

    /// A tap can launch the app: routing before the window is up gets dropped (a sheet set then
    /// never shows), so wait until the app is active with a window, then a beat for SwiftUI.
    static func routeWhenReady(_ userInfo: [AnyHashable: Any], fallbackTitle: String, fallbackBody: String, attempt: Int = 0) {
        let ready = UIApplication.shared.applicationState == .active && VQShare.topViewController()?.view.window != nil
        guard ready || attempt >= 20 else {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                routeWhenReady(userInfo, fallbackTitle: fallbackTitle, fallbackBody: fallbackBody, attempt: attempt + 1)
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(attempt == 0 ? 0 : 400))
            route(userInfo, fallbackTitle: fallbackTitle, fallbackBody: fallbackBody)
        }
    }

    static func route(_ userInfo: [AnyHashable: Any], fallbackTitle: String, fallbackBody: String) {
        logger.info("Push tapped: \(userInfo.filter { !($0.key as? String ?? "").hasPrefix("google.") && !($0.key as? String ?? "").hasPrefix("gcm.") })")
        guard let target = string(userInfo, "target")?.lowercased() else {
            logger.info("Push has no `target` custom data: app opens where it was")
            return
        }
        VQFirebase.logEvent("notification_opened", ["action": "push_\(target)"])
        let router = VQRouter.shared
        switch target {
        case "home":
            router.sheet = nil
            router.tab = .home
        case "quran":
            router.sheet = nil
            router.tab = .quran
        case "surah", "read":
            guard let sura = int(userInfo, "surah"), (1 ... 114).contains(sura) else { return }
            router.openReader(sura: sura, ayah: max(int(userInfo, "ayah") ?? 1, 1), select: true)
        case "preview", "share_video", "share_image":
            let sura = int(userInfo, "surah") ?? 1
            guard (1 ... 114).contains(sura) else { return }
            let start = max(int(userInfo, "ayah") ?? 1, 1)
            let end = max(int(userInfo, "end_ayah") ?? start, start)
            let verses = VQQuranRepository.shared.verses(sura: sura, from: start, to: end)
            guard !verses.isEmpty else { return }
            let qari = int(userInfo, "qari_id").flatMap { $0 >= 0 ? $0 : nil }
            let background = string(userInfo, "background_id")
            switch target {
            case "share_video": VQShare.present(verses: verses, asVideo: true, reciterId: qari, backgroundId: background)
            case "share_image": VQShare.present(verses: verses, asVideo: false, backgroundId: background)
            default:
                router.openInForYou(VQVerseEntry(sura: sura, startAyah: start, endAyah: end, tag: nil, backgroundId: background, qariId: qari))
            }
        case "plan", "ramadan":
            router.tab = .home
            router.sheet = .khatmah
        case "prayer_times", "prayers":
            router.openPrayerTimes()
        case "friday_kahf", "kahf":
            router.tab = .home
            VQFriday.shared.start(router: router)
        case "night", "sleep":
            router.tab = .home
            router.sheet = .nightCustomize
        case "protection", "morning", "evening":
            router.tab = .home
            router.sheet = .protectionCustomize
        case "ruqyah":
            router.tab = .home
            router.sheet = .ruqyah
        case "routine", "routines":
            router.tab = .home
            router.sheet = .customRoutine(nil)
        case "journey", "journal":
            router.tab = .home
            router.sheet = .journal
        case "daily_verse", "reminder":
            router.tab = .home
            router.sheet = .settings(.general, readerTitle: false)
        case "message", "eid", "announcement":
            let body = string(userInfo, "message") ?? string(userInfo, "body") ?? fallbackBody
            guard !body.isEmpty else { return }
            let title = string(userInfo, "title") ?? (fallbackTitle.isEmpty ? nil : fallbackTitle)
            router.sheet = nil
            router.tab = .home
            showMessage(title: title, body: body)
        case "url":
            guard let raw = string(userInfo, "url"), let url = URL(string: raw),
                  url.scheme?.lowercased() == "https", url.host?.isEmpty == false else { return }
            UIApplication.shared.open(url)
        default:
            break
        }
    }

    /// Android's AlertDialog with Share and OK. Waits for the window on a cold start.
    private static func showMessage(title: String?, body: String, attempt: Int = 0) {
        guard let presenter = VQShare.topViewController(), presenter.view.window != nil else {
            guard attempt < 10 else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                showMessage(title: title, body: body, attempt: attempt + 1)
            }
            return
        }
        let alert = UIAlertController(title: title, message: body, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Share", style: .default) { _ in
            let text = [title, body].compactMap { $0 }.joined(separator: "\n\n")
            let share = UIActivityViewController(activityItems: [text], applicationActivities: nil)
            if let top = VQShare.topViewController() {
                share.popoverPresentationController?.sourceView = top.view
                top.present(share, animated: true)
            }
        })
        alert.addAction(UIAlertAction(title: "OK", style: .cancel))
        presenter.present(alert, animated: true)
    }

    private static func string(_ info: [AnyHashable: Any], _ key: String) -> String? {
        let value: String? = switch info[key] {
        case let s as String: s
        case let n as NSNumber: n.stringValue
        default: nil
        }
        return value?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    }

    private static func int(_ info: [AnyHashable: Any], _ key: String) -> Int? {
        string(info, key).flatMap(Int.init)
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
