//
//  VQTheme.swift
//  VideoQuran
//
//  Port of ReelsTheme: LightReelsPalette, ObsidianEmeraldDarkPalette, SmokedEspressoDarkPalette,
//  and the reader's ReaderChromeColors per reading theme.
//

import NoorFont
import SwiftUI
import UIKit

struct VQColors: Equatable {
    let isDark: Bool
    let background: Color
    let toolbar: Color
    let card: Color
    let elevated: Color
    let accent: Color
    let accentFill: Color
    let onAccentFill: Color
    let badgeBg: Color
    let badgeText: Color
    let textPrimary: Color
    let textSecondary: Color
    let stroke: Color
    let divider: Color
    let iconNeutral: Color
    let pillBg: Color
    let pillBorder: Color
    let activeBorder: Color

    static let light = VQColors(
        isDark: false,
        background: hex(0xF6F4EE), toolbar: hex(0xFDFBF6), card: hex(0xFFFFFF), elevated: hex(0xF1EDE2),
        accent: hex(0x0E4A38), accentFill: hex(0x0E3F30), onAccentFill: .white,
        badgeBg: hex(0xE7EFEA), badgeText: hex(0x0E4A38),
        textPrimary: hex(0x0C1F19), textSecondary: hex(0x475B53),
        stroke: hex(0x0E3F30, 0.12), divider: hex(0x0C1F19, 0.08), iconNeutral: hex(0x0E4A38),
        pillBg: hex(0xE7EFEA), pillBorder: hex(0x0E3F30, 0.18), activeBorder: hex(0x0E4A38)
    )

    static let obsidianEmerald = VQColors(
        isDark: true,
        background: hex(0x101212), toolbar: hex(0x141515), card: hex(0x1A1B1B), elevated: hex(0x232425),
        accent: hex(0xECECEC), accentFill: hex(0x0E5A47), onAccentFill: hex(0xF4F7F6),
        badgeBg: hex(0x242626), badgeText: hex(0xD4D7D6),
        textPrimary: hex(0xECECEC), textSecondary: hex(0xA0A5A3),
        stroke: hex(0x2E3032), divider: hex(0x232526), iconNeutral: hex(0xB3B8B6),
        pillBg: hex(0x2B2E30), pillBorder: hex(0x3E4245), activeBorder: hex(0x1C755E)
    )

    static let smokedEspresso = VQColors(
        isDark: true,
        background: hex(0x110F0D), toolbar: hex(0x151310), card: hex(0x191614), elevated: hex(0x221F1C),
        accent: hex(0xF2EFE9), accentFill: hex(0x0E5A47), onAccentFill: hex(0xF5F2EC),
        badgeBg: hex(0x24211D), badgeText: hex(0xDBD5CB),
        textPrimary: hex(0xF2EFE9), textSecondary: hex(0xA6A096),
        stroke: hex(0x332E29), divider: hex(0x23201D), iconNeutral: hex(0xB8B2A8),
        pillBg: hex(0x2D2824), pillBorder: hex(0x423B35), activeBorder: hex(0x1C755E)
    )

    static func resolve(colorScheme: ColorScheme, darkStyle: VQDarkStyle) -> VQColors {
        guard colorScheme == .dark else { return .light }
        return darkStyle == .smokedEspresso ? .smokedEspresso : .obsidianEmerald
    }
}

/// Reader canvas colours (Android ReaderChromeColors).
struct VQReaderColors: Equatable {
    let canvas: Color
    let bar: Color
    let text: Color
    let secondary: Color
    let accent: Color
    let band: Color
    let isDark: Bool

    static func resolve(_ theme: VQReadingTheme, dark: VQColors) -> VQReaderColors {
        switch theme {
        case .light:
            VQReaderColors(canvas: hex(0xFFFFFF), bar: hex(0xFDFBF6), text: hex(0x022B24), secondary: hex(0x475B53), accent: hex(0x022B24), band: hex(0x022B24, 0.04), isDark: false)
        case .cream:
            VQReaderColors(canvas: hex(0xFFFDF9), bar: hex(0xF8F3E8), text: hex(0x022B24), secondary: hex(0x5B5446), accent: hex(0x022B24), band: hex(0x6B5A2E, 0.06), isDark: false)
        case .sage:
            VQReaderColors(canvas: hex(0xEEF5F0), bar: hex(0xE4EEE7), text: hex(0x022B24), secondary: hex(0x47605A), accent: hex(0x022B24), band: hex(0x022B24, 0.05), isDark: false)
        case .slate:
            VQReaderColors(canvas: hex(0x1E242B), bar: hex(0x182027), text: hex(0xF0F4F8), secondary: hex(0xA7B3BF), accent: hex(0x80CBC4), band: hex(0xFFFFFF, 0.04), isDark: true)
        case .dark:
            VQReaderColors(canvas: dark.background, bar: dark.toolbar, text: dark.textPrimary, secondary: dark.textSecondary, accent: dark.textPrimary, band: hex(0xFFFFFF, 0.03), isDark: true)
        }
    }
}

