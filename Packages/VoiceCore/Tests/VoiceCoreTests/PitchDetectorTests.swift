import XCTest
@testable import VoiceCore

final class PitchDetectorTests: XCTestCase {
    let sr = 48_000.0

    func sine(_ f: Double, amp: Float = 0.5, count: Int = 2048, phase: Double = 0) -> [Float] {
        (0..<count).map { amp * Float(sin(2 * .pi * f * Double($0) / sr + phase)) }
    }

    /// Voice-like signal: harmonics with decaying amplitude.
    func harmonic(_ f: Double, amps: [Float], count: Int = 2048) -> [Float] {
        (0..<count).map { i in
            amps.enumerated().reduce(Float(0)) { acc, h in
                acc + h.element * Float(sin(2 * .pi * f * Double(h.offset + 1) * Double(i) / sr))
            }
        }
    }

    func cents(_ a: Double, _ b: Double) -> Double { abs(1200 * log2(a / b)) }

    func testPureSinesAcrossVocalRange() throws {
        let yin = YINDetector(sampleRate: sr)
        for f in [82.41, 110, 146.83, 196, 261.63, 329.63, 440, 587.33, 880, 1046.5] {
            let e = try XCTUnwrap(yin.detect(sine(f)), "no pitch for \(f) Hz")
            XCTAssertLessThan(cents(e.frequency, f), 5, "\(f) Hz detected as \(e.frequency)")
            XCTAssertGreaterThan(e.confidence, 0.9)
        }
    }

    func testOtherSampleRate() throws {
        let yin = YINDetector(sampleRate: 44_100)
        let sig = (0..<2048).map { Float(0.4 * sin(2 * .pi * 220 * Double($0) / 44_100)) }
        let e = try XCTUnwrap(yin.detect(sig))
        XCTAssertLessThan(cents(e.frequency, 220), 5)
    }

    func testHarmonicSignalFindsFundamentalNotOvertone() throws {
        let yin = YINDetector(sampleRate: sr)
        // Strong 2nd harmonic is the classic octave-error trap.
        for f in [98.0, 150, 220, 330] {
            let sig = harmonic(f, amps: [0.25, 0.5, 0.3, 0.15, 0.1])
            let e = try XCTUnwrap(yin.detect(sig))
            XCTAssertLessThan(cents(e.frequency, f), 10, "\(f) Hz detected as \(e.frequency)")
        }
    }

    func testWeakFundamental() throws {
        let yin = YINDetector(sampleRate: sr)
        let sig = harmonic(130.81, amps: [0.08, 0.4, 0.35, 0.2])
        let e = try XCTUnwrap(yin.detect(sig))
        XCTAssertLessThan(cents(e.frequency, 130.81), 10)
    }

    func testSilenceReturnsNil() {
        let yin = YINDetector(sampleRate: sr)
        XCTAssertNil(yin.detect([Float](repeating: 0, count: 2048)))
        XCTAssertNil(yin.detect(sine(220, amp: 0.0005)), "below the silence gate")
    }

    func testWhiteNoiseIsRejected() {
        let yin = YINDetector(sampleRate: sr)
        var rng = SystemRandomNumberGenerator()
        var rejected = 0
        for _ in 0..<20 {
            let noise = (0..<2048).map { _ in Float.random(in: -0.3...0.3, using: &rng) }
            if let e = yin.detect(noise) { if e.confidence < 0.5 { rejected += 1 } } else { rejected += 1 }
        }
        XCTAssertGreaterThanOrEqual(rejected, 18)
    }

    func testNoisySineStillDetected() throws {
        let yin = YINDetector(sampleRate: sr)
        let sig = sine(196).map { $0 + Float.random(in: -0.05...0.05) }
        let e = try XCTUnwrap(yin.detect(sig))
        XCTAssertLessThan(cents(e.frequency, 196), 10)
    }

    func testUsesLastWindowOfLongerBuffer() throws {
        let yin = YINDetector(sampleRate: sr)
        let sig = sine(110, count: 4096) + sine(440)
        let e = try XCTUnwrap(yin.detect(sig))
        XCTAssertLessThan(cents(e.frequency, 440), 5)
    }

    func testShortBufferReturnsNil() {
        XCTAssertNil(YINDetector(sampleRate: sr).detect(sine(220, count: 1000)))
    }
}

