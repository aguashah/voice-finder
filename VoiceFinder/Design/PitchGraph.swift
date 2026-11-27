import SwiftUI
import VoiceCore

/// Target bars versus the live sung pitch line, with a playhead.
struct PitchGraph: View {
    let steps: [ExerciseStep]
    let frames: [PitchFrame]
    let playhead: Double?
    var height: CGFloat = 280

    private var total: Double { max(steps.reduce(0) { $0 + $1.duration }, 0.1) }
    private var yRange: ClosedRange<Double> {
        let lo = steps.map { min($0.midi, $0.glideTo ?? $0.midi) }.min() ?? 55
        let hi = steps.map { max($0.midi, $0.glideTo ?? $0.midi) }.max() ?? 65
        let pad = max(3, (8 - (hi - lo)) / 2 + 2)
        return (lo - pad)...(hi + pad)
    }

    var body: some View {
        Canvas { ctx, size in
            let yr = yRange
            let labelW: CGFloat = 34
            let plotW = size.width - labelW
            let semis = yr.upperBound - yr.lowerBound
            func x(_ t: Double) -> CGFloat { labelW + CGFloat(t / total) * plotW }
            func y(_ m: Double) -> CGFloat { size.height * CGFloat(1 - (m - yr.lowerBound) / semis) }
            let rowH = size.height / CGFloat(semis)

            // Semitone grid; label natural notes.
            for m in Int(yr.lowerBound.rounded(.up))...Int(yr.upperBound) {
                let yy = y(Double(m))
                var line = Path(); line.move(to: CGPoint(x: labelW, y: yy)); line.addLine(to: CGPoint(x: size.width, y: yy))
                ctx.stroke(line, with: .color(Pitch.isBlackKey(m) ? Color.white.opacity(0.03) : Color.white.opacity(0.07)), lineWidth: 1)
                if !Pitch.isBlackKey(m), rowH > 9 || m % 12 == 0 {
                    ctx.draw(Text(notes: Pitch.name(m), size: 9, weight: .bold).foregroundColor(.vfTextFaint),
                             at: CGPoint(x: labelW / 2, y: yy))
                }
            }

            // Targets.
            var start = 0.0
            let barH = min(max(rowH * 0.9, 10), 18)
            let activeIndex = playhead.flatMap { Scoring.target(at: $0, steps: steps)?.index }
            for (i, s) in steps.enumerated() {
                var p = Path()
                p.move(to: CGPoint(x: x(start) + barH / 2, y: y(s.midi)))
                p.addLine(to: CGPoint(x: x(start + s.duration) - barH / 2, y: y(s.glideTo ?? s.midi)))
                let active = i == activeIndex
                ctx.stroke(p, with: .color(Color.vfBlue.opacity(active ? 0.75 : 0.35)),
                           style: StrokeStyle(lineWidth: barH, lineCap: .round))
                start += s.duration
            }

            // Sung pitch.
            var path = Path()
            var penDown = false
            var lastPoint: CGPoint?
            for f in frames {
                guard let m = f.midi, f.t <= total else { penDown = false; continue }
                let pt = CGPoint(x: x(f.t), y: y(min(max(m, yr.lowerBound - 1), yr.upperBound + 1)))
                if penDown { path.addLine(to: pt) } else { path.move(to: pt); penDown = true }
                lastPoint = pt
            }
            ctx.stroke(path, with: .color(.vfGold), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            if let lp = lastPoint {
                ctx.fill(Path(ellipseIn: CGRect(x: lp.x - 7, y: lp.y - 7, width: 14, height: 14)), with: .color(.white))
            }

            if let t = playhead, t >= 0, t <= total {
                var ph = Path(); ph.move(to: CGPoint(x: x(t), y: 0)); ph.addLine(to: CGPoint(x: x(t), y: size.height))
                ctx.stroke(ph, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
            }
        }
        .frame(height: height)
        .background(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(Color.vfCard))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous))
    }
}

/// Cents needle from -100 (a semitone flat) to +100 (a semitone sharp).
/// The blue zone is the full-credit window, so "in the zone" means full points.
struct CentsMeter: View {
    let cents: Double?
    var onTarget: Double = 20
    var span = 100.0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                Capsule().fill(Color.vfCardRaised).frame(height: 10)
                Capsule().fill(Color.vfBlue.opacity(0.35)).frame(width: w * onTarget / span, height: 10)
                Rectangle().fill(Color.vfBlueLight).frame(width: 2, height: 22)
                if let c = cents {
                    let a = abs(c)
                    Circle().fill(a <= onTarget ? Color.vfBlue : (a < 50 ? Color.vfGold : Color.vfOrange))
                        .frame(width: 22, height: 22)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                        .offset(x: CGFloat(max(-span, min(span, c)) / span) * (w / 2 - 11))
                        .animation(.spring(response: 0.12, dampingFraction: 0.9), value: c)
                }
            }
            .frame(maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                HStack {
                    Text("flat"); Spacer(); Text("sharp")
                }
                .font(.vf(10, .bold)).foregroundStyle(Color.vfTextFaint)
                .offset(y: 12)
            }
        }
        .frame(height: 26)
    }
}
