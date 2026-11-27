import SwiftUI
import VoiceCore

/// Colours and badge style for each tier. The whole app's accent recolours when you rank up.
struct TierTheme: Equatable {
    let tier: Tier
    let primary: Color
    let dark: Color
    let light: Color
    let deep: Color
    /// Badge fill, top to bottom.
    let gradient: [Color]
    let symbol: String

    /// The active theme. Set by RootView from the active profile's XP.
    nonisolated(unsafe) static var current = TierTheme.for(.beginner)

    /// 0 = flat … 4 = fully animated. Higher tiers get rims, wings, rays and shimmer.
    var flair: Int {
        switch tier {
        case .beginner, .risingVoice: 0
        case .singer, .performer: 1
        case .soloist, .headliner: 2
        case .virtuoso: 3
        case .vocalLegend: 4
        }
    }

    static func `for`(_ t: Tier) -> TierTheme {
        switch t {
        case .beginner:
            TierTheme(tier: t, primary: Color(hex: 0x2F80FF), dark: Color(hex: 0x1A56C4), light: Color(hex: 0x8BBBFF),
                      deep: Color(hex: 0x0B1E3D), gradient: [Color(hex: 0x5C9BFF), Color(hex: 0x1A56C4)], symbol: "music.note")
        case .risingVoice:
            TierTheme(tier: t, primary: Color(hex: 0x14B8A6), dark: Color(hex: 0x0B7F73), light: Color(hex: 0x7FE3D8),
                      deep: Color(hex: 0x06302C), gradient: [Color(hex: 0x4FD8C8), Color(hex: 0x0B7F73)], symbol: "waveform")
        case .singer:
            TierTheme(tier: t, primary: Color(hex: 0x22C55E), dark: Color(hex: 0x15803D), light: Color(hex: 0x86EFAC),
                      deep: Color(hex: 0x0A2E18), gradient: [Color(hex: 0x6EE7A0), Color(hex: 0x15803D)], symbol: "music.mic")
        case .performer:
            TierTheme(tier: t, primary: Color(hex: 0xF97316), dark: Color(hex: 0xB34A08), light: Color(hex: 0xFDBA74),
                      deep: Color(hex: 0x3A1806), gradient: [Color(hex: 0xFFB070), Color(hex: 0xC2410C)], symbol: "music.quarternote.3")
        case .soloist:
            TierTheme(tier: t, primary: Color(hex: 0xE11D48), dark: Color(hex: 0x9F1239), light: Color(hex: 0xFDA4AF),
                      deep: Color(hex: 0x3A0714), gradient: [Color(hex: 0xFF6B8B), Color(hex: 0x9F1239)], symbol: "star.fill")
        case .headliner:
            TierTheme(tier: t, primary: Color(hex: 0xD946EF), dark: Color(hex: 0x9D1FB0), light: Color(hex: 0xF0ABFC),
                      deep: Color(hex: 0x330A3B), gradient: [Color(hex: 0xF5A3FF), Color(hex: 0x9D1FB0)], symbol: "flame.fill")
        case .virtuoso:
            TierTheme(tier: t, primary: Color(hex: 0x7C3AED), dark: Color(hex: 0x5221B5), light: Color(hex: 0xC4B5FD),
                      deep: Color(hex: 0x1B0D3D), gradient: [Color(hex: 0xC9B6FF), Color(hex: 0x7C3AED), Color(hex: 0x3B1A8A)],
                      symbol: "wand.and.stars")
        case .vocalLegend:
            TierTheme(tier: t, primary: Color(hex: 0x4F46E5), dark: Color(hex: 0x312BA8), light: Color(hex: 0xA5F3FC),
                      deep: Color(hex: 0x120F3A), gradient: [Color(hex: 0x22D3EE), Color(hex: 0x818CF8), Color(hex: 0xF472B6)],
                      symbol: "crown.fill")
        }
    }

    /// Shimmering colours for the top tiers' rings and text.
    static let aurora: [Color] = [Color(hex: 0x22D3EE), Color(hex: 0x818CF8), Color(hex: 0xF472B6),
                                  Color(hex: 0xFDE68A), Color(hex: 0x22D3EE)]
}
