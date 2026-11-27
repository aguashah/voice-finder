import SwiftData
import SwiftUI
import VoiceCore

/// Speaking pitch → comfortable note → lowest → highest → "your voice" card.
struct DiscoveryFlowView: View {
    var onFinish: (VoiceResult) -> Void
    var onSkip: (() -> Void)?

    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @State private var step: Step = .intro
    @State private var speakingHz: Double?
    @State private var comfortable: Int?
    @State private var lowest: Int?
    @State private var highest: Int?
    @State private var result: VoiceResult?

    enum Step: Int, CaseIterable { case intro, speaking, comfortable, low, high, result }

    static let sentence = "Every morning I walk to the corner café, order something warm and watch the city slowly wake up."

    var body: some View {
        VStack(spacing: 0) {
            header
            Group {
                switch step {
                case .intro: intro
                case .speaking:
                    CaptureStepView(
                        title: "Speak normally",
                        instruction: "Read this out loud in your everyday voice.",
                        symbol: "text.bubble.fill", seconds: 7,
                        summarize: { frames in
                            guard let hz = VoiceAnalysis.median(frames.map(\.frequency)) else { return nil }
                            return ("Speaking pitch: \(Int(hz.rounded())) Hz · \(Pitch.name(Int(Pitch.midi(fromHz: hz).rounded())))", hz)
                        },
                        onNext: { speakingHz = $0; advance() }
                    ) {
                        Card { Text(Self.sentence).font(.vf(22, .bold)).foregroundStyle(.white).lineSpacing(4) }
                    }
                    .id(Step.speaking)
                case .comfortable:
                    CaptureStepView(
                        title: "Your easy note",
                        instruction: "Hum or sing \"mmm\" on any note that feels effortless. Hold it.",
                        symbol: "face.smiling.inverse", seconds: 4,
                        summarize: { frames in
                            guard let m = VoiceAnalysis.median(frames.map(\.midi)) else { return nil }
                            return ("Your easy note: \(Pitch.name(Int(m.rounded())))", m)
                        },
                        onNext: { comfortable = Int($0.rounded()); advance() }
                    ) { EmptyView() }
                    .id(Step.comfortable)
                case .low:
                    CaptureStepView(
                        title: "Go low",
                        instruction: "Start on your easy note and slide down as low as you can. Hold the lowest note you can sing with a clear tone.",
                        symbol: "arrow.down.to.line", seconds: 8,
                        summarize: { frames in
                            let samples = frames.map { VoiceAnalysis.Sample(midi: $0.midi, raw: $0.rawMidi, confidence: $0.confidence) }
                            guard let r = VoiceAnalysis.cleanLowest(samples, window: 8) else { return nil }
                            let note = "Lowest clear note: \(Pitch.name(Int(r.midi.rounded())))"
                            return (r.skippedFry ? note + " (creaky notes below it skipped)" : note, r.midi)
                        },
                        onNext: { lowest = Int($0.rounded()); advance() }
                    ) { tip("Stop when your voice turns creaky or rattly (\"vocal fry\"). That doesn't count as singing.") }
                    .id(Step.low)
                case .high:
                    CaptureStepView(
                        title: "Go high",
                        instruction: "Now slide up from your easy note as high as you can, falsetto or head voice is fine. Hold the top.",
                        symbol: "arrow.up.to.line", seconds: 8,
                        summarize: { frames in
                            guard let m = VoiceAnalysis.sustainedExtreme(frames.map(\.midi), lowest: false, window: 8) else { return nil }
                            return ("Highest held note: \(Pitch.name(Int(m.rounded())))", m)
                        },
                        onNext: { highest = Int($0.rounded()); finish() }
                    ) { tip("Stay light and don't strain. Stop if it hurts.") }
                    .id(Step.high)
                case .result:
                    resultView
                }
            }
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: step)
        .screenBackground()
        .onAppear { PitchEngine.shared.start() }
        .onDisappear { PitchEngine.shared.stop() }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button {
                if step == .intro || step == .result { close() } else { back() }
            } label: {
                Image(systemName: step == .intro || step == .result ? "xmark" : "chevron.left")
                    .font(.vf(20, .heavy)).foregroundStyle(Color.vfTextDim).frame(width: 36, height: 36)
            }
            ChunkyProgressBar(value: Double(step.rawValue) / Double(Step.allCases.count - 1))
        }
        .padding(.horizontal, Metrics.gutter).padding(.vertical, 10)
    }

    private var intro: some View {
        VStack(spacing: 26) {
            Spacer()
            HeroIcon(symbol: "waveform")
            VStack(spacing: 10) {
                Text("Let's find your voice").font(.vf(30, .heavy)).foregroundStyle(.white)
                Text("Four quick steps, about two minutes. Find a quiet spot and hold your phone about 30 cm from your mouth.")
                    .font(.vf(17, .semibold)).foregroundStyle(Color.vfTextDim).multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            VStack(alignment: .leading, spacing: 12) {
                stepRow(1, "Speak a sentence")
                stepRow(2, "Hum your easy note")
                stepRow(3, "Slide to your lowest note")
                stepRow(4, "Slide to your highest note")
            }
            .padding(.horizontal, 40)
            Spacer()
            VStack(spacing: 8) {
                if let micError = PitchEngine.shared.lastError {
                    Text(micError).font(.vf(14, .semibold)).foregroundStyle(Color.vfOrange)
                }
                Button("Let's go") { advance() }.buttonStyle(.chunky)
                if let onSkip {
                    Button("Skip for now", action: onSkip)
                        .font(.vf(15, .bold)).foregroundStyle(Color.vfTextDim).padding(.top, 6)
                }
            }
            .padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
        }
    }

    private func stepRow(_ n: Int, _ text: String) -> some View {
        HStack(spacing: 14) {
            Text("\(n)").font(.vf(16, .heavy)).foregroundStyle(.white)
                .frame(width: 32, height: 32).background(Circle().fill(Color.vfBlue))
            Text(text).font(.vf(17, .bold)).foregroundStyle(.white)
        }
    }

    private func tip(_ text: String) -> some View {
        Label(text, systemImage: "lightbulb.fill")
            .font(.vf(14, .semibold)).foregroundStyle(Color.vfTextDim)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var resultView: some View {
        if let result {
            ScrollView {
                VStack(spacing: 20) {
                    VoiceCardView(result: result, celebrate: true)
                    Text("Your lessons and song picks are now tuned to this range.")
                        .font(.vf(15, .semibold)).foregroundStyle(Color.vfTextDim).multilineTextAlignment(.center)
                }
                .padding(.horizontal, Metrics.gutter).padding(.top, 8)
            }
            .safeAreaInset(edge: .bottom) {
                Button("Continue") { onFinish(result); dismiss() }
                    .buttonStyle(.chunky)
                    .padding(.horizontal, Metrics.gutter).padding(.vertical, 10)
                    .background(Color.vfBackground)
            }
            .overlay { ConfettiView() }
        }
    }

    private func advance() {
        if let next = Step(rawValue: step.rawValue + 1) { step = next }
    }

    private func back() {
        if let prev = Step(rawValue: step.rawValue - 1) { step = prev }
    }

    private func close() {
        if let result { onFinish(result) }
        dismiss()
    }

    private func finish() {
        let lo = lowest ?? 48, hi = highest ?? 67
        let profile = VoiceAnalysis.makeProfile(speakingHz: speakingHz, comfortable: comfortable,
                                                lowest: min(lo, hi - 4), highest: max(hi, lo + 4))
        result = ProgressStore.saveVoice(profile, ctx)
        Haptics.success()
        SoundFX.play(.complete)
        step = .result
    }
}

/// One timed recording step with live pitch, a summary and redo/next.
struct CaptureStepView<Extra: View>: View {
    let title: String
    let instruction: String
    let symbol: String
    let seconds: Double
    /// Returns a summary line and the value to pass on, or nil if there wasn't enough usable voice.
    let summarize: ([SmoothedPitch]) -> (String, Double)?
    let onNext: (Double) -> Void
    @ViewBuilder var extra: Extra

    @State private var phase: Phase = .idle
    @State private var frames: [SmoothedPitch] = []
    @State private var progress: Double = 0
    @State private var summary: (String, Double)?
    private let engine = PitchEngine.shared

    enum Phase { case idle, recording, review }

    var body: some View {
        VStack(spacing: 22) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.vf(30, .heavy)).foregroundStyle(.white)
                Text(instruction).font(.vf(17, .semibold)).foregroundStyle(Color.vfTextDim)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            extra

            Spacer(minLength: 0)
            liveDial
            Spacer(minLength: 0)

            VStack(spacing: 10) {
                switch phase {
                case .idle:
                    Button { record() } label: { Label("Start", systemImage: "mic.fill") }.buttonStyle(.chunky)
                case .recording:
                    Button("Listening…") {}.buttonStyle(.chunky(.secondary)).disabled(true)
                case .review:
                    if let summary {
                        Text(notes: summary.0, size: 19).foregroundStyle(Color.vfBlueLight)
                        HStack(spacing: 12) {
                            Button("Redo") { record() }.buttonStyle(.chunky(.secondary))
                            Button("Next") { Haptics.success(); onNext(summary.1) }.buttonStyle(.chunky)
                        }
                    } else {
                        Text("Didn't catch enough. Try again a bit louder and closer.")
                            .font(.vf(16, .bold)).foregroundStyle(Color.vfOrange).multilineTextAlignment(.center)
                        Button { record() } label: { Label("Try again", systemImage: "arrow.clockwise") }.buttonStyle(.chunky)
                    }
                }
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 8).padding(.bottom, 12)
    }

    private var liveDial: some View {
        let p = engine.pitch
        let level = Double(max(0, min(1, (engine.levelDB + 60) / 50)))
        return ZStack {
            Circle().stroke(Color.vfCardRaised, lineWidth: 14)
            Circle().trim(from: 0, to: phase == .recording ? progress : (phase == .review ? 1 : 0))
                .stroke(Color.vfBlue, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle().fill(Color.vfBlue.opacity(0.10 + 0.25 * level)).padding(26)
                .scaleEffect(0.85 + 0.15 * level)
                .animation(.easeOut(duration: 0.1), value: level)
            VStack(spacing: 2) {
                Image(systemName: symbol).font(.vf(22, .heavy)).foregroundStyle(Color.vfBlueLight)
                Text(notes: p?.noteName ?? "–", size: 64).foregroundStyle(.white)
                    .contentTransition(.numericText()).monospacedDigit()
                Text(p.map { "\(Int($0.frequency.rounded())) Hz" } ?? "sing or speak")
                    .font(.vf(15, .bold)).foregroundStyle(Color.vfTextDim)
            }
        }
        .frame(width: 230, height: 230)
    }

    private func record() {
        frames = []; summary = nil; progress = 0; phase = .recording
        Haptics.tap()
        Task {
            let start = Date()
            while Date().timeIntervalSince(start) < seconds {
                if let p = engine.pitch { frames.append(p) }
                progress = Date().timeIntervalSince(start) / seconds
                try? await Task.sleep(for: .milliseconds(33))
            }
            summary = frames.count >= 15 ? summarize(frames) : nil
            phase = .review
            if summary != nil { Haptics.success() } else { Haptics.warning() }
        }
    }
}
