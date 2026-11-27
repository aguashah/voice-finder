import Foundation

public struct SmoothedPitch: Sendable, Equatable {
    public let frequency: Double
    public let midi: Double
    public let confidence: Double
    /// This frame's unsmoothed estimate (semitones). Frame-to-frame jumps in it reveal creaky "vocal fry".
    public var rawMidi: Double? = nil

    public var nearestMidi: Int { Int(midi.rounded()) }
    public var cents: Double { (midi - midi.rounded()) * 100 }
    public var noteName: String { Pitch.name(nearestMidi) }
}

/// Turns raw per-frame estimates into a stable pitch line:
/// - median filter in the semitone domain,
/// - glitches and octave/fifth jumps (typical detector errors) are ignored unless they persist,
/// - short dropouts are bridged; longer silence returns nil.
/// Defaults assume ~94 frames/s (hop 512 @ 48 kHz): a normal jump must last ~43 ms,
/// an octave or fifth jump ~85 ms, before the line follows it.
public final class PitchSmoother {
    public var minConfidence: Double
    public var medianLength: Int
    public var maxDropoutFrames: Int
    public var jumpConfirmFrames: Int
    public var octaveConfirmFrames: Int

    private var history: [Double] = []
    private var dropout = 0
    private var pending: [Double] = []
    private var last: SmoothedPitch?

    public init(minConfidence: Double = 0.55, medianLength: Int = 7, maxDropoutFrames: Int = 12,
                jumpConfirmFrames: Int = 4, octaveConfirmFrames: Int = 8) {
        self.minConfidence = minConfidence
        self.medianLength = medianLength
        self.maxDropoutFrames = maxDropoutFrames
        self.jumpConfirmFrames = jumpConfirmFrames
        self.octaveConfirmFrames = octaveConfirmFrames
    }

    public func reset() {
        history.removeAll(); pending.removeAll(); dropout = 0; last = nil
    }

    public func process(_ estimate: PitchEstimate?) -> SmoothedPitch? {
        guard let e = estimate, e.confidence >= minConfidence else {
            dropout += 1
            if dropout > maxDropoutFrames { reset() }
            return last
        }
        dropout = 0
        let m = Pitch.midi(fromHz: e.frequency)

        if let ref = Self.median(history) {
            let delta = m - ref
            // Octaves (×2, ×4) and fifths (×1.5, ×3) are what pitch detectors get wrong, so make them prove themselves.
            let octaveish = [7.0, 12, 19, 24].contains { abs(abs(delta) - $0) < 1.0 }
            if abs(delta) > 1.5 {
                // A jump: wait until it persists before following it.
                if let p = pending.last, abs(p - m) > 1.0 { pending.removeAll() }
                pending.append(m)
                let needed = octaveish ? octaveConfirmFrames : jumpConfirmFrames
                guard pending.count >= needed else { return last }
                history = pending
                pending.removeAll()
            } else {
                pending.removeAll()
                history.append(m)
            }
        } else {
            history = [m]
        }
        if history.count > medianLength { history.removeFirst(history.count - medianLength) }

        let med = Self.median(history) ?? m
        let out = SmoothedPitch(frequency: Pitch.hz(fromMidi: med), midi: med, confidence: e.confidence, rawMidi: m)
        last = out
        return out
    }

    static func median(_ x: [Double]) -> Double? {
        guard !x.isEmpty else { return nil }
        let s = x.sorted()
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }
}
