//
//  VQAboutView.swift
//  VideoQuran
//
//  Port of ReelsAppInfoActions: Rate / Share / Contact / More Apps actions and the
//  About Us page (with About Sources and Contact Us).
//

import SwiftUI
import UIKit

@MainActor
enum VQAppInfo {
    static let publisherName = "Muslim Akhi"
    static let websiteURL = URL(string: "https://quran.hisnulmuslimdua.com/")!
    static let privacyPolicyURL = URL(string: "https://hisnulmuslimdua.com/privacy")!
    static let contactEmail = "hmkannada@gmail.com"
    static let contactSubject = "Video Quran App Support"
    /// App Store id for Video Quran (`com.quran.video`).
    static let appStoreId: String? = "6843883026"

    static var version: String {
        let info = Bundle.main.infoDictionary
        return info?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    static var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1" }

    static func rateApp(_ openURL: OpenURLAction) {
        if let appStoreId, let url = URL(string: "itms-apps://itunes.apple.com/app/id\(appStoreId)?action=write-review") {
            openURL(url)
        } else {
            openURL(search("Video Quran"))
        }
    }

    static func shareApp() {
        let message = "Watch, listen with word-by-word highlighting, and share Quran verses with Video Quran:\n\(websiteURL.absoluteString)"
        let controller = UIActivityViewController(activityItems: [message], applicationActivities: nil)
        guard let presenter = VQShare.topViewController() else { return }
        controller.popoverPresentationController?.sourceView = presenter.view
        presenter.present(controller, animated: true)
    }

    static func contactUs(_ openURL: OpenURLAction) {
        let device = UIDevice.current
        let subject = "\(contactSubject) | #\(Int.random(in: 100_000 ... 999_999))"
        let body = """
        (Write your message here)

        --- Debug info ---
        App: \(version) (\(build))
        Bundle: \(Bundle.main.bundleIdentifier ?? "")
        OS: \(device.systemName) \(device.systemVersion)
        Device: \(device.model)
        Locale: \(Locale.current.identifier)
        """
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = contactEmail
        components.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
        if let url = components.url {
            openURL(url) { accepted in
                if !accepted { VQRouter.shared.showToast("No email app found.") }
            }
        }
    }

    static func moreApps(_ openURL: OpenURLAction) {
        openURL(search(publisherName))
    }

    private static func search(_ term: String) -> URL {
        var components = URLComponents(string: "https://apps.apple.com/search")!
        components.queryItems = [URLQueryItem(name: "term", value: term)]
        return components.url!
    }

    struct Credit: Identifiable {
        let title: String
        let summary: String
        let url: String
        var id: String { title }
    }

    static let dataSourceCredits: [Credit] = [
        Credit(title: "Quran.com", summary: "Open-source Quran project foundation & word-by-word timing metadata", url: "https://quran.com"),
        Credit(title: "King Fahd Quran Printing Complex", summary: "Uthmani Madani script typography and Mushaf text foundation", url: "https://github.com/quran/quran.com-images"),
        Credit(title: "QuranicAudio", summary: "Gapless MP3 Quran recitations across Qaris", url: "https://quranicaudio.com"),
        Credit(title: "EveryAyah", summary: "Verse-by-verse Quran audio recitations", url: "https://everyayah.com"),
        Credit(title: "Electronic Moshaf Project (KSU)", summary: "Arabic Tafaseer and multi-language translation sources", url: "https://quran.ksu.edu.sa"),
        Credit(title: "Noble Quran Encyclopedia (QuranEnc)", summary: "Verified translations across multiple languages", url: "https://quranenc.com"),
        Credit(title: "Tanzil Project", summary: "Verified Quran text & translations", url: "https://tanzil.net"),
    ]
}

/// About Us as one full page (Android AboutScreen): the app, Website & Privacy Policy,
/// About Sources with the data-source credits, and Contact Us last.
struct VQAboutView: View {
    @Environment(\.vq) private var vq
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.title2)
                        .foregroundStyle(vq.accent)
                        .frame(width: 42, height: 42)
                        .background(vq.accent.opacity(0.14), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Video Quran").font(.title3.weight(.bold))
                        Text("Version \(VQAppInfo.version)").font(.caption).foregroundStyle(vq.textSecondary)
                    }
                }
                .padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Video Quran helps you read, listen with word-by-word highlighting, reflect on curated Quran reels, and create or share beautiful verse videos and cards — completely ad-free.")
                        .font(.subheadline)
                    Text("Published by Muslim Akhi · Hisnul Muslim Dua. Built upon open-source Quran foundations including Quran.com.")
                        .font(.footnote).foregroundStyle(vq.textSecondary)
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(vq.card)

            Section {
                Link(destination: VQAppInfo.websiteURL) { Label("Website", systemImage: "globe") }
                Link(destination: VQAppInfo.privacyPolicyURL) { Label("Privacy Policy", systemImage: "lock.shield") }
            }
            .listRowBackground(vq.card)

            Section {
                ForEach(VQAppInfo.dataSourceCredits) { credit in
                    Link(destination: URL(string: credit.url)!) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(credit.title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                            Text(credit.summary).font(.caption).foregroundStyle(vq.textSecondary)
                        }
                    }
                }
            } header: {
                Text("About Sources")
            } footer: {
                Text("This application relies on trusted Quran text, typography, audio recitations, and translation projects. May Allah reward everyone who contributed to making these resources accessible.")
            }
            .listRowBackground(vq.card)

            Section {
                Button { VQAppInfo.contactUs(openURL) } label: {
                    Label {
                        Text("Contact Us").foregroundStyle(vq.textPrimary)
                        Text(VQAppInfo.contactEmail).font(.caption).foregroundStyle(vq.textSecondary)
                    } icon: { Image(systemName: "envelope") }
                }
            }
            .listRowBackground(vq.card)
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .navigationTitle("About Us")
        .navigationBarTitleDisplayMode(.inline)
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
    }
}