final class PitchSmootherTests: XCTestCase {
    func est(_ hz: Double, _ c: Double = 0.95) -> PitchEstimate { PitchEstimate(frequency: hz, confidence: c, rmsDB: -20) }

    func testOctaveGlitchIsIgnored() throws {
        // A glitch spans several frames at 94 frames/s (one bad window overlaps 4 hops).
        let s = PitchSmoother()
        for _ in 0..<8 { _ = s.process(est(220)) }
        for _ in 0..<5 {
            XCTAssertEqual(try XCTUnwrap(s.process(est(440))).nearestMidi, 57, "A3 should stay A3 through an octave glitch")
        }
        XCTAssertEqual(try XCTUnwrap(s.process(est(220))).nearestMidi, 57)
    }

    func testFifthGlitchIsIgnored() throws {
        let s = PitchSmoother()
        for _ in 0..<8 { _ = s.process(est(220)) }
        for _ in 0..<5 { XCTAssertEqual(try XCTUnwrap(s.process(est(330))).nearestMidi, 57) }
    }

    func testRealOctaveJumpIsFollowed() throws {
        let s = PitchSmoother()
        for _ in 0..<8 { _ = s.process(est(220)) }
        var out: SmoothedPitch?
        for _ in 0..<9 { out = s.process(est(440)) }
        XCTAssertEqual(try XCTUnwrap(out).nearestMidi, 69)
    }

    func testNoteChangeFollowedQuickly() throws {
        // A real step (major third) is followed within ~4 frames (~43 ms).
        let s = PitchSmoother()
        for _ in 0..<8 { _ = s.process(est(261.63)) }
        var out: SmoothedPitch?
        for _ in 0..<4 { out = s.process(est(329.63)) }
        XCTAssertEqual(try XCTUnwrap(out).nearestMidi, 64)
    }

    func testShortDropoutBridgedLongSilenceEnds() {
        let s = PitchSmoother(maxDropoutFrames: 3)
        for _ in 0..<5 { _ = s.process(est(196)) }
        XCTAssertNotNil(s.process(nil))
        XCTAssertNotNil(s.process(est(196, 0.2)), "low confidence counts as dropout")
        XCTAssertNotNil(s.process(nil))
        XCTAssertNil(s.process(nil))
    }

    func testEndToEndWithDetector() throws {
        let sr = 48_000.0
        let yin = YINDetector(sampleRate: sr)
        let s = PitchSmoother()
        var last: SmoothedPitch?
        for frame in 0..<10 {
            let sig = (0..<2048).map { i in Float(0.4 * sin(2 * .pi * 293.66 * Double(frame * 2048 + i) / sr)) }
            last = s.process(yin.detect(sig))
        }
        let p = try XCTUnwrap(last)
        XCTAssertEqual(p.noteName, "D4")
        XCTAssertLessThan(abs(p.cents), 5)
    }
}

final class PitchMathTests: XCTestCase {
    func testConversions() {
        XCTAssertEqual(Pitch.midi(fromHz: 440), 69, accuracy: 1e-9)
        XCTAssertEqual(Pitch.hz(fromMidi: 60), 261.6256, accuracy: 1e-3)
        XCTAssertEqual(Pitch.name(69), "A4")
        XCTAssertEqual(Pitch.name(45), "A2")
        XCTAssertEqual(Pitch.name(61), "C♯4")
        XCTAssertEqual(Pitch.name(0), "C-1")
        let n = Pitch.nearest(hz: 445)
        XCTAssertEqual(n.midi, 69)
        XCTAssertEqual(n.cents, 19.56, accuracy: 0.1)
    }

    func testParsing() {
        XCTAssertEqual(Pitch.midi(named: "A2"), 45)
        XCTAssertEqual(Pitch.midi(named: "C#4"), 61)
        XCTAssertEqual(Pitch.midi(named: "C♯4"), 61)
        XCTAssertEqual(Pitch.midi(named: "Db4"), 61)
        XCTAssertEqual(Pitch.midi(named: "E♭5"), 75)
        XCTAssertEqual(Pitch.midi(named: "B♭2"), 46)
        XCTAssertNil(Pitch.midi(named: "H3"))
        XCTAssertNil(Pitch.midi(named: "C"))
        for m in 30...90 { XCTAssertEqual(Pitch.midi(named: Pitch.name(m)), m) }
    }
}

