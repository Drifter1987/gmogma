//
//  Theme.swift
//  gmogma
//
//  The dark shell and iris accent the whole app is drawn with.
//

import SwiftUI

enum Theme {
    static let ink = Color(hex: 0x1E1E1E)
    static let surface = Color(hex: 0x2C2C2C)
    static let field = Color(hex: 0x383838)
    static let hairline = Color(hex: 0x3D3D3D)
    static let outline = Color(hex: 0x4A4A4A)
    static let backdrop = Color(hex: 0x121214)
    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0xB3B3B3)
    static let textTertiary = Color(hex: 0x7C7C82)
    static let iris = Color(hex: 0x6E5BFF)
    static let amber = Color(hex: 0xFFC857)
    static let coral = Color(hex: 0xFF6B4A)
    static let mint = Color(hex: 0x9FE3C2)
    static let lilac = Color(hex: 0xC9BDFF)
    static let boardPaper = Color(hex: 0xF5F5F3)
    static let stickyInk = Color(hex: 0x1A1A1A)
    static let danger = Color(hex: 0xFF6B6B)
    static let previewBackdrop = Color(hex: 0xEDEDEF)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

enum GmFont {
    static let screenTitle = Font.system(size: 19, weight: .semibold)
    static let sectionTitle = Font.system(size: 14, weight: .semibold)
    static let cardTitle = Font.system(size: 15, weight: .semibold)
    static let body = Font.system(size: 13, weight: .regular)
    static let caption = Font.system(size: 11.5, weight: .regular)
    static let label = Font.system(size: 11, weight: .semibold)
    static let tiny = Font.system(size: 10, weight: .semibold)
}
