import Foundation

public struct SmoothedPitch: Sendable, Equatable {
    public let frequency: Double
    public let midi: Double
    public let confidence: Double

    public var nearestMidi: Int { Int(midi.rounded()) }
    public var cents: Double { (midi - midi.rounded()) * 100 }
    public var noteName: String { Pitch.name(nearestMidi) }
}

/// Turns raw per-frame estimates into a stable pitch line:
/// - median filter in the semitone domain,
/// - single-frame glitches and octave jumps are ignored unless they persist,
/// - short dropouts are bridged; longer silence returns nil.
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

    public init(minConfidence: Double = 0.5, medianLength: Int = 5, maxDropoutFrames: Int = 3,
                jumpConfirmFrames: Int = 2, octaveConfirmFrames: Int = 4) {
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
            let octaveish = abs(abs(delta) - 12) < 1.0 || abs(abs(delta) - 24) < 1.0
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
        let out = SmoothedPitch(frequency: Pitch.hz(fromMidi: med), midi: med, confidence: e.confidence)
        last = out
        return out
    }

    static func median(_ x: [Double]) -> Double? {
        guard !x.isEmpty else { return nil }
        let s = x.sorted()
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }
}
