//
//  VQRecitationsPage.swift
//  VideoQuran
//
//  Recitations as pages of their own on the Today tab (not sheets): every routine in one list
//  (Before Sleep, Morning & Evening, Ruqyah, My routines) with Play, and each routine's settings
//  pushed from it. Today's Recitations card shows only the active ones and opens this page.
//

import SwiftUI

/// A settings screen's own NavigationStack when presented as a sheet; none when pushed as a page.
struct VQSheetStack<Content: View>: View {
    let asPage: Bool
    @ViewBuilder let content: Content

    var body: some View {
        if asPage { content } else { NavigationStack { content } }
    }
}

/// One routine as a row: what it is, how long, and how to play it.
struct VQRecitationEntry: Identifiable {
    let id: String
    let icon: String
    let title: String
    let subtitle: String
    let settings: VQRecitationSettings
    /// In the Today Recitations card: each one whose "Show … card" switch is on.
    let isActive: Bool
    let play: @MainActor () -> Void

    private static func count(_ n: Int) -> String { n == 1 ? "1 recitation" : "\(n) recitations" }

    @MainActor static var sunnah: [VQRecitationEntry] {
        let router = VQRouter.shared
        let night = VQNightRecitation.shared
        let protection = VQProtection.shared
        let ruqyah = VQRuqyah.shared
        return [
            VQRecitationEntry(
                id: "night", icon: "moon.stars.fill", title: "Before Sleep",
                subtitle: "\(count(night.selected.count)) · ~\(night.totalMinutes) min",
                settings: .beforeSleep, isActive: night.isEnabled, play: { night.start(router: router) }
            ),
            VQRecitationEntry(
                id: "protection", icon: "sunrise.fill", title: "Morning & Evening",
                subtitle: "\(protection.selected.map(\.shortTitle).joined(separator: " & ")) · ~\(protection.totalMinutes) min",
                settings: .protection, isActive: protection.isEnabled, play: { protection.start(router: router) }
            ),
            VQRecitationEntry(
                id: "ruqyah", icon: "hands.sparkles.fill", title: "Ruqyah",
                subtitle: "\(count(ruqyah.entries.count)) · ~\(ruqyah.totalMinutes) min · \(ruqyah.overWater ? "over water" : "blow & wipe")",
                settings: .ruqyah, isActive: ruqyah.showOnToday, play: { ruqyah.start(router: router) }
            ),
        ]
    }

    @MainActor static var mine: [VQRecitationEntry] {
        let custom = VQCustomRoutines.shared
        return custom.routines.map { routine in
            VQRecitationEntry(
                id: routine.id, icon: "list.bullet.rectangle.fill", title: routine.name,
                subtitle: "\(count(routine.items.count)) · ~\(routine.minutes) min",
                settings: .custom(routine.id), isActive: routine.showInCard,
                play: { custom.start(routine.id, router: VQRouter.shared) }
            )
        }
    }
}

/// What the Today tab pushes for a `VQRecitationRoute`.
struct VQRecitationRouteView: View {
    let route: VQRecitationRoute

    var body: some View {
        switch route {
        case .all: VQRecitationsPage()
        case .settings(let settings): VQRecitationSettingsPage(settings: settings)
        case .newRoutine: VQCustomRoutineSheet(routineId: nil, asPage: true)
        }
    }
}

/// A routine's settings as a page.
struct VQRecitationSettingsPage: View {
    let settings: VQRecitationSettings

    var body: some View {
        switch settings {
        case .beforeSleep: VQNightCustomizeSheet(asPage: true)
        case .protection: VQProtectionCustomizeSheet(asPage: true)
        case .ruqyah: VQRuqyahSheet(asPage: true)
        case .custom(let id): VQCustomRoutineSheet(routineId: id, asPage: true)
        }
    }
}

struct VQRecitationsPage: View {
    @ObservedObject private var night = VQNightRecitation.shared
    @ObservedObject private var protection = VQProtection.shared
    @ObservedObject private var ruqyah = VQRuqyah.shared
    @ObservedObject private var custom = VQCustomRoutines.shared
    @Environment(\.vq) private var vq

    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }

    var body: some View {
        List {
            Section {
                ForEach(VQRecitationEntry.sunnah) { row($0) }
            } header: {
                Text("Sunnah recitations")
            } footer: {
                Text("Before Sleep and Morning & Evening show on Today while they’re on. Tap one for what to recite, when, and its reminder.")
            }
            .listRowBackground(vq.card)

            Section {
                ForEach(VQRecitationEntry.mine) { row($0) }
                NavigationLink {
                    VQCustomRoutineSheet(routineId: nil, asPage: true)
                } label: {
                    HStack(spacing: 12) {
                        icon("plus")
                        VStack(alignment: .leading, spacing: 1) {
                            Text("New routine").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                            Text("Copy a preset or pick your own surah ranges").font(.caption).foregroundStyle(vq.textSecondary)
                        }
                    }
                }
            } header: {
                Text("My routines")
            } footer: {
                if !custom.routines.isEmpty { Text("Your routines show on Today, ready to play.") }
            }
            .listRowBackground(vq.card)
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .navigationTitle("Recitations")
        .navigationBarTitleDisplayMode(.large)
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.subheadline.weight(.semibold)).foregroundStyle(gold)
            .frame(width: 32, height: 32)
            .background(gold.opacity(0.12), in: Circle())
    }

    private func row(_ entry: VQRecitationEntry) -> some View {
        NavigationLink {
            VQRecitationSettingsPage(settings: entry.settings)
        } label: {
            HStack(spacing: 12) {
                icon(entry.icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                    Text(entry.subtitle).font(.caption).foregroundStyle(vq.textSecondary).lineLimit(2)
                    if entry.isActive {
                        Text("On Today").font(.caption2.weight(.bold)).foregroundStyle(gold)
                    }
                }
                Spacer(minLength: 4)
                Button { entry.play() } label: {
                    Image(systemName: "play.fill")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(vq.onAccentFill)
                        .frame(width: 34, height: 34)
                        .background(vq.accentFill, in: Circle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Play \(entry.title)")
            }
            .padding(.vertical, 2)
        }
        .accessibilityHint("\(entry.title) settings")
    }
}
