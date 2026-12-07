//
//  SalahTimesTheme.swift
//  SalahTimes
//

import SwiftUI

struct SalahColors {
    let primary: Color
    let onPrimary: Color
    let primaryContainer: Color
    let background: Color
    let onBackground: Color
    let surface: Color
    let onSurface: Color
    let surfaceVariant: Color
    let onSurfaceVariant: Color
    let outline: Color
    let outlineVariant: Color

    static func forScheme(_ scheme: ColorScheme) -> SalahColors {
        if scheme == .dark {
            return SalahColors(
                primary: Color(hex: 0x7D8CE0),
                onPrimary: Color(hex: 0x0F1326),
                primaryContainer: Color(hex: 0x282E4A),
                background: Color(hex: 0x141416),
                onBackground: Color(hex: 0xECEEF2),
                surface: Color(hex: 0x1C1C1F),
                onSurface: Color(hex: 0xECEEF2),
                surfaceVariant: Color(hex: 0x25262B),
                onSurfaceVariant: Color(hex: 0xA6AAB6),
                outline: Color(hex: 0x3A3C46),
                outlineVariant: Color(hex: 0x2A2B32)
            )
        } else {
            return SalahColors(
                primary: Color(hex: 0x4758B8),
                onPrimary: Color.white,
                primaryContainer: Color(hex: 0xE1E5FF),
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
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
