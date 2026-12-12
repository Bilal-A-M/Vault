import SwiftUI
import UIKit

// MARK: - "The Black Card" colour tokens (see DESIGN.md)
//
// Three colours mean something: sky is Bilal, rose is Hiba, lime is progress.
// Platinum is for actions. Everything else is black, graphite and grey.
// Shared with the widget extension, so keep this file free of app-only types.

enum VaultColor {
    // Surfaces
    static let background = Color(light: 0xF4F5F7, dark: 0x09090B)
    static let card = Color(light: 0xFFFFFF, dark: 0x121215)
    static let raised = Color(light: 0xECEEF1, dark: 0x1C1C21)
    // Edges and tracks get firmer under Increase Contrast.
    static let hairline = Color(light: Color.black.opacity(0.07), dark: Color.white.opacity(0.07),
                                highLight: Color.black.opacity(0.18), highDark: Color.white.opacity(0.18))
    static let separator = Color(light: Color.black.opacity(0.10), dark: Color.white.opacity(0.10),
                                 highLight: Color.black.opacity(0.22), highDark: Color.white.opacity(0.22))
    static let track = Color(light: Color.black.opacity(0.08), dark: Color.white.opacity(0.08),
                             highLight: Color.black.opacity(0.16), highDark: Color.white.opacity(0.16))

    // Text
    static let textPrimary = Color(light: 0x141416, dark: 0xF3F4F6)
    // Tertiary clears 4.5:1 on every surface, raised included. Under Increase
    // Contrast both greys move a step towards primary.
    static let textSecondary = Color(light: 0x5A5F68, dark: 0xA3A7AE, highLight: 0x464A52, highDark: 0xC4C8CE)
    static let textTertiary = Color(light: 0x656A73, dark: 0x8B8F97, highLight: 0x50555D, highDark: 0xA8ACB3)

    // Action accent: platinum in dark mode, graphite in light mode.
    static let accent = Color(light: 0x4A5260, dark: 0xD9DDE3)
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x0E0F12)
    static let accentTop = Color(light: 0x2C3038, dark: 0xF5F6F8)
    static let accentBottom = Color(light: 0x16181C, dark: 0xC6CBD3)

    // Progress: electric lime in dark mode; deep olive in light mode, because
    // lime fails contrast on white. The olive clears 4.5:1 as text on every
    // light surface (4.8:1 on raised), and white on it reads at 5.5:1.
    static let progress = Color(light: 0x4A740A, dark: 0xC8F06A, highLight: 0x365A06, highDark: 0xD6F78C)
    static let onProgress = Color(light: 0xFFFFFF, dark: 0x0E0F12)

    // System
    static let destructive = Color(hex: 0xFF453A)
}

extension PersonColor {
    /// Light end of the person's gradient (dark mode text, dots, bars).
    var light: Color {
        switch self {
        case .sky: Color(hex: 0x8FD3E0)
        case .rose: Color(hex: 0xE9B3B9)
        case .lavender: Color(hex: 0xC9C1EC)
        case .sage: Color(hex: 0xC3D8B2)
        case .coral: Color(hex: 0xF2C0A8)
        case .slate: Color(hex: 0xC4C9D2)
        }
    }

    /// Deep end of the gradient.
    var deep: Color {
        switch self {
        case .sky: Color(hex: 0x5B8FD9)
        case .rose: Color(hex: 0xC9789A)
        case .lavender: Color(hex: 0x8F82CF)
        case .sage: Color(hex: 0x82A96E)
        case .coral: Color(hex: 0xD98767)
        case .slate: Color(hex: 0x7F8796)
        }
    }

    /// The single colour used for charts and dots: light in dark mode, deep in light mode.
    var solid: Color { Color(light: deep, dark: light) }

    var gradient: LinearGradient {
        LinearGradient(colors: [light, deep], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - Helpers

extension Color {
    /// A colour that resolves differently in light and dark mode.
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }

    init(light: UInt32, dark: UInt32) {
        self.init(light: Color(hex: light), dark: Color(hex: dark))
    }

    /// A colour that also has stronger versions for Increase Contrast.
    init(light: Color, dark: Color, highLight: Color, highDark: Color) {
        self.init(uiColor: UIColor { traits in
            let high = traits.accessibilityContrast == .high
            return traits.userInterfaceStyle == .dark
                ? UIColor(high ? highDark : dark)
                : UIColor(high ? highLight : light)
        })
    }

    init(light: UInt32, dark: UInt32, highLight: UInt32, highDark: UInt32) {
        self.init(light: Color(hex: light), dark: Color(hex: dark),
                  highLight: Color(hex: highLight), highDark: Color(hex: highDark))
    }

    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}
