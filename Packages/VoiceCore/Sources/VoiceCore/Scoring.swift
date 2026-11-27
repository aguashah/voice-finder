import Foundation

public struct PitchFrame: Equatable, Sendable {
    public let t: Double
    public let midi: Double?
    /// Input level in dBFS, for dynamics exercises.
    public let db: Float?
    public init(t: Double, midi: Double?, db: Float? = nil) { self.t = t; self.midi = midi; self.db = db }
}

public struct ExerciseScore: Equatable, Sendable {
    public let accuracy: Int
    public let stability: Int?
    public let overall: Int
    /// Average signed offset in cents (+ = sharp), over voiced frames.
    public let meanCents: Double?
    public let voicedRatio: Double
    /// Most of the singing was an octave away from the reference (still counted).
    public var octaveShift: Int = 0
    /// Vibrato quality 0–100 (vibrato exercises).
    public var vibrato: Int?
    /// Wobbles per second and width (± cents) measured in the vibrato parts.
    public var vibratoRate: Double?
    public var vibratoWidth: Double?
    /// Loud minus soft, in dB (dynamics exercises).
    public var contrastDB: Double?
    public var dynamics: Int?
}

/// Vibrato and loudness analysis on recorded frames.
public enum VocalExpression {
    /// Natural vibrato is roughly 4–8 wobbles a second and ±15–100 cents wide.
    public static let goodRate = 4.0...8.0
    public static let goodWidth = 12.0...110.0

    /// Rate (Hz) and width (± cents) of the wobble around the local average.
    public static func vibrato(_ frames: [PitchFrame]) -> (rate: Double, width: Double)? {
        let v = frames.compactMap { f in f.midi.map { (f.t, $0) } }
        guard v.count >= 12, let t0 = v.first?.0, let t1 = v.last?.0, t1 - t0 > 0.6 else { return nil }
        // Remove slow drift with a ~0.35 s moving average, leaving the wobble.
        let half = 0.175
        var resid: [Double] = []
        for (t, m) in v {
            let w = v.filter { abs($0.0 - t) <= half }.map(\.1)
            resid.append((m - w.reduce(0, +) / Double(w.count)) * 100)
        }
        let rms = sqrt(resid.map { $0 * $0 }.reduce(0, +) / Double(resid.count))
        let width = rms * 2.0.squareRoot()
        // Count direction changes with a little hysteresis so jitter doesn't count.
        let hyst = max(4, width * 0.3)
        var sign = 0, crossings = 0
        for r in resid {
            if r > hyst, sign <= 0 { if sign != 0 { crossings += 1 }; sign = 1 }
            else if r < -hyst, sign >= 0 { if sign != 0 { crossings += 1 }; sign = -1 }
        }
        return (Double(crossings) / 2 / (t1 - t0), width)
    }

    /// 0…1: how close a value is to a good range, falling off linearly to zero at the soft limits.
    static func band(_ x: Double, good: ClosedRange<Double>, zeroBelow: Double, zeroAbove: Double) -> Double {
        if good.contains(x) { return 1 }
        if x < good.lowerBound { return max(0, (x - zeroBelow) / (good.lowerBound - zeroBelow)) }
        return max(0, (zeroAbove - x) / (zeroAbove - good.upperBound))
    }

    public static func vibratoScore(rate: Double, width: Double) -> Double {
        band(rate, good: goodRate, zeroBelow: 2, zeroAbove: 11) * band(width, good: goodWidth, zeroBelow: 4, zeroAbove: 200)
    }

    /// Full points for ≥ 10 dB between loud and soft, none below 3 dB.
    public static func dynamicsScore(contrastDB c: Double) -> Double { min(1, max(0, (c - 3) / 7)) }
}

public enum Scoring {
    /// Target (MIDI) at time t from the start of the exercise.
    public static func target(at t: Double, steps: [ExerciseStep]) -> (midi: Double, index: Int, local: Double)? {
        var start = 0.0
        for (i, s) in steps.enumerated() {
            if t >= start, t < start + s.duration { return (s.target(at: t - start), i, t - start) }
            start += s.duration
        }
        return nil
    }

