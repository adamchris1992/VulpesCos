import SwiftUI

enum VulpesTheme {
    static let background = Color(hex: 0x1C1C1E)
    static let cardBackground = Color(hex: 0x2C2C2C)
    static let elevatedSurface = Color(hex: 0x363638)
    static let accent = Color(hex: 0xFF6B35)
    static let secondaryText = Color(hex: 0xAEAEB2)
    static let subtleBorder = Color.white.opacity(0.08)

    static let cornerRadius: CGFloat = 14
    static let smallCornerRadius: CGFloat = 10
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
