import SwiftUI
import VoiceCore

/// Horizontal keyboard that shows a range (light blue) and a comfortable zone (solid blue).
struct PianoStrip: View {
    let range: ClosedRange<Int>
    let highlight: ClosedRange<Int>
    /// Optional third band, e.g. a song's melody range.
    var overlay: ClosedRange<Int>? = nil
    var height: CGFloat = 86

    /// Show whole octaves around everything we need to display.
    private var span: ClosedRange<Int> {
        let lo = min(range.lowerBound, highlight.lowerBound, overlay?.lowerBound ?? 127)
        let hi = max(range.upperBound, highlight.upperBound, overlay?.upperBound ?? 0)
        let start = (lo - 2) - ((lo - 2) % 12 + 12) % 12          // C at or below
        var end = (hi + 2) + (11 - ((hi + 2) % 12 + 12) % 12)     // B at or above
        if end - start < 23 { end = start + 23 }
        return start...end
    }

    var body: some View {
        let keys = Array(span)
        let whites = keys.filter { !Pitch.isBlackKey($0) }
        Canvas { ctx, size in
            let w = size.width / CGFloat(whites.count)
            let keyH = size.height - 18
            var xOf: [Int: CGFloat] = [:]
            for (i, m) in whites.enumerated() { xOf[m] = CGFloat(i) * w }

            func color(_ m: Int, black: Bool) -> Color {
                if let o = overlay, o.contains(m) {
                    if highlight.contains(m) { return .vfGold }
                    return .vfOrange.opacity(black ? 0.9 : 0.75)
                }
                if highlight.contains(m) { return black ? .vfBlueDark : .vfBlue }
                if range.contains(m) { return black ? Color.vfBlueDark.opacity(0.45) : Color.vfBlue.opacity(0.42) }
                return black ? Color(hex: 0x050607) : Color(hex: 0x2A2F36)
            }

            for m in whites {
                let r = CGRect(x: xOf[m]! + 1, y: 0, width: w - 2, height: keyH)
                ctx.fill(Path(roundedRect: r, cornerRadius: 4), with: .color(color(m, black: false)))
                if m % 12 == 0 {
                    ctx.draw(Text(notes: Pitch.name(m), size: 10).foregroundColor(.vfTextDim),
                             at: CGPoint(x: xOf[m]! + w / 2, y: size.height - 6))
                }
            }
            for m in keys where Pitch.isBlackKey(m) {
                guard let left = xOf[m - 1] else { continue }
                let bw = w * 0.62
                let r = CGRect(x: left + w - bw / 2, y: 0, width: bw, height: keyH * 0.6)
                ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(color(m, black: true)))
                ctx.stroke(Path(roundedRect: r, cornerRadius: 3), with: .color(.black), lineWidth: 1)
            }
        }
        .frame(height: height)
        .accessibilityLabel("Range \(Pitch.rangeName(range.lowerBound, range.upperBound)), comfortable \(Pitch.rangeName(highlight.lowerBound, highlight.upperBound))")
    }
}
