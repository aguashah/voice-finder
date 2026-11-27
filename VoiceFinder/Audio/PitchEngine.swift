import AVFoundation
import Observation
import VoiceCore

/// Owns the audio engine: mic in → YIN → smoother, plus a reference-tone synth out.
/// UI reads `pitch` (main actor). Analysis runs on its own serial queue.
@Observable
@MainActor
final class PitchEngine {
    static let shared = PitchEngine()

    private(set) var pitch: SmoothedPitch?
    private(set) var levelDB: Float = -90
    private(set) var isRunning = false
    private(set) var isPlayingReference = false
    private(set) var lastError: String?

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let tone = ToneGenerator()
    @ObservationIgnored private let pipeline = AnalysisPipeline()
    @ObservationIgnored private var sourceNode: AVAudioSourceNode?
    @ObservationIgnored private var sinkNode: AVAudioSinkNode?
    @ObservationIgnored private var users = 0
    @ObservationIgnored private var playbackID = 0

    private init() {}

    /// Ref-counted start: each screen that listens calls start/stop in pairs.
    func start() {
        users += 1
        if users == 1 { HomeMusic.hold() } // the music makes way for the mic
        guard !isRunning else { return }
        #if DEBUG
        // -fakeVoice: screenshot mode, no real audio (the simulator's mic bridge can hang).
        if DebugArgs.has("-fakeVoice") { isRunning = true; return }
        #endif
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
            // Small IO buffers: the mic reaches the detector every ~5 ms instead of in ~100 ms chunks.
            try session.setPreferredIOBufferDuration(0.005)
            try session.setActive(true)

            let input = engine.inputNode
            let inFormat = input.outputFormat(forBus: 0)
            guard inFormat.sampleRate > 0, inFormat.channelCount > 0 else {
                throw NSError(domain: "VoiceFinder", code: 1, userInfo: [NSLocalizedDescriptionKey: "No microphone input available."])
            }
            pipeline.configure(sampleRate: inFormat.sampleRate) { [weak self] p, db in
                Task { @MainActor in self?.receive(p, db) }
            }
            // A sink node gets audio at the hardware buffer size; an input tap batches ~100 ms on iOS.
            if let old = sinkNode { engine.disconnectNodeInput(old); engine.detach(old) }
            let sink = AVAudioSinkNode(receiverBlock: Self.makeSink(pipeline))
            engine.attach(sink)
            engine.connect(input, to: sink, format: inFormat)
            sinkNode = sink

            if sourceNode == nil {
                let outRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
                let sr = outRate > 0 ? outRate : 48_000
                tone.sampleRate = sr
                let node = AVAudioSourceNode(renderBlock: Self.makeRender(tone))
                engine.attach(node)
                engine.connect(node, to: engine.mainMixerNode,
                               format: AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1))
                sourceNode = node
            }
            engine.prepare()
            try engine.start()
            isRunning = true
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            users = max(0, users - 1)
            if users == 0 { HomeMusic.release() }
        }
    }

    func stop() {
        let wasUsed = users > 0
        users = max(0, users - 1)
        if wasUsed, users == 0 { HomeMusic.release() }
        guard users == 0, isRunning else { return }
        #if DEBUG
        if DebugArgs.has("-fakeVoice") { isRunning = false; return }
        #endif
        tone.silence()
        engine.stop()
        isRunning = false
        pitch = nil
        levelDB = -90
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func receive(_ p: SmoothedPitch?, _ db: Float) {
        pitch = isPlayingReference ? nil : p
        levelDB = db
    }

    // MARK: Reference tones

    /// Plays the exercise target. The mic is ignored meanwhile so the speaker isn't scored.
    /// `onTick` gets the elapsed time for a playhead.
    func playReference(_ steps: [ExerciseStep], onTick: ((Double) -> Void)? = nil) async {
        playbackID += 1
        let myID = playbackID
        isPlayingReference = true
        pipeline.muted = true
        let begin = Date()
        var stepStart = 0.0
        for s in steps {
            guard myID == playbackID else { return }
            tone.play(midi: s.midi)
            if let g = s.glideTo { tone.glide(to: g, over: s.duration) }
            let end = stepStart + s.duration
            // Short gap between repeated notes so they sound separate.
            while Date().timeIntervalSince(begin) < end - 0.05 {
                onTick?(Date().timeIntervalSince(begin))
                try? await Task.sleep(for: .milliseconds(16))
                guard myID == playbackID else { return }
            }
            if s.glideTo == nil { tone.release() }
            try? await Task.sleep(for: .milliseconds(50))
            stepStart = end
        }
        tone.release()
        onTick?(stepStart)
        try? await Task.sleep(for: .milliseconds(250)) // let the room go quiet
        guard myID == playbackID else { return }
        pipeline.muted = false
        isPlayingReference = false
    }

    func playNote(_ midi: Int, seconds: Double = 1.2) async {
        await playReference([ExerciseStep(Double(midi), seconds)])
    }

    func cancelReference() {
        playbackID += 1
        tone.silence()
        pipeline.muted = false
        isPlayingReference = false
    }

    // Built outside the main actor: these run on real-time audio threads.
    nonisolated private static func makeSink(_ p: AnalysisPipeline) -> AVAudioSinkNodeReceiverBlock {
        { _, frameCount, abl in
            p.ingest(abl, frames: Int(frameCount))
            return noErr
        }
    }

    nonisolated private static func makeRender(_ t: ToneGenerator) -> AVAudioSourceNodeRenderBlock {
        { _, _, frameCount, abl in t.render(frameCount: frameCount, into: abl) }
    }
}