/// Runs a synthetic singer through the same chain as the app (YIN, hop 512 @ 48 kHz → smoother → 60 Hz UI sampling).
final class EndToEndExpressionTests: XCTestCase {
    /// Voice-like tone: fundamental + harmonics, with optional vibrato (rate Hz, ± cents).
    func voice(seconds: Double, midi: Double, vibRate: Double = 0, vibCents: Double = 0, amp: Double = 0.3) -> [Float] {
        let sr = 48_000.0
        var phase = 0.0
        return (0..<Int(seconds * sr)).map { i in
            let t = Double(i) / sr
            let m = midi + vibCents / 100 * sin(2 * .pi * vibRate * t)
            phase += 2 * .pi * Pitch.hz(fromMidi: m) / sr
            return Float(amp * (sin(phase) + 0.5 * sin(2 * phase) + 0.3 * sin(3 * phase) + 0.15 * sin(4 * phase)) / 1.95)
        }
    }

    /// What ExerciseView records: smoothed pitch, sampled every ~16 ms.
    func appFrames(_ x: [Float]) -> [PitchFrame] {
        let sr = 48_000.0, win = 2048, hop = 512
        let yin = YINDetector(sampleRate: sr, windowSize: win)
        let smoother = PitchSmoother()
        var outputs: [(Double, Double?, Float)] = []
        var i = win
        while i <= x.count {
            let frame = Array(x[(i - win)..<i])
            let e = yin.detect(frame)
            let p = smoother.process(e)
            var rms: Float = 0; for s in frame { rms += s * s }
            outputs.append((Double(i) / sr, p?.midi, 10 * log10(max(rms / Float(win), 1e-12))))
            i += hop
        }
        // UI samples the latest value every 16 ms.
        var frames: [PitchFrame] = []
        var k = 0
        for t in stride(from: outputs.first!.0, to: outputs.last!.0, by: 0.016) {
            while k + 1 < outputs.count, outputs[k + 1].0 <= t { k += 1 }
            frames.append(PitchFrame(t: t, midi: outputs[k].1, db: outputs[k].2))
        }
        return frames
    }

    func testRealisticVibratoSurvivesTheChain() throws {
        for (rate, cents) in [(5.5, 40.0), (4.5, 25.0), (6.5, 60.0)] {
            let f = appFrames(voice(seconds: 3, midi: 52, vibRate: rate, vibCents: cents))
            let v = try XCTUnwrap(VocalExpression.vibrato(f), "rate \(rate)")
            XCTAssertEqual(v.rate, rate, accuracy: 1.0, "rate \(rate)/\(cents)")
            XCTAssertGreaterThan(VocalExpression.vibratoScore(rate: v.rate, width: v.width), 0.7,
                                 "rate \(rate) cents \(cents) measured \(v.rate)/s ±\(v.width)")
        }
    }

    func testStraightVoiceIsNotVibrato() {
        let f = appFrames(voice(seconds: 3, midi: 52))
        let q = VocalExpression.vibrato(f).map { VocalExpression.vibratoScore(rate: $0.rate, width: $0.width) } ?? 0
        XCTAssertLessThan(q, 0.2)
    }

    func testLoudnessContrastSurvivesTheChain() {
        let soft = appFrames(voice(seconds: 2, midi: 55, amp: 0.05))
        let loud = appFrames(voice(seconds: 2, midi: 55, amp: 0.2))
        func med(_ f: [PitchFrame]) -> Double { let d = f.compactMap(\.db).sorted(); return Double(d[d.count / 2]) }
        XCTAssertEqual(med(loud) - med(soft), 12, accuracy: 1.5) // ×4 amplitude ≈ +12 dB
    }
}

/// Phone mics barely pick up a low voice's fundamental, so the 2nd harmonic dominates.
/// YIN then tends to report the note an octave too high.
final class WeakFundamentalTests: XCTestCase {
    func tone(_ hz: Double, partials: [Double], sr: Double = 48_000, n: Int = 2048, offset: Int = 0) -> [Float] {
        (0..<n).map { i in
            let t = Double(i + offset) / sr
            return Float(partials.enumerated().reduce(0.0) { acc, p in acc + p.element * sin(2 * .pi * hz * Double(p.offset + 1) * t) } * 0.25)
        }
    }

