import SwiftUI
import VoiceCore

/// Listen → sing → score for one exercise.
struct ExerciseView: View {
    let exercise: Exercise
    let number: Int
    let of: Int
    let onDone: (Int) -> Void

    @State private var phase: Phase = .ready
    @State private var frames: [PitchFrame] = []
    @State private var playhead: Double?
    @State private var score: ExerciseScore?
    @State private var countdown = 0
    @State private var runID = 0
    private let engine = PitchEngine.shared

    enum Phase: Equatable { case ready, listening, countIn, singing, result }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Pill(text: exercise.kind.displayName, icon: exercise.kind.symbol)
                Spacer()
                Text("\(number)/\(of)").font(.vf(14, .heavy)).foregroundStyle(Color.vfTextFaint)
            }
            Text(notes: exercise.title, size: 30).foregroundStyle(.white)
            Text(exercise.instruction).font(.vf(16, .semibold)).foregroundStyle(Color.vfTextDim)

            PitchGraph(steps: exercise.steps, frames: frames, playhead: playhead, height: 300)
                .overlay(alignment: .topTrailing) { phaseBadge.padding(12) }

            liveReadout.opacity(phase == .result ? 0 : 1)

            Spacer(minLength: 0)
            controls
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 12)
        .onAppear { if phase == .ready { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { run() } } }
        .onDisappear { runID += 1 }
    }

    @ViewBuilder private var phaseBadge: some View {
        switch phase {
        case .ready: EmptyView()
        case .listening: Pill(text: "Listen", icon: "speaker.wave.2.fill", color: .vfBlueLight)
        case .countIn: Pill(text: "Get ready \(countdown)", icon: "timer", color: .vfGold)
        case .singing: Pill(text: "Sing!", icon: "mic.fill", color: .vfGold)
        case .result: EmptyView()
        }
    }

    private var liveReadout: some View {
        HStack(alignment: .center, spacing: 16) {
            let p = phase == .singing ? engine.pitch : nil
            VStack(alignment: .leading, spacing: 0) {
                Text(notes: p?.noteName ?? "–", size: 40).foregroundStyle(.white).monospacedDigit()
                    .contentTransition(.numericText())
                Text(centsText(p)).font(.vf(14, .bold)).foregroundStyle(Color.vfTextDim).monospacedDigit()
            }
            .frame(width: 110, alignment: .leading)
            VStack(alignment: .leading, spacing: 20) {
                CentsMeter(cents: centsFromTarget(p), onTarget: exercise.tolerance.full)
                if exercise.kind == .dynamics {
                    LevelMeter(db: phase == .singing ? engine.levelDB : -90, want: currentStyle)
                } else if exercise.kind == .vibrato {
                    Text(vibratoText).font(.vf(12, .heavy)).foregroundStyle(Color.vfTextDim).monospacedDigit()
                }
            }
        }
        .frame(height: exercise.kind == .dynamics || exercise.kind == .vibrato ? 92 : 70)
    }

    @ViewBuilder private var controls: some View {
        switch phase {
        case .result:
            if let score {
                ScoreBanner(score: score)
                HStack(spacing: 12) {
                    Button { run() } label: { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.chunky(.secondary, fullWidth: false))
                    Button("Continue") { onDone(score.overall) }
                        .buttonStyle(.chunky(score.overall >= 70 ? .primary : .gold))
                }
            }
        case .ready, .listening, .countIn, .singing:
            Button {
                runID += 1
                engine.cancelReference()
                run()
            } label: { Label("Hear it again", systemImage: "speaker.wave.2.fill") }
                .buttonStyle(.chunky(.secondary))
                .disabled(phase == .ready)
        }
    }

    private var currentStyle: StepStyle? {
        guard let t = playhead, let i = Scoring.target(at: t, steps: exercise.steps)?.index else { return nil }
        return exercise.steps[i].style
    }

    /// Live wobble readout from the last second of singing.
    private var vibratoText: String {
        guard phase == .singing else { return " " }
        guard currentStyle == .vibrato else { return "Straight for now" }
        let recent = frames.filter { $0.t > (frames.last?.t ?? 0) - 1.2 }
        guard let v = VocalExpression.vibrato(recent) else { return "Let it wobble…" }
        let ok = VocalExpression.vibratoScore(rate: v.rate, width: v.width) > 0.6
        return String(format: "%@ %.1f wobbles/s · ±%.0f¢", ok ? "✓" : "~", v.rate, v.width)
    }

    private func centsFromTarget(_ p: SmoothedPitch?) -> Double? {
        guard let p, let t = playhead, let target = Scoring.target(at: t, steps: exercise.steps) else { return nil }
        var d = p.midi - target.midi
        if abs(d) >= 9 { d -= 12 * (d / 12).rounded() } // an octave away still counts
        return d * 100
    }

    private func centsText(_ p: SmoothedPitch?) -> String {
        guard let c = centsFromTarget(p) else { return p.map { "\(Int($0.frequency.rounded())) Hz" } ?? " " }
        let v = Int(c.rounded())
        if Double(abs(v)) <= exercise.tolerance.full { return "On target" }
        return v > 0 ? "\(v)¢ sharp" : "\(-v)¢ flat"
    }

    private func run() {
        runID += 1
        let id = runID
        frames = []; score = nil; playhead = 0
        Task { @MainActor in
            phase = .listening
            await engine.playReference(exercise.steps) { t in if id == runID { playhead = t } }
            guard id == runID else { return }

            phase = .countIn
            playhead = nil
            for n in stride(from: 3, through: 1, by: -1) {
                countdown = n
                Haptics.tick()
                try? await Task.sleep(for: .milliseconds(450))
                guard id == runID else { return }
            }

            phase = .singing
            // The clock starts when you do (up to 1.5 s grace), so a slow start isn't scored as a miss.
            var start = Date()
            var waiting = true
            let total = exercise.totalDuration
            while true {
                var t = Date().timeIntervalSince(start)
                var midi = engine.pitch?.midi
                #if DEBUG
                // -fakeVoice: a slightly wobbly singer that follows the target, for screenshots.
                if DebugArgs.has("-fakeVoice"), let target = Scoring.target(at: max(0, t - 0.12), steps: exercise.steps) {
                    let wobble = exercise.steps[target.index].style == .vibrato ? 0.4 * sin(t * 2 * .pi * 5.5) : 0.12 * sin(t * 9)
                    midi = target.midi + wobble + 0.05
                }
                #endif
                if waiting {
                    if midi != nil || t > Scoring.maxOnset {
                        waiting = false
                        start = Date(); t = 0
                    } else {
                        playhead = 0
                        try? await Task.sleep(for: .milliseconds(33))
                        guard id == runID else { return }
                        continue
                    }
                }
                if t > total + 0.15 { break }
                playhead = t
                var db = engine.levelDB
                #if DEBUG
                if DebugArgs.has("-fakeVoice"), let target = Scoring.target(at: t, steps: exercise.steps) {
                    db = exercise.steps[target.index].style == .loud ? -22 : (exercise.steps[target.index].style == .soft ? -36 : -28)
                }
                #endif
                frames.append(PitchFrame(t: t, midi: midi, db: db))
                try? await Task.sleep(for: .milliseconds(16))
                guard id == runID else { return }
            }
            playhead = nil
            let s = Scoring.score(frames: frames, steps: exercise.steps, kind: exercise.kind, tolerance: exercise.tolerance)
            score = s
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { phase = .result }
            if s.overall >= 70 { Haptics.success(); SoundFX.play(.correct) }
            else if s.overall >= 40 { Haptics.warning(); SoundFX.play(.almost) }
            else { Haptics.error(); SoundFX.play(.wrong) }
        }
    }
}

