import Foundation

public enum ExerciseKind: String, Codable, CaseIterable, Sendable {
    case freeNote, matchNote, holdNote, slide, interval, fiveNoteScale, fullScale, arpeggio, melody, rangeEdge
    case vibrato, dynamics

    public var displayName: String {
        switch self {
        case .freeNote: "Any note"
        case .matchNote: "Match a note"
        case .holdNote: "Hold it steady"
        case .slide: "Slides"
        case .interval: "Intervals"
        case .fiveNoteScale: "5-note scales"
        case .fullScale: "Full scales"
        case .arpeggio: "Arpeggios"
        case .melody: "Melodies"
        case .rangeEdge: "Range builder"
        case .vibrato: "Vibrato"
        case .dynamics: "Dynamics"
        }
    }

    public var symbol: String {
        switch self {
        case .freeNote: "waveform"
        case .matchNote: "scope"
        case .holdNote: "line.horizontal.3"
        case .slide: "arrow.up.right"
        case .interval: "arrow.up.and.down"
        case .fiveNoteScale: "stairs"
        case .fullScale: "chart.bar.fill"
        case .arpeggio: "triangle"
        case .melody: "music.note"
        case .rangeEdge: "arrow.up.and.down.and.arrow.left.and.right"
        case .vibrato: "water.waves"
        case .dynamics: "speaker.wave.3.fill"
        }
    }
}

/// How a step should be sung beyond its pitch.
public enum StepStyle: String, Codable, Sendable {
    /// Let the note wobble evenly around the target.
    case vibrato
    /// Quiet / loud (judged relative to each other, not in absolute dB).
    case soft, loud
}

/// One target in an exercise. `glideTo` makes the target slide linearly over `duration`.
public struct ExerciseStep: Codable, Equatable, Sendable {
    public var midi: Double
    public var duration: Double
    public var glideTo: Double?
    public var style: StepStyle?

    public init(_ midi: Double, _ duration: Double, glideTo: Double? = nil, style: StepStyle? = nil) {
        self.midi = midi; self.duration = duration; self.glideTo = glideTo; self.style = style
    }

    public func target(at local: Double) -> Double {
        guard let g = glideTo, duration > 0 else { return midi }
        return midi + (g - midi) * min(max(local / duration, 0), 1)
    }
}

/// How hard a lesson is. Starter lessons sit near the middle of your zone, last longer and score gently.
public enum Level: String, Codable, Sendable {
    case starter, standard

    public var tolerance: Tolerance { self == .starter ? .gentle : .standard }
}

/// Cents window for scoring: full credit up to `full`, falling to zero at `zero`.
public struct Tolerance: Equatable, Sendable {
    public let full: Double
    public let zero: Double
    /// Credit factor for a note sung an octave away (e.g. a man echoing a high tone).
    public let octaveFactor: Double

    public init(full: Double, zero: Double, octaveFactor: Double) {
        self.full = full; self.zero = zero; self.octaveFactor = octaveFactor
    }

    public static let gentle = Tolerance(full: 35, zero: 200, octaveFactor: 1)
    public static let standard = Tolerance(full: 20, zero: 120, octaveFactor: 0.9)
}

public struct Exercise: Identifiable, Equatable, Sendable {
    public let id: String
    public let kind: ExerciseKind
    public let title: String
    public let instruction: String
    public internal(set) var steps: [ExerciseStep]
    public var level: Level = .standard
    public var tolerance: Tolerance { level.tolerance }

    public init(id: String, kind: ExerciseKind, title: String, instruction: String, steps: [ExerciseStep], level: Level = .standard) {
        self.id = id; self.kind = kind; self.title = title; self.instruction = instruction; self.steps = steps; self.level = level
    }

    public var totalDuration: Double { steps.reduce(0) { $0 + $1.duration } }
    public var lowestTarget: Double { steps.map { min($0.midi, $0.glideTo ?? $0.midi) }.min() ?? 60 }
    public var highestTarget: Double { steps.map { max($0.midi, $0.glideTo ?? $0.midi) }.max() ?? 60 }
}

public struct ExerciseRef: Equatable, Sendable {
    public let kind: ExerciseKind
    public let variant: Int
    public init(_ kind: ExerciseKind, _ variant: Int) { self.kind = kind; self.variant = variant }
}

/// Builds concrete exercises from a recipe, placed inside *this* user's tessitura.
public enum ExerciseFactory {
    /// Every note is held this much longer than the base recipe: more time to find and settle the note.
    public static let holdFactor = 1.25

    public static func make(_ ref: ExerciseRef, profile p: VoiceProfile, level: Level = .standard) -> Exercise {
        var e = build(ref, profile: p, level: level)
        e.level = level
        e.steps = e.steps.map { ExerciseStep($0.midi, $0.duration * holdFactor, glideTo: $0.glideTo, style: $0.style) }
        return e
    }

