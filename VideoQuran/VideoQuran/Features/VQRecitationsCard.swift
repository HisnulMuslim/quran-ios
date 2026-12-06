//
//  VQRecitationsCard.swift
//  VideoQuran
//
//  The Recitations card on Today (Android RecitationsHomeCard): the active routines (Before Sleep and
//  Morning & Evening while on, and My routines), each with Play; tapping one opens its settings page.
//  "All recitations" opens the full page (Ruqyah, presets turned off, a new routine).
//

import SwiftUI

struct VQRecitationsCard: View {
    @ObservedObject private var night = VQNightRecitation.shared
    @ObservedObject private var protection = VQProtection.shared
    @ObservedObject private var ruqyah = VQRuqyah.shared
    @ObservedObject private var custom = VQCustomRoutines.shared
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq

    private var gold: Color { vq.isDark ? vqGold : hex(0x8A6A1F) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "text.book.closed.fill").font(.footnote).foregroundStyle(gold)
                Text("RECITATIONS").font(.system(size: 10.5, weight: .bold)).tracking(0.8).foregroundStyle(gold)
                Spacer()
            }
            .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 4)

            let active = (VQRecitationEntry.sunnah + VQRecitationEntry.mine).filter(\.isActive)
            ForEach(Array(active.enumerated()), id: \.element.id) { index, entry in
                if index > 0 { Divider().padding(.leading, 56) }
                row(
                    icon: entry.icon, title: entry.title, subtitle: entry.subtitle,
                    settings: { router.openRecitations(.settings(entry.settings)) },
                    play: entry.play
                )
            }
            if !active.isEmpty { Divider().padding(.leading, 56) }
            Button { router.openRecitations() } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.grid.2x2")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(gold)
                        .frame(width: 32, height: 32)
                        .background(gold.opacity(0.12), in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text("All recitations").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                        Text(active.isEmpty ? "Before Sleep, Morning & Evening, Ruqyah or your own" : "Ruqyah, settings and new routines")
                            .font(.caption).foregroundStyle(vq.textSecondary).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                        .foregroundStyle(vq.textSecondary).accessibilityHidden(true)
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.bottom, 4)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private func row(icon: String, title: String, subtitle: String, settings: @escaping () -> Void, play: @escaping @MainActor () -> Void) -> some View {
        HStack(spacing: 12) {
            Button(action: settings) {
                HStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.subheadline).foregroundStyle(gold)
                        .frame(width: 32, height: 32)
                        .background(gold.opacity(0.12), in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                        Text(subtitle).font(.caption).foregroundStyle(vq.textSecondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("\(title) settings")
            Button(action: play) {
                Image(systemName: "play.fill")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(vq.onAccentFill)
                    .frame(width: 34, height: 34)
                    .background(vq.accentFill, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Play \(title)")
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
    }
}