    func testLowVoiceWithWeakFundamentalIsNotAnOctaveUp() throws {
        let yin = YINDetector(sampleRate: 48_000)
        // B2 (123 Hz) with the fundamental mostly filtered out, like an iPhone mic.
        for (hz, name) in [(123.47, "B2"), (98.0, "G2"), (110.0, "A2"), (146.83, "D3")] {
            for weak in [0.15, 0.3] {
                for off in [0, 777, 5000] {
                    let e = try XCTUnwrap(yin.detect(tone(hz, partials: [weak, 1.0, 0.6, 0.35, 0.2], offset: off)))
                    XCTAssertEqual(Pitch.midi(fromHz: e.frequency), Pitch.midi(fromHz: hz), accuracy: 0.5,
                                   "\(name) weak=\(weak) read as \(Pitch.name(Int(Pitch.midi(fromHz: e.frequency).rounded())))")
                }
            }
        }
    }

    /// The real-world case from the phone: low "ah", odd harmonics weak, even ones strong, plus noise and wobble.
    func testWeakOddHarmonicsNotReadAnOctaveUp() {
        let sr = 48_000.0
        let yin = YINDetector(sampleRate: sr)
        var gen = SeededGenerator(seed: 7)
        for hz in [98.0, 123.47, 146.83, 196.0] {
            for noise in [0.0, 0.1] {
                var wrong = 0
                for trial in 0..<20 {
                    var phase = Double(trial)
                    let x: [Float] = (0..<2048).map { i in
                        phase += 2 * .pi * hz * (1 + 0.004 * sin(Double(i) / 300 + Double(trial))) / sr
                        let s = 0.03 * sin(phase) + sin(2 * phase) + 0.15 * sin(3 * phase + 0.5) + 0.6 * sin(4 * phase + 1)
                            + 0.1 * sin(5 * phase) + 0.7 * sin(6 * phase + 2)
                        return Float(s * 0.2 + noise * 0.2 * gen.unit())
                    }
                    if let e = yin.detect(x), abs(Pitch.midi(fromHz: e.frequency) - Pitch.midi(fromHz: hz)) > 0.5 { wrong += 1 }
                }
                XCTAssertEqual(wrong, 0, "\(hz) Hz noise \(noise)")
            }
        }
    }

    func testNoisyHighNotesStayHigh() {
        let sr = 48_000.0
        let yin = YINDetector(sampleRate: sr)
        var gen = SeededGenerator(seed: 3)
        for hz in [220.0, 330.0, 523.25, 784.0] {
            var wrong = 0
            for trial in 0..<20 {
                let x: [Float] = (0..<2048).map { i in
                    let t = Double(i + trial * 911) / sr
                    let s = sin(2 * .pi * hz * t) + 0.3 * sin(4 * .pi * hz * t) + 0.1 * sin(6 * .pi * hz * t)
                    return Float(s * 0.25 + 0.08 * gen.unit())
                }
                if let e = yin.detect(x), abs(Pitch.midi(fromHz: e.frequency) - Pitch.midi(fromHz: hz)) > 0.5 { wrong += 1 }
            }
            XCTAssertEqual(wrong, 0, "\(hz) Hz")
        }
    }

    func testRealHighNoteStaysHigh() throws {
        let yin = YINDetector(sampleRate: 48_000)
        // A genuine B3/A4 with normal harmonics must not be pulled down an octave.
        for hz in [246.94, 440.0, 196.0, 329.63] {
            let e = try XCTUnwrap(yin.detect(tone(hz, partials: [1.0, 0.5, 0.3, 0.15])))
            XCTAssertEqual(Pitch.midi(fromHz: e.frequency), Pitch.midi(fromHz: hz), accuracy: 0.5, "\(hz)")
            let bright = try XCTUnwrap(yin.detect(tone(hz, partials: [0.6, 1.0, 0.4])))
            XCTAssertEqual(Pitch.midi(fromHz: bright.frequency), Pitch.midi(fromHz: hz), accuracy: 0.5, "bright \(hz)")
        }
    }
}

/// Deterministic noise for tests.
struct SeededGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func unit() -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state % 2_000_001) / 1_000_000 - 1
    }
}