    private static func build(_ ref: ExerciseRef, profile p: VoiceProfile, level: Level) -> Exercise {
        let v = ref.variant
        let tLo = Double(p.tessituraLow), tHi = Double(p.tessituraHigh)
        let easy = level == .starter
        /// Starter lessons pull every note towards the middle of the zone and slow down.
        func pos(_ f: Double) -> Double {
            let g = easy ? 0.5 + (f - 0.5) * 0.45 : f
            return (tLo + g * (tHi - tLo)).rounded()
        }
        let slow = easy ? 1.35 : 1.0
        /// Root so that root+top stays inside the tessitura (or at worst the full range).
        func root(for top: Double, preferred f: Double) -> Double {
            var r = pos(f)
            if r + top > tHi { r = tHi - top }
            if r < tLo { r = tLo }
            if r + top > Double(p.highest) { r = Double(p.highest) - top }
            return max(r, Double(p.lowest))
        }
        func seq(_ offsets: [Double], from r: Double, each d: Double) -> [ExerciseStep] {
            offsets.map { ExerciseStep(r + $0, d) }
        }
        let id = "\(ref.kind.rawValue)-\(v)"

        switch ref.kind {
        case .freeNote:
            let n = pos([0.4, 0.5, 0.3][v % 3])
            let secs = [3.0, 4.0, 5.0][v % 3]
            return Exercise(id: id, kind: .freeNote, title: ["Hello, voice", "Keep it going", "Long hum"][v % 3],
                            instruction: "Hum or sing any easy note and keep it going. The line is only a guide.",
                            steps: [ExerciseStep(n, secs)])
        case .matchNote:
            let f = [0.5, 0.3, 0.7, 0.2, 0.8][v % 5]
            let n = pos(f)
            return Exercise(id: id, kind: .matchNote, title: "Match \(Pitch.name(Int(n)))",
                            instruction: "Listen, then sing the same note on \"ah\".",
                            steps: [ExerciseStep(n, easy ? 3.5 : 2.5)])
        case .holdNote:
            let f = [0.5, 0.35, 0.65, 0.25, 0.75][v % 5]
            let n = pos(f)
            return Exercise(id: id, kind: .holdNote, title: "Hold \(Pitch.name(Int(n)))",
                            instruction: "Sing the note and keep it as flat as a ruler.",
                            // Variants 5+ are the long stamina holds (7–9 s before the hold factor).
                            steps: [ExerciseStep(n, easy ? 3 : (v >= 5 ? 7 + Double(min(v - 5, 2)) : 4 + Double(v % 3)))])
        case .slide:
            let pairs: [(Double, Double)] = [(0.3, 0.7), (0.7, 0.3), (0.15, 0.85), (0.3, 0.8)]
            let (a, b) = pairs[v % pairs.count]
            var steps = [ExerciseStep(pos(a), 0.6 * slow), ExerciseStep(pos(a), 2.4 * slow, glideTo: pos(b)), ExerciseStep(pos(b), 0.6 * slow)]
            if v % pairs.count == 3 { steps += [ExerciseStep(pos(b), 2.4 * slow, glideTo: pos(a)), ExerciseStep(pos(a), 0.6 * slow)] }
            return Exercise(id: id, kind: .slide, title: "Siren slide",
                            instruction: "Slide smoothly like a siren. No steps, just glide.",
                            steps: steps)
        case .interval:
            let intervals: [(Double, String)] = [(2, "Major 2nd"), (4, "Major 3rd"), (5, "Perfect 4th"),
                                                 (7, "Perfect 5th"), (3, "Minor 3rd"), (9, "Major 6th"), (12, "Octave"),
                                                 (8, "Minor 6th"), (10, "Minor 7th"), (11, "Major 7th")]
            let (iv, name) = intervals[v % intervals.count]
            let r = root(for: iv, preferred: easy ? 0.4 : 0.35)
            var steps = [ExerciseStep(r, 1.2 * slow), ExerciseStep(r + iv, 1.4 * slow)]
            if v % 2 == 1 { steps.append(ExerciseStep(r, 1.2 * slow)) }
            return Exercise(id: id, kind: .interval, title: name,
                            instruction: "Sing the low note, then jump cleanly to the high one.",
                            steps: steps)
        case .fiveNoteScale:
            let minor = v % 2 == 1
            let up: [Double] = minor ? [0, 2, 3, 5, 7] : [0, 2, 4, 5, 7]
            let r = root(for: 7, preferred: 0.3)
            let offsets = v >= 2 ? up + up.reversed().dropFirst() : up
            let fast = v >= 4
            return Exercise(id: id, kind: .fiveNoteScale,
                            title: (fast ? "Quick " : "") + (minor ? "minor 5-note scale" : "major 5-note scale").capitalizedFirst(unless: fast),
                            instruction: fast ? "Light and quick: up five notes and back. Don't push."
                                              : "Step up one note at a time\(v >= 2 ? ", then back down" : "").",
                            steps: seq(offsets, from: r, each: fast ? 0.42 : 0.65))
        case .fullScale:
            let major: [Double] = [0, 2, 4, 5, 7, 9, 11, 12]
            let minor: [Double] = [0, 2, 3, 5, 7, 8, 10, 12]
            let base = v % 3 == 2 ? minor : major
            let offsets = v % 3 == 0 ? base : base + base.reversed().dropFirst()
            let r = root(for: 12, preferred: 0.0)
            let fast = v >= 3
            return Exercise(id: id, kind: .fullScale,
                            title: (fast ? "Fast " : "") + (v % 3 == 2 ? "minor scale" : "major scale").capitalizedFirst(unless: fast),
                            instruction: fast ? "A quick run\(v % 3 == 0 ? " up the octave" : " up and back down"). Keep every note clean."
                                              : "Do-re-mi all the way up\(v % 3 == 0 ? "" : " and back down").",
                            steps: seq(offsets, from: r, each: fast ? 0.38 : 0.55))
        case .arpeggio:
            let shapes: [([Double], String)] = [([0, 4, 7, 12, 7, 4, 0], "Major arpeggio"),
                                                ([0, 3, 7, 12, 7, 3, 0], "Minor arpeggio"),
                                                ([0, 4, 7, 4, 0], "Short arpeggio"),
                                                ([0, 7, 4, 12, 7, 0], "Jumping arpeggio"),
                                                ([0, 3, 7, 10, 12, 10, 7, 3, 0], "Minor 7th arpeggio"),
                                                ([0, 4, 7, 11, 12, 11, 7, 4, 0], "Major 7th arpeggio")]
            let (s, name) = shapes[v % shapes.count]
            let r = root(for: s.max() ?? 12, preferred: 0.0)
            return Exercise(id: id, kind: .arpeggio, title: name,
                            instruction: "Jump between the notes of the chord.",
                            steps: seq(s, from: r, each: 0.6))
        case .melody:
            // Original short phrases (semitones from the root, beats).
            let tunes: [([Double], [Double], String)] = [
                ([0, 2, 4, 2, 0], [0.5, 0.5, 1, 0.5, 1], "Little wave"),
                ([0, 4, 7, 5, 4, 2, 0], [0.5, 0.5, 1, 0.5, 0.5, 0.5, 1], "Up and home"),
                ([7, 5, 4, 5, 2, 4, 0], [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 1.2], "Falling leaf"),
                ([0, 5, 4, 2, 4, 0, -1, 0], [0.5, 0.75, 0.25, 0.5, 0.5, 0.5, 0.5, 1], "Turnaround"),
                ([0, 7, 5, 4, 5, 2, 0], [0.75, 0.75, 0.5, 0.5, 0.5, 0.5, 1.2], "Big leap"),
                ([0, 2, 4, 5, 7, 5, 4, 2, 0], [0.5, 0.5, 0.5, 0.5, 1, 0.5, 0.5, 0.5, 1.2], "Climb and rest"),
                ([0, 4, 2, 5, 4, 7, 5, 2, 0], [0.5, 0.5, 0.5, 0.5, 0.5, 0.75, 0.25, 0.5, 1.2], "Skipping stones"),
                ([0, 3, 5, 7, 5, 3, 2, 0], [0.5, 0.5, 0.5, 1, 0.5, 0.5, 0.5, 1.2], "Minor mood"),
                ([7, 7, 5, 4, 5, 4, 2, 0], [0.5, 0.5, 0.5, 0.5, 0.75, 0.25, 0.5, 1.2], "Echo hill"),
                ([0, 2, 4, 7, 9, 7, 4, 2, 4, 0], [0.5, 0.5, 0.5, 0.5, 1, 0.5, 0.5, 0.5, 0.5, 1.4], "The long road"),
            ]
            let (notes, beats, name) = tunes[v % tunes.count]
            let r = root(for: notes.max() ?? 7, preferred: 0.25)
            let steps = zip(notes, beats).map { ExerciseStep(r + $0, $1 * 1.1) }
            return Exercise(id: id, kind: .melody, title: name,
                            instruction: "Listen to the whole phrase, then sing it back.",
                            steps: steps)
        case .vibrato:
            let f = [0.5, 0.5, 0.45, 0.3, 0.7][v % 5]
            let n = pos(f)
            let (title, instruction, steps): (String, String, [ExerciseStep]) = {
                switch v % 5 {
                case 0: return ("First wobble", "Start straight, then let the note wobble gently, like a slow wave.",
                                [ExerciseStep(n, 2), ExerciseStep(n, 3, style: .vibrato)])
                case 1: return ("Vibrato hold", "A short straight start, then keep an even wobble going.",
                                [ExerciseStep(n, 1), ExerciseStep(n, 4, style: .vibrato)])
                case 2: return ("On and off", "Switch between a straight note and vibrato.",
                                [ExerciseStep(n, 1.5), ExerciseStep(n, 2, style: .vibrato),
                                 ExerciseStep(n, 1.5), ExerciseStep(n, 2, style: .vibrato)])
                case 3: return ("Low vibrato", "Vibrato lower in your voice. Keep it relaxed.",
                                [ExerciseStep(n, 1), ExerciseStep(n, 4, style: .vibrato)])
                default: return ("High vibrato", "Vibrato higher up. Light and free, not forced.",
                                 [ExerciseStep(n, 1), ExerciseStep(n, 4, style: .vibrato)])
                }
            }()
            return Exercise(id: id, kind: .vibrato, title: title, instruction: instruction, steps: steps)
        case .dynamics:
            let f = [0.5, 0.5, 0.45, 0.35, 0.65][v % 5]
            let n = pos(f)
            let (title, instruction, steps): (String, String, [ExerciseStep]) = {
                switch v % 5 {
                case 0: return ("Soft, then loud", "Sing the note quietly, then open up and sing it loud. Same pitch.",
                                [ExerciseStep(n, 2.5, style: .soft), ExerciseStep(n, 2.5, style: .loud)])
                case 1: return ("Loud, then soft", "Start strong, then bring it right down. Keep the pitch steady.",
                                [ExerciseStep(n, 2.5, style: .loud), ExerciseStep(n, 2.5, style: .soft)])
                case 2: return ("The swell", "Soft, loud, soft on one note. Grow and shrink smoothly.",
                                [ExerciseStep(n, 2, style: .soft), ExerciseStep(n, 2, style: .loud), ExerciseStep(n, 2, style: .soft)])
                case 3: return ("Loud and echo", "Sing each note loud, then echo it softly.",
                                [ExerciseStep(n, 1.6, style: .loud), ExerciseStep(n, 1.6, style: .soft),
                                 ExerciseStep(n + 2, 1.6, style: .loud), ExerciseStep(n + 2, 1.6, style: .soft)])
                default: return ("High swell", "A soft-loud-soft swell higher in your voice. Loud doesn't mean pushed.",
                                 [ExerciseStep(n, 2, style: .soft), ExerciseStep(n, 2, style: .loud), ExerciseStep(n, 2, style: .soft)])
                }
            }()
            return Exercise(id: id, kind: .dynamics, title: title, instruction: instruction, steps: steps)
        case .rangeEdge:
            let low = Double(p.lowest), high = Double(p.highest)
            let lowEdge = max(low, tLo - 1), highEdge = min(high, tHi + 1)
            let c = pos(0.5)
            switch v % 4 {
            case 0:
                return Exercise(id: id, kind: .rangeEdge, title: "Low edge: \(Pitch.name(Int(lowEdge)))",
                                instruction: "Relax your jaw and let the low note sit. Don't push.",
                                steps: [ExerciseStep(lowEdge, 3)])
            case 1:
                return Exercise(id: id, kind: .rangeEdge, title: "High edge: \(Pitch.name(Int(highEdge)))",
                                instruction: "Light and easy. Think up, not loud.",
                                steps: [ExerciseStep(highEdge, 3)])
            case 2:
                let top = min(high, tHi + 2)
                return Exercise(id: id, kind: .rangeEdge, title: "Reach up",
                                instruction: "Glide up past your comfort zone, touch the top, glide home.",
                                steps: [ExerciseStep(c, 0.5), ExerciseStep(c, 2.2, glideTo: top),
                                        ExerciseStep(top, 0.8), ExerciseStep(top, 2.2, glideTo: c)])
            default:
                let bottom = max(low, tLo - 2)
                return Exercise(id: id, kind: .rangeEdge, title: "Reach down",
                                instruction: "Glide down below your comfort zone and back.",
                                steps: [ExerciseStep(c, 0.5), ExerciseStep(c, 2.2, glideTo: bottom),
                                        ExerciseStep(bottom, 0.8), ExerciseStep(bottom, 2.2, glideTo: c)])
            }
        }
    }
}

private extension String {
    /// "minor scale" → "Minor scale", unless it follows a prefix like "Fast ".
    func capitalizedFirst(unless prefixed: Bool) -> String {
        prefixed ? self : prefix(1).uppercased() + dropFirst()
    }
}