/// Teal used by the ornamental surah banner and highlights (Android translationview header).
let vqBannerTeal = hex(0x6FD3C1)
let vqGold = hex(0xE8C987)

private struct VQColorsKey: EnvironmentKey {
    static let defaultValue = VQColors.light
}

extension EnvironmentValues {
    var vq: VQColors {
        get { self[VQColorsKey.self] }
        set { self[VQColorsKey.self] = newValue }
    }
}

/// Injects the palette for the current colour scheme and dark style.
struct VQThemed: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var settings: VQSettings

    func body(content: Content) -> some View {
        let colors = VQColors.resolve(colorScheme: scheme, darkStyle: settings.darkStyle)
        content
            .environment(\.vq, colors)
            .tint(colors.isDark ? hex(0x1C9C7B) : colors.accent)
    }
}

extension View {
    func vqThemed() -> some View { modifier(VQThemed()) }
}

func hex(_ value: UInt32, _ alpha: Double = 1) -> Color {
    Color(
        .sRGB,
        red: Double((value >> 16) & 0xFF) / 255,
        green: Double((value >> 8) & 0xFF) / 255,
        blue: Double(value & 0xFF) / 255,
        opacity: alpha
    )
}

enum VQPalette {
    /// Backdrop gradients (ForYouReelsCatalog.gradients) for Calm Gradient mode.
    static let gradients: [[Color]] = [
        [hex(0x0A332A), hex(0x041D18), hex(0x080D0C)],
        [hex(0x282038), hex(0x141122), hex(0x080D0C)],
        [hex(0x3A2314), hex(0x1D130D), hex(0x080D0C)],
        [hex(0x0E2A3D), hex(0x081924), hex(0x080D0C)],
        [hex(0x163628), hex(0x0B1F17), hex(0x080D0C)],
    ]

    static func gradient(_ index: Int) -> LinearGradient {
        LinearGradient(colors: gradients[abs(index) % gradients.count], startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Fonts

extension Font {
    static func quranArabic(_ size: Double, font: VQArabicFont = .hafsBold) -> Font {
        let points = size * VQSettings.arabicPointScale
        switch font {
        case .hafsBold: return .custom(.quran, size: points)
        case .kitab: return .custom(.arabic, size: points)
        case .naskh: return .custom("GeezaPro", size: points * 0.9)
        case .system: return .system(size: points * 0.9)
        }
    }

    static func suraGlyph(_ size: Double) -> Font { .custom(.suraNames, size: size) }
}

// MARK: - Arabic helpers

enum VQArabic {
    private static let digits: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]

    static func number(_ value: Int) -> String {
        String(String(value).compactMap { $0.wholeNumberValue.map { digits[$0] } })
    }

    /// Ayah text followed by its number in Arabic-Indic digits, exactly as Android builds it; the
    /// KFGQPC Hafs v13 face draws those digits inside the ornamented end-of-ayah marker.
    static func withEndMarker(_ text: String, ayah: Int) -> String {
        "\(text)\u{00A0}\(number(ayah))"
    }
}

// MARK: - Common components

/// Rounded pill button used across Android's chrome (`pillActionBg` + border).
struct VQPill<Label: View>: View {
    var filled = false
    let action: () -> Void
    @ViewBuilder let label: Label
    @Environment(\.vq) private var vq

    var body: some View {
        Button(action: action) {
            label
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .foregroundStyle(filled ? vq.onAccentFill : vq.textPrimary)
                .background(filled ? vq.accentFill : vq.pillBg, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(filled ? .clear : vq.pillBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// Circular icon button used in top bars.
struct VQIconButton: View {
    let systemName: String
    let label: String
    var filled = false
    let action: () -> Void
    @Environment(\.vq) private var vq

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 40, height: 40)
                .foregroundStyle(filled ? vq.onAccentFill : vq.textPrimary)
                .background(filled ? vq.accentFill : vq.pillBg.opacity(0.9), in: Circle())
                .overlay(Circle().stroke(vq.pillBorder, lineWidth: filled ? 0 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Small rounded label used for badges (Offline, Downloaded, Built-in…).
struct VQBadge: View {
    let text: String
    @Environment(\.vq) private var vq

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(vq.badgeBg, in: Capsule())
            .foregroundStyle(vq.badgeText)
    }
}

/// Segmented chip row matching Android's option chips in settings sheets.
struct VQChipRow<T: Hashable>: View {
    let options: [T]
    @Binding var selection: T
    let title: (T) -> String
    @Environment(\.vq) private var vq

    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button { selection = option } label: {
                    Text(title(option))
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .foregroundStyle(selected ? vq.onAccentFill : vq.textPrimary)
                        .background(selected ? vq.accentFill : vq.card, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? vq.activeBorder : vq.stroke, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Section caption used inside sheets ("Reading Theme", "Text Sizes"…).
struct VQSectionLabel: View {
    let text: String
    @Environment(\.vq) private var vq
    var body: some View {
        Text(text).font(.subheadline.weight(.bold)).foregroundStyle(vq.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
