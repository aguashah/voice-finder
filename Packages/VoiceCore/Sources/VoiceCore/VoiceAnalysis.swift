import Foundation

/// What the app knows about a user's voice. All notes are MIDI numbers.
public struct VoiceProfile: Codable, Equatable, Sendable {
    public var lowest: Int
    public var highest: Int
    public var tessituraLow: Int
    public var tessituraHigh: Int
    public var speakingHz: Double?
    public var comfortable: Int?

    public init(lowest: Int, highest: Int, tessituraLow: Int, tessituraHigh: Int,
                speakingHz: Double? = nil, comfortable: Int? = nil) {
        self.lowest = lowest; self.highest = highest
        self.tessituraLow = tessituraLow; self.tessituraHigh = tessituraHigh
        self.speakingHz = speakingHz; self.comfortable = comfortable
    }

    public var tessituraCenter: Double { Double(tessituraLow + tessituraHigh) / 2 }
    public var span: Int { highest - lowest }
    public var speakingMidi: Double? { speakingHz.map(Pitch.midi(fromHz:)) }

    /// Used before the user has taken the voice test: a middle-of-the-road range.
    public static let placeholder = VoiceProfile(lowest: 48, highest: 67, tessituraLow: 52, tessituraHigh: 62)
}

public enum VoiceType: String, CaseIterable, Codable, Sendable {
    case bass, baritone, tenor, alto, mezzo, soprano

    public var displayName: String {
        switch self {
        case .bass: "Bass"
        case .baritone: "Baritone"
        case .tenor: "Tenor"
        case .alto: "Alto"
        case .mezzo: "Mezzo-soprano"
        case .soprano: "Soprano"
        }
    }

    /// Textbook choral ranges (MIDI). Real voices vary a lot; these are reference points.
    public var typicalRange: ClosedRange<Int> {
        switch self {
        case .bass: 40...64      // E2–E4
        case .baritone: 43...67  // G2–G4
        case .tenor: 48...72     // C3–C5
        case .alto: 53...77      // F3–F5
        case .mezzo: 57...81     // A3–A5
        case .soprano: 60...84   // C4–C6
        }
    }

    /// Where the comfortable middle of this voice type usually sits.
    var tessituraCenter: Double {
        switch self {
        case .bass: 50; case .baritone: 53; case .tenor: 57
        case .alto: 62; case .mezzo: 65; case .soprano: 69
        }
    }

    /// Typical average speaking pitch (MIDI), a strong cue for low vs high voices.
    var speakingMidi: Double {
        switch self {
        case .bass: 42.5; case .baritone: 45; case .tenor: 48
        case .alto: 53; case .mezzo: 55; case .soprano: 57
        }
    }

    public var blurb: String {
        switch self {
        case .bass: "The lowest voice. Deep, rich and resonant."
        case .baritone: "The most common lower voice. Warm and full in the middle."
        case .tenor: "A higher lower voice. Bright and ringing at the top."
        case .alto: "The lowest of the higher voices. Dark, warm and strong in the middle."
        case .mezzo: "Between alto and soprano. Rich middle with a bright top."
        case .soprano: "The highest voice. Light and clear up top."
        }
    }
}

public struct VoiceTypeEstimate: Equatable, Sendable {
    public enum Confidence: String, Sendable { case likely, leaning }
    public let type: VoiceType
    public let runnerUp: VoiceType
    public let confidence: Confidence
}

public enum VoiceAnalysis {
    public static func median(_ x: [Double]) -> Double? { PitchSmoother.median(x) }

    /// Lowest (or highest) note that was *held*: the extreme of rolling medians over
    /// `window` consecutive voiced frames that mostly sit on one note.
    /// Brief glitches and cracks therefore don't count as range.
    /// One captured moment for the range test.
    public struct Sample: Sendable {
        public let midi: Double
        public let raw: Double?
        public let confidence: Double
        public init(midi: Double, raw: Double?, confidence: Double) { self.midi = midi; self.raw = raw; self.confidence = confidence }
    }

    public struct LowestResult: Sendable {
        public let midi: Double
        /// Lower notes were heard but sounded creaky (vocal fry), so they were left out.
        public let skippedFry: Bool
    }

