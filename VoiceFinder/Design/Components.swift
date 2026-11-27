import SwiftUI

// MARK: - Chunky 3D button

enum ChunkyKind {
    case primary, secondary, gold, danger

    var face: Color {
        switch self {
        case .primary: .vfBlue
        case .secondary: .vfCard
        case .gold: .vfGold
        case .danger: .vfRed
        }
    }
    var lip: Color {
        switch self {
        case .primary: .vfBlueDark
        case .secondary: .vfStroke
        case .gold: .vfGoldDark
        case .danger: .vfRedDark
        }
    }
    var text: Color {
        switch self {
        case .gold: .black
        case .secondary: .vfBlueLight
        default: .white
        }
    }
}

struct ChunkyButtonStyle: ButtonStyle {
    var kind: ChunkyKind = .primary
    var height: CGFloat = 56
    var fullWidth = true

    func makeBody(configuration: Configuration) -> some View {
        ChunkyBody(configuration: configuration, kind: kind, height: height, fullWidth: fullWidth)
    }

    private struct ChunkyBody: View {
        let configuration: Configuration
        let kind: ChunkyKind
        let height: CGFloat
        let fullWidth: Bool
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            let pressed = configuration.isPressed && enabled
            let face = enabled ? kind.face : Color.vfCardRaised
            let lip = enabled ? kind.lip : Color.vfStroke
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(lip)
                    .offset(y: Metrics.lip)
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(face)
                    .overlay {
                        if kind == .secondary {
                            RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.vfStroke, lineWidth: 2)
                        }
                    }
                    .offset(y: pressed ? Metrics.lip : 0)
                configuration.label
                    .font(.vf(17, .heavy))
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(enabled ? kind.text : Color.vfTextFaint)
                    .padding(.horizontal, 22)
                    .offset(y: pressed ? Metrics.lip : 0)
            }
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: height)
            .fixedSize(horizontal: !fullWidth, vertical: false)
            .padding(.bottom, Metrics.lip)
            .contentShape(Rectangle())
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
            .onChange(of: pressed) { _, now in if now { Haptics.tap() } }
        }
    }
}

extension ButtonStyle where Self == ChunkyButtonStyle {
    static var chunky: ChunkyButtonStyle { ChunkyButtonStyle() }
    static func chunky(_ kind: ChunkyKind, height: CGFloat = 56, fullWidth: Bool = true) -> ChunkyButtonStyle {
        ChunkyButtonStyle(kind: kind, height: height, fullWidth: fullWidth)
    }
}

// MARK: - Cards & bits

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    var fill: Color = .vfCard
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                    .fill(fill)
                    .overlay(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                        .strokeBorder(Color.vfStroke, lineWidth: 1.5))
            )
    }
}

struct Pill: View {
    let text: String
    var icon: String?
    var color: Color = .vfBlueLight
    var body: some View {
        HStack(spacing: 5) {
            if let icon { Image(systemName: icon).font(.vf(12, .heavy)) }
            Text(text).font(.vf(12, .heavy)).textCase(.uppercase).tracking(0.5)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(color.opacity(0.14)))
    }
}

struct StatBadge: View {
    let icon: String
    let value: String
    let color: Color
    var unit: String? = nil
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.vf(18, .heavy)).foregroundStyle(color)
                .symbolRenderingMode(.hierarchical)
            Text(value).font(.vf(18, .heavy)).foregroundStyle(color).contentTransition(.numericText())
            if let unit { Text(unit).font(.vf(12, .heavy)).foregroundStyle(color.opacity(0.7)) }
        }
    }
}

struct ChunkyProgressBar: View {
    var value: Double
    var color: Color = .vfBlue
    var height: CGFloat = 16

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.vfCardRaised)
                Capsule().fill(color)
                    .frame(width: max(height, geo.size.width * min(max(value, 0), 1)))
                    .overlay(alignment: .top) {
                        Capsule().fill(.white.opacity(0.28)).frame(height: height * 0.28)
                            .padding(.horizontal, height * 0.5).padding(.top, height * 0.18)
                    }
                    .opacity(value <= 0 ? 0 : 1)
            }
        }
        .frame(height: height)
        .animation(.spring(response: 0.45, dampingFraction: 0.7), value: value)
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.vf(13, .heavy)).textCase(.uppercase).tracking(1.2)
            .foregroundStyle(Color.vfTextDim)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Big round icon tile used on intro screens.
struct HeroIcon: View {
    let symbol: String
    var color: Color = .vfBlue
    var size: CGFloat = 120
    @State private var bob = false

    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.15)).frame(width: size * 1.35, height: size * 1.35)
            Circle().fill(color).frame(width: size, height: size)
                .overlay(Circle().fill(.white.opacity(0.18)).frame(width: size * 0.7).offset(x: -size * 0.1, y: -size * 0.2).blur(radius: 8))
            Image(systemName: symbol).font(.system(size: size * 0.45, weight: .heavy, design: .rounded)).foregroundStyle(.white)
        }
        .offset(y: bob ? -6 : 6)
        .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: bob)
        .onAppear { bob = true }
    }
}

extension View {
    func screenBackground() -> some View {
        background(Color.vfBackground.ignoresSafeArea())
    }
}
