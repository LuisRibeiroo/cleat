import SwiftUI

/// The Nautical style (ADR-0008): a petrol blue sidebar, sand surfaces and rope green for what is
/// active. Every color here has a Light and a Dark value; Views use these, never literals.
enum Palette {
    // Surfaces
    /// The window's content.
    static let sand = Color(light: 0xF4F0E6, dark: 0x0F161A)
    /// Rows and cards over the sand.
    static let paper = Color(light: 0xFBF9F3, dark: 0x131D22)
    /// Hairlines and borders.
    static let line = Color(light: 0xDDD6C6, dark: 0x1F2C33)
    /// Fields and the track of segmented controls.
    static let field = Color(light: 0xE9E3D4, dark: 0x162126)

    // Petrol: the sidebar, the menu header and the app's accent.
    static let petrol = Color(light: 0x0F4352, dark: 0x0A1013)
    static let petrolRaised = Color(light: 0x145A6B, dark: 0x17323B)
    static let accent = Color(light: 0x145A6B, dark: 0x2FB6C9)
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x042229)

    // Text over the petrol.
    static let onPetrol = Color(light: 0xE1F0F3, dark: 0xDDE7EB)
    static let onPetrolSecondary = Color(light: 0x8FB6C0, dark: 0x7F929B)
    /// The selected row of the sidebar.
    static let onPetrolSelection = Color.white.opacity(0.14)

    // State: shape and text carry the meaning, these only repeat it.
    /// Rope green: running, booted, connected.
    static let good = Color(light: 0x2E9F4F, dark: 0x3DD68C)
    static let warn = Color(light: 0xC98A0B, dark: 0xF5B83D)
    static let bad = Color(light: 0xC8443F, dark: 0xF26D78)
    // The same states as text over their own tint, darker in Light so it stays readable.
    static let goodText = Color(light: 0x1F7236, dark: 0x3DD68C)
    static let warnText = Color(light: 0x855C04, dark: 0xF5B83D)
    static let badText = Color(light: 0xA8322D, dark: 0xF8939B)

    // Tiles of the Settings categories that no other color stands for.
    static let violet = Color(light: 0x7C5CD6, dark: 0x8B6FE0)
    static let slate = Color(light: 0x66757D, dark: 0x5C6E77)
    static let onTile = Color(light: 0xFFFFFF, dark: 0xFFFFFF)
    /// Text over an amber badge.
    static let onWarn = Color(light: 0x1A1200, dark: 0x1A1200)
    /// The screen drawn behind the preview of the floating Cleat.
    static let desktop = Color(light: 0x5E8C99, dark: 0x22424D)

    // Platforms: the same weight for both.
    static let ios = Color(light: 0x2F6FD6, dark: 0x6FA8FF)
    static let android = Color(light: 0x2E9F4F, dark: 0x58D68D)

    // The floating Cleat sits over any window, so its colors do not change with the appearance.
    static let handleBody = Color(light: 0x0F4352, dark: 0x0F4352)
    static let handleOutline = Color(light: 0xFFFFFF, dark: 0xFFFFFF)
    static let handleRope = Color(light: 0x3DD68C, dark: 0x3DD68C)
    static let cable = Color(light: 0x3DD68C, dark: 0x3DD68C)
    // The USB-C plug, from above: overmold and collar.
    static let plugOvermold = Color(light: 0x24363D, dark: 0x24363D)
    static let plugCollar = Color(light: 0x4A6068, dark: 0x4A6068)
}