    /// Lowest *clean* held note. Vocal fry (the creaky rattle below your real range) is irregular from cycle to cycle:
    /// low detector confidence and a jumpy raw pitch. Those windows don't count, and below E2 the bar is stricter,
    /// since clean notes that low are rare.
    public static func cleanLowest(_ samples: [Sample], window: Int = 8) -> LowestResult? {
        guard samples.count >= window else { return nil }
        var best: Double?
        var lowestHeard: Double?
        for i in 0...(samples.count - window) {
            let w = Array(samples[i..<(i + window)])
            let midis = w.map(\.midi)
            guard let med = median(midis),
                  Double(midis.filter { abs($0 - med) <= 1.0 }.count) >= Double(window) * 0.75 else { continue }
            lowestHeard = min(lowestHeard ?? med, med)
            let conf = w.map(\.confidence).reduce(0, +) / Double(window)
            let raws = w.compactMap(\.raw)
            let jumps = zip(raws.dropFirst(), raws).map { abs($0 - $1) }
            let jitter = median(jumps) ?? 0
            let veryLow = med < 40 // below E2
            let clean = conf >= (veryLow ? 0.85 : 0.72) && jitter <= (veryLow ? 0.2 : 0.35)
            guard clean else { continue }
            best = min(best ?? med, med)
        }
        guard let best else { return nil }
        return LowestResult(midi: best, skippedFry: (lowestHeard ?? best) < best - 1)
    }

    public static func sustainedExtreme(_ midis: [Double], lowest: Bool, window: Int = 6) -> Double? {
        guard midis.count >= window else { return nil }
        var result: Double?
        for i in 0...(midis.count - window) {
            let slice = Array(midis[i..<(i + window)])
            // "Held" = at least 75 % of the window within a semitone of its median (one crack is tolerated).
            guard let med = median(slice),
                  Double(slice.filter { abs($0 - med) <= 1.0 }.count) >= Double(window) * 0.75 else { continue }
            if let r = result { result = lowest ? min(r, med) : max(r, med) } else { result = med }
        }
        return result
    }

    /// Comfortable zone inside the full range, pulled towards the note the user called easy
    /// and kept a few semitones above the speaking pitch.
    public static func tessitura(lowest: Int, highest: Int, comfortable: Int?, speakingMidi: Double?) -> ClosedRange<Int> {
        let span = highest - lowest
        guard span >= 6 else { return lowest...max(highest, lowest + 1) }

        var center = Double(lowest + highest) / 2
        // People hum their "easy" note low, so it only nudges (25 %).
        if let c = comfortable, (lowest...highest).contains(c) { center = center * 0.75 + Double(c) * 0.25 }
        // Singing sits above speech: the speaking pitch can only push the zone *up*.
        if let s = speakingMidi, s + 5 > center { center = (center + s + 5) / 2 }

        let width = min(max(Double(span) * 0.5, 7), 14)
        let margin = span >= 12 ? 2 : 1
        var lo = Int((center - width / 2).rounded())
        var hi = lo + Int(width.rounded())
        if lo < lowest + margin { hi += (lowest + margin) - lo; lo = lowest + margin }
        if hi > highest - margin { lo -= hi - (highest - margin); hi = highest - margin }
        lo = max(lo, lowest)
        return lo...max(hi, lo + 1)
    }

    public static func makeProfile(speakingHz: Double?, comfortable: Int?, lowest: Int, highest: Int) -> VoiceProfile {
        let lo = min(lowest, highest), hi = max(lowest, highest)
        let t = tessitura(lowest: lo, highest: hi, comfortable: comfortable,
                          speakingMidi: speakingHz.map(Pitch.midi(fromHz:)))
        return VoiceProfile(lowest: lo, highest: hi, tessituraLow: t.lowerBound, tessituraHigh: t.upperBound,
                            speakingHz: speakingHz, comfortable: comfortable)
    }

    /// Nearest textbook voice type. Weighted towards tessitura and speaking pitch,
    /// because untrained extremes are the least reliable measurement.
    public static func estimateType(_ p: VoiceProfile) -> VoiceTypeEstimate {
        func cost(_ v: VoiceType) -> Double {
            var c = abs(p.tessituraCenter - v.tessituraCenter)
            c += 0.2 * (abs(Double(p.lowest - v.typicalRange.lowerBound)) + abs(Double(p.highest - v.typicalRange.upperBound)))
            if let s = p.speakingMidi { c += 0.6 * abs(s - v.speakingMidi) }
            return c
        }
        let ranked = VoiceType.allCases.map { ($0, cost($0)) }.sorted { $0.1 < $1.1 }
        let margin = ranked[1].1 - ranked[0].1
        return VoiceTypeEstimate(type: ranked[0].0, runnerUp: ranked[1].0,
                                 confidence: margin >= 1.5 ? .likely : .leaning)
    }
}