/// Collects mic samples into a sliding window and runs YIN every hop on a background queue.
final class AnalysisPipeline: @unchecked Sendable {
    private let queue = DispatchQueue(label: "voicefinder.pitch", qos: .userInteractive)
    private var detector: YINDetector?
    // Runs at ~94 frames/s (hop 512 @ 48 kHz); the smoother's defaults are tuned for that rate.
    private let smoother = PitchSmoother()
    private var window: [Float] = []
    private var sinceLast = 0
    private let windowSize = 2048
    private let hop = 512
    private var onResult: (@Sendable (SmoothedPitch?, Float) -> Void)?
    var muted = false

    func configure(sampleRate: Double, onResult: @escaping @Sendable (SmoothedPitch?, Float) -> Void) {
        queue.sync {
            // Keep the window ~43 ms regardless of rate.
            let size = sampleRate > 60_000 ? 4096 : windowSize
            detector = YINDetector(sampleRate: sampleRate, windowSize: size)
            window.removeAll(keepingCapacity: true)
            smoother.reset()
            self.onResult = onResult
        }
    }

    func ingest(_ abl: UnsafePointer<AudioBufferList>, frames: Int) {
        let list = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: abl))
        guard let first = list.first, let data = first.mData, frames > 0 else { return }
        let ptr = data.assumingMemoryBound(to: Float.self)
        let stride = max(1, Int(first.mNumberChannels)) // interleaved input: take channel 0
        let samples = (0..<frames).map { ptr[$0 * stride] }
        queue.async { [self] in process(samples) }
    }

    private func process(_ samples: [Float]) {
        guard let detector else { return }
        window.append(contentsOf: samples)
        sinceLast += samples.count
        let size = detector.windowSize
        if window.count > size * 2 { window.removeFirst(window.count - size * 2) }
        guard window.count >= size, sinceLast >= hop else { return }
        sinceLast = 0 // if a big chunk arrived, analyse only the newest window: freshness beats completeness

        if muted {
            smoother.reset()
            onResult?(nil, -90)
            return
        }
        let frame = Array(window.suffix(size))
        let estimate = detector.detect(frame)
        var rms: Float = 0
        for s in frame { rms += s * s }
        let db = 10 * log10(max(rms / Float(size), 1e-12))
        onResult?(smoother.process(estimate), db)
    }
}

/// Soft sine-ish synth with click-free envelopes and glides.
final class ToneGenerator: @unchecked Sendable {
    var sampleRate: Double = 48_000
    private var phase: Double = 0
    private var freq: Double = 220
    private var glideRatio: Double = 1
    private var glideRemaining = 0
    private var amp: Float = 0
    private var targetAmp: Float = 0
    private let level: Float = 0.32

    func play(midi: Double) {
        let f = Pitch.hz(fromMidi: midi)
        if amp < 0.01 { freq = f; phase = 0 } else { glide(to: midi, over: 0.03) }
        glideRemaining = 0
        targetAmp = level
    }

    func glide(to midi: Double, over seconds: Double) {
        let target = Pitch.hz(fromMidi: midi)
        let n = max(1, Int(seconds * sampleRate))
        glideRatio = pow(target / freq, 1 / Double(n))
        glideRemaining = n
        targetAmp = level
    }

    func release() { targetAmp = 0 }
    func silence() { targetAmp = 0; glideRemaining = 0 }

    func render(frameCount: AVAudioFrameCount, into abl: UnsafeMutablePointer<AudioBufferList>) -> OSStatus {
        let buffers = UnsafeMutableAudioBufferListPointer(abl)
        let step = 2 * Double.pi / sampleRate
        for frame in 0..<Int(frameCount) {
            amp += (targetAmp - amp) * 0.0025
            if glideRemaining > 0 { freq *= glideRatio; glideRemaining -= 1 }
            phase += step * freq
            if phase > 2 * .pi { phase -= 2 * .pi }
            let s = Float(sin(phase) + 0.28 * sin(2 * phase) + 0.1 * sin(3 * phase)) * amp * 0.7
            for b in buffers {
                b.mData?.assumingMemoryBound(to: Float.self)[frame] = s
            }
        }
        return noErr
    }
}
