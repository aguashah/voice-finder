import Foundation

/// Singer tiers, earned with XP. Every tier but the last has three divisions (I → III).
public enum Tier: Int, CaseIterable, Comparable, Sendable {
    case beginner, risingVoice, singer, performer, soloist, headliner, virtuoso, vocalLegend

    public var name: String {
        switch self {
        case .beginner: "Beginner"
        case .risingVoice: "Rising Voice"
        case .singer: "Singer"
        case .performer: "Performer"
        case .soloist: "Soloist"
        case .headliner: "Headliner"
        case .virtuoso: "Virtuoso"
        case .vocalLegend: "Vocal Legend"
        }
    }

    /// XP needed to enter the tier.
    public var minXP: Int { [0, 100, 250, 500, 850, 1300, 1900, 2800][rawValue] }

    public var next: Tier? { Tier(rawValue: rawValue + 1) }

    /// XP needed for division 1, 2 or 3 of this tier.
    public func divisionXP(_ division: Int) -> Int {
        guard let next else { return minXP }
        let step = Double(next.minXP - minXP) / 3
        return minXP + Int((step * Double(division - 1)).rounded(.up))
    }
    public var hasDivisions: Bool { self != .vocalLegend }

    public static func < (a: Tier, b: Tier) -> Bool { a.rawValue < b.rawValue }
}

public struct Rank: Equatable, Sendable {
    public let tier: Tier
    /// 1...3 (always 1 for Vocal Legend).
    public let division: Int
    /// 0...1 progress to the next division (1 at the top).
    public let progress: Double
    /// XP still needed for the next division or tier; nil at the very top.
    public let xpToNext: Int?
    public let xp: Int

    public var title: String {
        tier.hasDivisions ? "\(tier.name) \(["I", "II", "III"][division - 1])" : tier.name
    }

    public static func forXP(_ xp: Int) -> Rank {
        let xp = max(0, xp)
        let tier = Tier.allCases.last { xp >= $0.minXP } ?? .beginner
        guard let next = tier.next else {
            return Rank(tier: tier, division: 1, progress: 1, xpToNext: nil, xp: xp)
        }
        let span = Double(next.minXP - tier.minXP)
        let step = span / 3
        let into = Double(xp - tier.minXP)
        let division = min(3, Int(into / step) + 1)
        let divStart = Double(tier.minXP) + step * Double(division - 1)
        let divEnd = division == 3 ? Double(next.minXP) : divStart + step
        let progress = min(1, max(0, (Double(xp) - divStart) / (divEnd - divStart)))
        return Rank(tier: tier, division: division, progress: progress,
                    xpToNext: Int((divEnd - Double(xp)).rounded(.up)), xp: xp)
    }

    /// Ordering value: tier, then division.
    public var level: Int { tier.rawValue * 3 + division }
}
