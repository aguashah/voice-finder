import SwiftUI
import VoiceCore

/// Live pitch test screen: note, Hz, cents and a scrolling trace.
struct TunerView: View {
    private let engine = PitchEngine.shared
    @State private var trace: [Double?] = []
    @State private var timer = Timer.publish(every: 1.0 / 30, on: .main, in: .common).autoconnect()

    var body: some View {
        let p = engine.pitch
        VStack(spacing: 24) {
            Spacer()
            VStack(spacing: 4) {
                Text(p?.noteName ?? "–").font(.system(size: 110, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white).contentTransition(.numericText()).monospacedDigit()
                    .animation(.spring(response: 0.2), value: p?.nearestMidi)
                Text(p.map { String(format: "%.1f Hz", $0.frequency) } ?? "Sing or hum a note")
                    .font(.vf(20, .bold)).foregroundStyle(Color.vfTextDim).monospacedDigit()
            }
            VStack(spacing: 8) {
                CentsMeter(cents: p?.cents)
                HStack {
                    Text("♭ flat").font(.vf(12, .bold)).foregroundStyle(Color.vfTextFaint)
                    Spacer()
                    Text(p.map { centsLabel($0.cents) } ?? " ").font(.vf(16, .heavy))
                        .foregroundStyle(p.map { abs($0.cents) < 15 } ?? false ? Color.vfBlue : Color.vfGold)
                    Spacer()
                    Text("sharp ♯").font(.vf(12, .bold)).foregroundStyle(Color.vfTextFaint)
                }
            }
            .padding(.horizontal, 30)

            traceView.frame(height: 160).padding(.horizontal, Metrics.gutter)
            if let err = engine.lastError {
                Text(err).font(.vf(14, .semibold)).foregroundStyle(Color.vfOrange)
            }
            Spacer()
        }
        .screenBackground()
        .navigationTitle("Tuner")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { engine.start() }
        .onDisappear { engine.stop() }
        .onReceive(timer) { _ in
            trace.append(engine.pitch?.midi)
            if trace.count > 150 { trace.removeFirst(trace.count - 150) }
        }
    }

    private func centsLabel(_ c: Double) -> String {
        let v = Int(c.rounded())
        return abs(v) < 5 ? "In tune" : (v > 0 ? "+\(v)¢" : "\(v)¢")
    }

    private var traceView: some View {
        Canvas { ctx, size in
            let voiced = trace.compactMap { $0 }
            guard let center = voiced.last else { return }
            let span = 12.0
            func y(_ m: Double) -> CGFloat { size.height * CGFloat(0.5 - (m - center) / span) }
            var path = Path(); var down = false
            for (i, m) in trace.enumerated() {
                let x = size.width * CGFloat(i) / 150
                guard let m else { down = false; continue }
                let pt = CGPoint(x: x, y: y(m))
                if down { path.addLine(to: pt) } else { path.move(to: pt); down = true }
            }
            ctx.stroke(path, with: .color(.vfBlue), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        }
        .background(RoundedRectangle(cornerRadius: Metrics.corner).fill(Color.vfCard))
    }
}
