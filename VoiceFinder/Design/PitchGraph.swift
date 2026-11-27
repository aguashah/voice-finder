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
                let active = i == activeIndex
                let x0 = x(start) + barH / 2, x1 = x(start + s.duration) - barH / 2
                var p = Path()
                p.move(to: CGPoint(x: x0, y: y(s.midi)))
                p.addLine(to: CGPoint(x: x1, y: y(s.glideTo ?? s.midi)))
                // Soft = thin bar, loud = fat bar.
                let w: CGFloat = s.style == .soft ? barH * 0.45 : (s.style == .loud ? barH * 1.45 : barH)
                ctx.stroke(p, with: .color(Color.vfBlue.opacity(active ? 0.75 : 0.35)),
                           style: StrokeStyle(lineWidth: w, lineCap: .round))
                if s.style == .vibrato {
                    // A wavy guide on top of the bar.
                    var wave = Path()
                    let amp = min(rowH * 0.45, 7), yy = y(s.midi)
                    var px = x0
                    wave.move(to: CGPoint(x: px, y: yy))
                    while px <= x1 {
                        wave.addLine(to: CGPoint(x: px, y: yy + amp * sin((px - x0) / 7)))
                        px += 2
                    }
                    ctx.stroke(wave, with: .color(.white.opacity(active ? 0.9 : 0.45)), lineWidth: 2)
                }
                if let st = s.style, st != .vibrato {
                    ctx.draw(Text(st == .soft ? "soft" : "LOUD").font(.vf(st == .soft ? 10 : 12, .heavy))
                                .foregroundColor(.white.opacity(active ? 0.95 : 0.5)),
                             at: CGPoint(x: (x0 + x1) / 2, y: y(s.midi) - barH - 4))
                }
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

/// Live loudness bar for dynamics exercises: where you are between quiet and loud.
struct LevelMeter: View {
    let db: Float
    let want: StepStyle?

    var body: some View {
        // Typical voice at arm's length: about -50 (very soft) to -15 dBFS (loud).
        let f = CGFloat(min(1, max(0, (db + 50) / 35)))
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.vfCardRaised)
                    Capsule().fill(LinearGradient(colors: [.vfBlueLight, .vfBlue, .vfGold], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(10, geo.size.width * f))
                        .animation(.easeOut(duration: 0.08), value: f)
                }
            }
            .frame(height: 12)
            HStack {
                Text("soft").foregroundStyle(want == .soft ? Color.white : Color.vfTextFaint)
                Spacer()
                Text("LOUD").foregroundStyle(want == .loud ? Color.white : Color.vfTextFaint)
            }
            .font(.vf(10, .heavy))
        }
    }
}
