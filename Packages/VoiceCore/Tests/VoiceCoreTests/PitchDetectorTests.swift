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
