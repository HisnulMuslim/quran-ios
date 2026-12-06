//
//  VQRecitationsCard.swift
//  VideoQuran
//
//  The Recitations card on Today (Android RecitationsHomeCard): every recitation routine in one
//  place, to play any time (Ruqyah and My routines only live here). Tapping a row opens its settings;
//  Play starts it.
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

            row(
                icon: "moon.stars.fill", title: "Before Sleep",
                subtitle: "\(count(night.selected.count)) · ~\(night.totalMinutes) min",
                settings: { router.sheet = .nightCustomize },
                play: { night.start(router: router) }
            )
            Divider().padding(.leading, 56)
            row(
                icon: "sunrise.fill", title: "Morning & Evening",
                subtitle: "\(protection.selected.map(\.shortTitle).joined(separator: " & ")) · ~\(protection.totalMinutes) min",
                settings: { router.sheet = .protectionCustomize },
                play: { protection.start(router: router) }
            )
            Divider().padding(.leading, 56)
            row(
                icon: "hands.sparkles.fill", title: "Ruqyah",
                subtitle: "\(count(ruqyah.entries.count)) · ~\(ruqyah.totalMinutes) min · blow & wipe",
                settings: { router.sheet = .ruqyah },
                play: { ruqyah.start(router: router) }
            )
            ForEach(custom.routines) { routine in
                Divider().padding(.leading, 56)
                row(
                    icon: "list.bullet.rectangle.fill", title: routine.name,
                    subtitle: "\(count(routine.items.count)) · ~\(routine.minutes) min",
                    settings: { router.sheet = .customRoutine(routine.id) },
                    play: { custom.start(routine.id, router: router) }
                )
            }
            Divider().padding(.leading, 56)
            Button { router.sheet = .customRoutine(nil) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(gold)
                        .frame(width: 32, height: 32)
                        .background(gold.opacity(0.12), in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text("New routine").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                        Text("Copy a preset or pick your own surah ranges").font(.caption).foregroundStyle(vq.textSecondary).lineLimit(1)
                    }
                    Spacer()
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.bottom, 4)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private func count(_ n: Int) -> String { n == 1 ? "1 recitation" : "\(n) recitations" }

    private func row(icon: String, title: String, subtitle: String, settings: @escaping () -> Void, play: @escaping () -> Void) -> some View {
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
