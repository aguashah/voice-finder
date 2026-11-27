import SwiftUI
import UIKit

// MARK: - Palette (blue on black)

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    static let vfBackground = Color(hex: 0x000000)
    static let vfCard = Color(hex: 0x121417)
    static let vfCardRaised = Color(hex: 0x1B1F24)
    static let vfStroke = Color(hex: 0x262B32)
    static let vfLipGrey = Color(hex: 0x0A0C0E)

    // The accent family follows the singer's tier (see TierTheme). Beginner is the original blue.
    static var vfBlue: Color { TierTheme.current.primary }
    static var vfBlueDark: Color { TierTheme.current.dark }
    static var vfBlueLight: Color { TierTheme.current.light }
    static var vfBlueDeep: Color { TierTheme.current.deep }

    static let vfGold = Color(hex: 0xFFC53D)
    static let vfGoldDark = Color(hex: 0xC48A00)
    static let vfOrange = Color(hex: 0xFF8A1F)
    static let vfRed = Color(hex: 0xFF4D5A)
    static let vfRedDark = Color(hex: 0xB8242F)

    static let vfText = Color.white
    static let vfTextDim = Color(hex: 0x8D95A1)
    static let vfTextFaint = Color(hex: 0x4D5560)
}

// MARK: - Type: SF Pro Rounded, bold

extension Font {
    static func vf(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

enum Metrics {
    static let gutter: CGFloat = 20
    static let corner: CGFloat = 20
    static let lip: CGFloat = 5
}

// MARK: - Haptics

@MainActor
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()

    static func tap() { light.impactOccurred() }
    static func tick() { rigid.impactOccurred(intensity: 0.6) }
    static func success() { notify.notificationOccurred(.success) }
    static func warning() { notify.notificationOccurred(.warning) }
    static func error() { notify.notificationOccurred(.error) }
}
