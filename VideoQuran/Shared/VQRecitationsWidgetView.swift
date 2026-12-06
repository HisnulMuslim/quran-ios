//
//  VQRecitationsWidgetView.swift
//  VideoQuran + VideoQuranWidgets
//
//  The Recitations widget (the app's Recitations card on the Home Screen): My routines first, then
//  Before Sleep, Morning & Evening and Ruqyah, each one tap from reciting along. Small shows the first;
//  medium and large list them with a Play button each. Android: ReelsRecitationsWidget.
//

import SwiftUI

struct VQRecitationsWidgetView: View {
    let recitations: [VQWidgetSnapshot.Recitation]
    let size: VQWidgetSize
    /// In the app's guide the previews are pictures, not links.
    var interactive = true

    private var rowLimit: Int { size == .large ? 5 : 3 }

    var body: some View {
        if size == .small, let first = recitations.first {
            small(first)
        } else {
            list
        }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Image(systemName: "text.book.closed.fill").font(.caption2).foregroundStyle(VQWidgetPalette.gold)
            Text("RECITATIONS").font(.caption2.weight(.bold)).tracking(0.6).foregroundStyle(VQWidgetPalette.secondary)
        }
    }

    private func small(_ item: VQWidgetSnapshot.Recitation) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            header
            Spacer(minLength: 4)
            Image(systemName: item.icon).font(.title3).foregroundStyle(VQWidgetPalette.gold)
            Text(item.title).font(.headline).lineLimit(2).minimumScaleFactor(0.8)
            Text(item.detail).font(.caption).foregroundStyle(VQWidgetPalette.secondary).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Label("Recite", systemImage: "play.fill")
                .font(.caption.weight(.bold))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(VQWidgetPalette.mint, in: Capsule())
                .foregroundStyle(VQWidgetPalette.bottom)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: size == .large ? 6 : 4) {
            header
            ForEach(recitations.prefix(rowLimit)) { item in
                link(VQWidgetLink.recite(item.id)) { row(item) }
            }
            if size == .large, recitations.count > rowLimit {
                Text("+\(recitations.count - rowLimit) more in the app")
                    .font(.caption2).foregroundStyle(VQWidgetPalette.secondary)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func row(_ item: VQWidgetSnapshot.Recitation) -> some View {
        HStack(spacing: 10) {
            Image(systemName: item.icon)
                .font(.caption)
                .foregroundStyle(VQWidgetPalette.gold)
                .frame(width: size == .large ? 26 : 22, height: size == .large ? 26 : 22)
                .background(VQWidgetPalette.gold.opacity(0.15), in: Circle())
            if size == .large {
                VStack(alignment: .leading, spacing: 0) {
                    Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(item.detail).font(.caption2).foregroundStyle(VQWidgetPalette.secondary).lineLimit(1)
                }
            } else {
                // Medium: one line a row, so three fit under the header.
                (Text(item.title).font(.subheadline.weight(.semibold))
                    + Text("  ~\(item.minutes) min").font(.caption2).foregroundStyle(VQWidgetPalette.secondary))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Image(systemName: "play.fill")
                .font(.caption2.weight(.bold))
                .foregroundStyle(VQWidgetPalette.bottom)
                .frame(width: size == .large ? 26 : 22, height: size == .large ? 26 : 22)
                .background(VQWidgetPalette.mint, in: Circle())
        }
        .padding(.horizontal, 8)
        .padding(.vertical, size == .large ? 5 : 3)
        .background(VQWidgetPalette.card, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Play \(item.title), \(item.detail)")
    }

    @ViewBuilder
    private func link(_ url: URL, @ViewBuilder content: () -> some View) -> some View {
        if interactive {
            Link(destination: url, label: content)
        } else {
            content()
        }
    }
}
