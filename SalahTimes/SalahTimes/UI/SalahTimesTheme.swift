//
//  SalahTimesTheme.swift
//  SalahTimes
//

import SwiftUI

struct SalahColors {
    let primary: Color
    let onPrimary: Color
    let primaryContainer: Color
    let secondary: Color
    let background: Color
    let onBackground: Color
    let surface: Color
    let onSurface: Color
    let surfaceVariant: Color
    let onSurfaceVariant: Color
    let outline: Color
    let outlineVariant: Color

    static func forTheme(_ theme: SalahWidgetTheme) -> SalahColors {
        switch theme {
        case .charcoal:
            return SalahColors(
                primary: Color(hex: 0x6FD3B8),
                onPrimary: Color(hex: 0x0A241D),
                primaryContainer: Color(hex: 0x1E3B34),
                secondary: Color(hex: 0xE8C987),
                background: Color(hex: 0x141416),
                onBackground: Color(hex: 0xECEEF2),
                surface: Color(hex: 0x1C1C1F),
                onSurface: Color(hex: 0xECEEF2),
                surfaceVariant: Color(hex: 0x25262B),
                onSurfaceVariant: Color(hex: 0xA6AAB6),
                outline: Color(hex: 0x3A3C46),
                outlineVariant: Color(hex: 0x2A2B32)
            )
        case .charcoalGold:
            return SalahColors(
                primary: Color(hex: 0xE8C987),
                onPrimary: Color(hex: 0x281F0A),
                primaryContainer: Color(hex: 0x3B321F),
                secondary: Color(hex: 0xE8C987),
                background: Color(hex: 0x141416),
                onBackground: Color(hex: 0xECEEF2),
                surface: Color(hex: 0x1C1C1F),
                onSurface: Color(hex: 0xECEEF2),
                surfaceVariant: Color(hex: 0x25262B),
                onSurfaceVariant: Color(hex: 0xA6AAB6),
                outline: Color(hex: 0x3A3C46),
                outlineVariant: Color(hex: 0x2A2B32)
            )
        case .frostedGlass:
            return SalahColors(
                primary: Color(hex: 0x7D8CE0),
                onPrimary: Color(hex: 0x0F1326),
                primaryContainer: Color(hex: 0x282E4A),
                secondary: Color(hex: 0xE8C987),
                background: Color(hex: 0x101218),
                onBackground: Color.white,
                surface: Color(hex: 0x181B24),
                onSurface: Color.white,
                surfaceVariant: Color(hex: 0x232734),
                onSurfaceVariant: Color(hex: 0xB0B6C8),
                outline: Color(hex: 0x3A3F52),
                outlineVariant: Color(hex: 0x2B2F3E)
            )
        case .midnightGold:
            return SalahColors(
                primary: Color(hex: 0x7CC4FA),
                onPrimary: Color(hex: 0x0A2033),
                primaryContainer: Color(hex: 0x1A3656),
                secondary: Color(hex: 0xE8C987),
                background: Color(hex: 0x0D1628),
                onBackground: Color.white,
                surface: Color(hex: 0x132038),
                onSurface: Color.white,
                surfaceVariant: Color(hex: 0x1C2D4D),
                onSurfaceVariant: Color(hex: 0xA6B8D4),
                outline: Color(hex: 0x2D4366),
                outlineVariant: Color(hex: 0x203352)
            )
        case .emerald:
            return SalahColors(
                primary: Color(hex: 0x6FD3B8),
                onPrimary: Color(hex: 0x07221C),
                primaryContainer: Color(hex: 0x1A4E41),
                secondary: Color(hex: 0xE8C987),
                background: Color(hex: 0x07221C),
                onBackground: Color.white,
                surface: Color(hex: 0x0D332B),
                onSurface: Color.white,
                surfaceVariant: Color(hex: 0x15453A),
                onSurfaceVariant: Color(hex: 0xA8CFC4),
                outline: Color(hex: 0x285C4E),
                outlineVariant: Color(hex: 0x1D4A3E)
            )
        case .light:
            return SalahColors(
                primary: Color(hex: 0x4758B8),
                onPrimary: Color.white,
                primaryContainer: Color(hex: 0xE1E5FF),
                secondary: Color(hex: 0x9A6B1E),
                background: Color(hex: 0xF6F7FA),
                onBackground: Color(hex: 0x181A20),
                surface: Color.white,
                onSurface: Color(hex: 0x181A20),
                surfaceVariant: Color(hex: 0xECEEF5),
                onSurfaceVariant: Color(hex: 0x5A5F70),
                outline: Color(hex: 0xC8CCD9),
                outlineVariant: Color(hex: 0xE2E5EE)
            )
        }
    }

    static func forScheme(_ scheme: ColorScheme) -> SalahColors {
        forTheme(scheme == .light ? .light : .charcoal)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
