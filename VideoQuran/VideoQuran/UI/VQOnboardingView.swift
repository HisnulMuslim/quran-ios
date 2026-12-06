//
//  VQOnboardingView.swift
//  VideoQuran
//
//  Port of ReelsOnboardingSheet: choose the Quran language on first launch.
//

import SwiftUI

/// Selection in the language picker: a catalog translation or Arabic only.
enum VQLanguageChoice: Hashable {
    case arabicOnly
    case translation(Int)

    var translationId: Int? {
        if case .translation(let id) = self { return id }
        return nil
    }
}

struct VQOnboardingView: View {
    @EnvironmentObject private var settings: VQSettings
    @StateObject private var catalog = VQTranslationCatalog.shared

    @State private var choice: VQLanguageChoice = .translation(VQTranslationCatalog.bundledEnglishId)
    @State private var isWorking = false
    @State private var failed = false

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Watch, Listen & Share Multi-Language Quran")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text("English & Uthmani Arabic work offline out of the box. Pick your language now or switch anytime.")
                        .font(.footnote).foregroundStyle(.secondary)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(catalog.items) { item in
                            VQLanguageTile(
                                title: item.languageTitle,
                                subtitle: item.translator ?? item.displayName,
                                badge: badge(for: item),
                                progress: catalog.downloadProgress[item.id],
                                isSelected: choice == .translation(item.id)
                            )
                            .onTapGesture { choice = .translation(item.id) }
                        }
                    }

                    VQLanguageTile(
                        title: "Arabic Only (Uthmani Mushaf Text)",
                        subtitle: "Read & share pure Arabic verses with no translation",
                        badge: "Offline",
                        progress: nil,
                        isSelected: choice == .arabicOnly
                    )
                    .onTapGesture { choice = .arabicOnly }
                }
                .padding()
            }
            .navigationTitle("Choose Your Quran Language")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { continueButton }
            .alert("Download failed. Check your connection and try again.", isPresented: $failed) {
                Button("Retry") { Task { await finish() } }
                Button("Use Offline English Instead") {
                    choice = .translation(VQTranslationCatalog.bundledEnglishId)
                    Task { await finish() }
                }
            }
            .task { await catalog.refreshInstalled() }
        }
        .interactiveDismissDisabled()
    }

    private var needsDownload: Bool {
        guard let id = choice.translationId, let item = catalog.item(withId: id) else { return false }
        return !catalog.isInstalled(item)
    }

    private var continueButton: some View {
        Button {
            Task { await finish() }
        } label: {
            Group {
                if isWorking {
                    ProgressView().tint(.white)
                } else {
                    Text(needsDownload ? "Download & Continue" : "Continue").fontWeight(.semibold)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .disabled(isWorking)
        .padding()
        .background(.bar)
    }

    private func badge(for item: VQTranslationItem) -> String {
        if item.isBundled { return "Offline" }
        return catalog.isInstalled(item) ? "Downloaded" : "Download"
    }

    private func finish() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await catalog.activate(choice.translationId.flatMap { catalog.item(withId: $0) })
            if choice == .arabicOnly { settings.displayMode = .arabic }
            settings.hasOnboarded = true
        } catch {
            failed = true
        }
    }
}

struct VQLanguageTile: View {
    let title: String
    let subtitle: String
    let badge: String
    let progress: Double?
    let isSelected: Bool
    @Environment(\.vq) private var vq

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(title).font(.headline).lineLimit(2)
                Spacer(minLength: 4)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? vq.activeBorder : .secondary)
            }
            Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            Spacer(minLength: 0)
            if let progress {
                ProgressView(value: progress)
            } else {
                VQBadge(text: badge)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(isSelected ? vq.activeBorder : Color.secondary.opacity(0.2), lineWidth: isSelected ? 2 : 1)
        )
        .contentShape(Rectangle())
    }
}
