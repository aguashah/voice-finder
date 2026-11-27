import Foundation

/// Note maths. MIDI 69 = A4 = 440 Hz, middle C = C4 = MIDI 60.
public enum Pitch {
    public static let a4: Double = 440

    public static func midi(fromHz hz: Double) -> Double { 69 + 12 * log2(hz / a4) }
    public static func hz(fromMidi midi: Double) -> Double { a4 * pow(2, (midi - 69) / 12) }

    static let sharpNames = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]

    public static func pitchClass(_ midi: Int) -> String { sharpNames[((midi % 12) + 12) % 12] }
    public static func octave(_ midi: Int) -> Int { Int((Double(midi) / 12).rounded(.down)) - 1 }

    /// "A2", "C♯4"
    public static func name(_ midi: Int) -> String { pitchClass(midi) + String(octave(midi)) }

    public static func isBlackKey(_ midi: Int) -> Bool { [1, 3, 6, 8, 10].contains(((midi % 12) + 12) % 12) }

    /// Nearest equal-tempered note and how far off it is in cents (-50...+50).
    public static func nearest(hz: Double) -> (midi: Int, cents: Double) {
        let m = midi(fromHz: hz)
        let r = Int(m.rounded())
        return (r, (m - Double(r)) * 100)
    }

    /// Parses "A2", "C#4", "C♯4", "Db3", "E♭5". Returns nil for anything else.
    public static func midi(named raw: String) -> Int? {
        let chars = Array(raw.trimmingCharacters(in: .whitespaces))
        guard let letter = chars.first else { return nil }
        let base: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
        guard var pc = base[Character(letter.uppercased())] else { return nil }
        var i = 1
        while i < chars.count, "#♯b♭".contains(chars[i]) {
            pc += (chars[i] == "#" || chars[i] == "♯") ? 1 : -1
            i += 1
        }
        guard i < chars.count, let oct = Int(String(chars[i...])) else { return nil }
        return (oct + 1) * 12 + pc
    }

    /// "A2–E4"
    public static func rangeName(_ low: Int, _ high: Int) -> String { "\(name(low))–\(name(high))" }
}
