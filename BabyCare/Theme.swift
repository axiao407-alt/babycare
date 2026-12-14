import SwiftUI
import UIKit

enum Palette {
    static let feed    = dyn(0xFF6B4A, 0xFF8A66)
    static let amber   = dyn(0xF5A623, 0xFFC04D)
    static let teal    = dyn(0x1FA896, 0x3CC9B6)
    static let sky     = dyn(0x3E97DE, 0x64B5F6)
    static let violet  = dyn(0x8B6FE8, 0xA78BFA)
    static let cocoa   = dyn(0xA9713B, 0xC89058)
    static let berry   = dyn(0xE85D8A, 0xF27DA5)
    static let success = dyn(0x3FA96B, 0x5BC98A)
    static let danger  = dyn(0xE5484D, 0xFF6B6E)
    static let bg      = dyn(0xFFF6EC, 0x171310)
    static let card    = dyn(0xFFFFFF, 0x241E19)
    static let ink     = dyn(0x33261C, 0xF5EDE4)
    static let inkSoft = dyn(0x8A7A6C, 0xA89A8C)
    static let track   = dyn(0xF0E3D3, 0x37302A)

    static func dyn(_ light: UInt, _ dark: UInt) -> Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light)
        })
    }
}

extension UIColor {
    convenience init(rgb: UInt) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1
        )
    }
}

struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(Palette.card)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
}

extension Font {
    static func rounded(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .rounded).weight(weight)
    }
}