    /// Longest delay we forgive between "Sing!" and the first sound.
    public static let maxOnset = 1.5

    /// Full credit within `full` cents, falling linearly to 0 at `zero` cents.
    public static func credit(cents: Double, tolerance t: Tolerance = .standard) -> Double {
        let a = abs(cents)
        if a <= t.full { return 1 }
        return max(0, 1 - (a - t.full) / (t.zero - t.full))
    }

    /// Time of the first voiced frame, if it came within `maxOnset`. Scoring starts from there,
    /// so a slow start doesn't count against you.
    public static func onset(_ frames: [PitchFrame]) -> Double {
        guard let first = frames.first(where: { $0.midi != nil }) else { return 0 }
        return first.t <= maxOnset ? first.t : 0
    }

    public static func score(frames: [PitchFrame], steps: [ExerciseStep], kind: ExerciseKind,
                             tolerance tol: Tolerance = .standard) -> ExerciseScore {
        let start = onset(frames)
        let shifted = frames.map { PitchFrame(t: $0.t - start, midi: $0.midi, db: $0.db) }

        // "Any note": the target is whatever steady note you chose (your own median).
        var steps = steps
        if kind == .freeNote {
            let total = steps.reduce(0) { $0 + $1.duration }
            let sung = shifted.filter { $0.t >= 0.25 && $0.t < total }.compactMap(\.midi).sorted()
            if !sung.isEmpty { steps = [ExerciseStep(sung[sung.count / 2], total)] }
        }

        var credits: [Double] = []
        var cents: [Double] = []
        var voiced = 0, octaveFrames = 0, octaveSign = 0
        for f in shifted {
            guard let (target, i, local) = target(at: f.t, steps: steps) else { continue }
            let settle = min(0.25, steps[i].duration * 0.3)
            let isGlide = steps[i].glideTo != nil
            if local < settle, !isGlide { continue }
            guard var m = f.midi else { credits.append(0); continue }
            voiced += 1
            // In vibrato parts the note is meant to wobble: judge the centre of the wobble, not each frame.
            if steps[i].style == .vibrato {
                let near = shifted.filter { abs($0.t - f.t) <= 0.18 }.compactMap(\.midi)
                if !near.isEmpty { m = near.reduce(0, +) / Double(near.count) }
            }
            var d = m - target
            var factor = 1.0
            // An octave (or two) away still counts: very common when echoing a tone.
            if abs(d) >= 9 {
                let folded = d - 12 * (d / 12).rounded()
                if abs(folded) < abs(d) {
                    octaveFrames += 1; octaveSign += d > 0 ? 1 : -1
                    d = folded; factor = tol.octaveFactor
                }
            }
            let c = d * 100
            cents.append(c)
            // Glides are scored more leniently: following the shape matters more than exactness.
            credits.append(credit(cents: isGlide ? c * 0.6 : c, tolerance: tol) * factor)
        }
        guard !credits.isEmpty else {
            return ExerciseScore(accuracy: 0, stability: nil, overall: 0, meanCents: nil, voicedRatio: 0)
        }
        let accuracy = Int((credits.reduce(0, +) / Double(credits.count) * 100).rounded())
        let meanCents = cents.isEmpty ? nil : cents.reduce(0, +) / Double(cents.count)

        var stability: Int?
        if kind == .holdNote || kind == .freeNote || (kind == .rangeEdge && steps.count == 1), cents.count >= 5 {
            let mean = meanCents ?? 0
            let sd = sqrt(cents.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(cents.count))
            let slack = tol == .gentle ? 15.0 : 5.0
            stability = Int(min(100, max(0, 100 - (sd - slack) * (tol == .gentle ? 1.5 : 2.5))).rounded())
        }
        var overall = stability.map { Int((Double(accuracy) * 0.6 + Double($0) * 0.4).rounded()) } ?? accuracy
        // Any note: just keep a sound going, so voicing counts as much as steadiness.
        if kind == .freeNote, let st = stability {
            let ratio = Double(voiced) / Double(credits.count)
            overall = Int((min(1, ratio / 0.85) * 60 + Double(st) * 0.4).rounded())
        }
        var s = ExerciseScore(accuracy: accuracy, stability: stability, overall: overall,
                              meanCents: meanCents, voicedRatio: Double(voiced) / Double(credits.count))
        if voiced > 0, Double(octaveFrames) / Double(voiced) > 0.5 { s.octaveShift = octaveSign > 0 ? 1 : -1 }

        // Frames grouped by step (after the settle time).
        func framesIn(_ style: StepStyle) -> [PitchFrame] {
            var start = 0.0, out: [PitchFrame] = []
            for st in steps {
                if st.style == style {
                    let a = start + min(0.25, st.duration * 0.3), b = start + st.duration
                    out += shifted.filter { $0.t >= a && $0.t < b }
                }
                start += st.duration
            }
            return out
        }

        if kind == .vibrato {
            let vf = framesIn(.vibrato)
            let voicedShare = vf.isEmpty ? 0 : Double(vf.filter { $0.midi != nil }.count) / Double(vf.count)
            var q = 0.0
            if let (rate, width) = VocalExpression.vibrato(vf) {
                s.vibratoRate = rate; s.vibratoWidth = width
                q = VocalExpression.vibratoScore(rate: rate, width: width) * min(1, voicedShare / 0.8)
            }
            s.vibrato = Int((q * 100).rounded())
            s = ExerciseScore(accuracy: s.accuracy, stability: nil,
                              overall: Int((Double(s.accuracy) * 0.4 + q * 60).rounded()),
                              meanCents: s.meanCents, voicedRatio: s.voicedRatio, octaveShift: s.octaveShift,
                              vibrato: s.vibrato, vibratoRate: s.vibratoRate, vibratoWidth: s.vibratoWidth)
        }

        if kind == .dynamics {
            func median(_ x: [Float]) -> Double? {
                guard !x.isEmpty else { return nil }
                let s = x.sorted(); return Double(s[s.count / 2])
            }
            // Level of the voiced frames only, so silence doesn't count as "soft".
            let soft = median(framesIn(.soft).filter { $0.midi != nil }.compactMap(\.db))
            let loud = median(framesIn(.loud).filter { $0.midi != nil }.compactMap(\.db))
            var q = 0.0
            if let soft, let loud {
                let c = loud - soft
                s.contrastDB = c
                q = VocalExpression.dynamicsScore(contrastDB: c)
            }
            s.dynamics = Int((q * 100).rounded())
            s = ExerciseScore(accuracy: s.accuracy, stability: nil,
                              overall: Int((Double(s.accuracy) * 0.5 + q * 50).rounded()),
                              meanCents: s.meanCents, voicedRatio: s.voicedRatio, octaveShift: s.octaveShift,
                              contrastDB: s.contrastDB, dynamics: s.dynamics)
        }
        return s
    }

    /// XP for a finished lesson: base + accuracy bonus + small perfect bonus.
    public static func xp(forLessonScore s: Int, passed: Bool) -> Int {
        guard passed else { return 2 }
        return Curriculum.xpPerLesson + s / 10 + (s >= 95 ? 5 : 0)
    }
}

/// Daily streak rules: practising on consecutive calendar days grows it, a missed day resets it.
public enum Streak {
    public static func updated(streak: Int, lastDay: Date?, now: Date, calendar: Calendar = .current) -> Int {
        guard let last = lastDay else { return 1 }
        let a = calendar.startOfDay(for: last), b = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: a, to: b).day ?? 0
        switch days {
        case ..<1: return max(streak, 1)
        case 1: return streak + 1
        default: return 1
        }
    }

    /// Streak as shown today: still alive if the last practice was today or yesterday.
    public static func current(streak: Int, lastDay: Date?, now: Date, calendar: Calendar = .current) -> Int {
        guard let last = lastDay else { return 0 }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: last),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        return days <= 1 ? streak : 0
    }
}