struct ScoreBanner: View {
    let score: ExerciseScore
    @State private var shown = 0

    var body: some View {
        HStack(spacing: 16) {
            Text("\(shown)").font(.vf(48, .heavy)).foregroundStyle(color).contentTransition(.numericText())
                .frame(minWidth: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text(headline).font(.vf(20, .heavy)).foregroundStyle(.white)
                Text(detail).font(.vf(14, .semibold)).foregroundStyle(Color.vfTextDim)
            }
            Spacer()
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(color.opacity(0.14)))
        .onAppear { withAnimation(.easeOut(duration: 0.7)) { shown = score.overall } }
    }

    private var color: Color { score.overall >= 70 ? .vfBlue : (score.overall >= 40 ? .vfGold : .vfRed) }

    private var headline: String {
        switch score.overall {
        case 90...: "Spot on!"
        case 70..<90: "Nice!"
        case 40..<70: "Getting there"
        default: score.voicedRatio < 0.3 ? "Couldn't hear you" : "Try again"
        }
    }

    private var detail: String {
        var parts = ["Accuracy \(score.accuracy)"]
        if let s = score.stability { parts.append("Stability \(s)") }
        if let v = score.vibrato {
            parts.append("Vibrato \(v)")
            if let r = score.vibratoRate, let w = score.vibratoWidth {
                parts.append(String(format: "%.1f/s ±%.0f¢", r, w))
            } else {
                parts.append("no wobble heard")
            }
        }
        if let d = score.dynamics {
            parts.append("Dynamics \(d)")
            if let c = score.contrastDB { parts.append(String(format: "%+.0f dB loud vs soft", c)) }
        }
        if score.octaveShift != 0 {
            parts.append(score.octaveShift < 0 ? "an octave lower, still counts" : "an octave higher, still counts")
        } else if let c = score.meanCents, abs(c) > 20 { parts.append(c > 0 ? "a bit sharp" : "a bit flat") }
        return parts.joined(separator: " · ")
    }
}
