import SwiftUI
import simd

struct Theme: Equatable, Identifiable {
    let id: String
    let name: String
    let bg: SIMD3<Float>
    let dim: SIMD3<Float>
    let glyph: SIMD3<Float>
    let glyphForeground: SIMD3<Float>
    let accent: SIMD3<Float>

    static let terminal = Theme(
        id: "TERMINAL",
        name: "TERMINAL",
        bg: hex(0x0A0A0A),
        dim: hex(0x3A3A3A),
        glyph: hex(0xE8E6E1),
        glyphForeground: hex(0xFFFFFF),
        accent: hex(0xFF003C)
    )

    static let matrix = Theme(
        id: "MATRIX",
        name: "MATRIX",
        bg: hex(0x000000),
        dim: hex(0x003B14),
        glyph: hex(0x00FF41),
        glyphForeground: hex(0x7CFFB0),
        accent: hex(0x7CFFB0)
    )

    static let cyanBlueprint = Theme(
        id: "CYAN_BLUEPRINT",
        name: "CYAN.BLUEPRINT",
        bg: hex(0x0B1B2B),
        dim: hex(0x264459),
        glyph: hex(0x7DF9FF),
        glyphForeground: hex(0xFFFFFF),
        accent: hex(0xFF2EC8)
    )

    static let acid = Theme(
        id: "ACID",
        name: "ACID",
        bg: hex(0x0E0E00),
        dim: hex(0x3A3300),
        glyph: hex(0xFFD400),
        glyphForeground: hex(0xFFE76A),
        accent: hex(0xFF1F1F)
    )

    static let xerox = Theme(
        id: "XEROX",
        name: "XEROX",
        bg: hex(0xFAFAF5),
        dim: hex(0xC8C7C0),
        glyph: hex(0x111111),
        glyphForeground: hex(0x000000),
        accent: hex(0x0033FF)
    )

    static let all: [Theme] = [.terminal, .matrix, .cyanBlueprint, .acid, .xerox]
}

@inline(__always)
private func hex(_ rgb: UInt32) -> SIMD3<Float> {
    let r = Float((rgb >> 16) & 0xFF) / 255.0
    let g = Float((rgb >> 8)  & 0xFF) / 255.0
    let b = Float( rgb        & 0xFF) / 255.0
    return SIMD3<Float>(r, g, b)
}

extension SIMD3<Float> {
    var asColor: Color {
        Color(red: Double(x), green: Double(y), blue: Double(z))
    }
}
