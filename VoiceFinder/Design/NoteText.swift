import SwiftUI

/// Typesets note names the way sheet music does: a small raised ♯/♭ and a smaller octave number,
/// so "F♯3" reads as one tidy symbol instead of a hashtag. Other text in the string is left alone.
enum NoteStyle {
    static func attributed(_ s: String, size: CGFloat, weight: Font.Weight = .heavy) -> AttributedString {
        var out = AttributedString()
        let chars = Array(s)
        var i = 0
        var inNote = false // just saw a note letter (and maybe an accidental)
        while i < chars.count {
            let c = chars[i]
            var run = AttributedString(String(c))
            let prevIsWordChar = i > 0 && (chars[i - 1].isLetter || chars[i - 1].isNumber)
            if "ABCDEFG".contains(c), !prevIsWordChar, isNoteStart(chars, i) {
                run.font = .vf(size, weight)
                inNote = true
            } else if inNote, c == "♯" || c == "♭" || c == "#" {
                run = AttributedString(c == "♭" ? "♭" : "♯")
                run.font = .system(size: size * 0.6, weight: .black, design: .rounded)
                run.baselineOffset = size * 0.3
                run.kern = size * 0.02
            } else if inNote, c.isNumber {
                run.font = .vf(size * 0.62, weight)
            } else {
                run.font = .vf(size, weight)
                inNote = false
            }
            out += run
            i += 1
        }
        return out
    }

    /// A letter A–G followed by an accidental and/or an octave digit (or the end of a key name like "C major").
    private static func isNoteStart(_ c: [Character], _ i: Int) -> Bool {
        let next = i + 1 < c.count ? c[i + 1] : " "
        if "♯♭#".contains(next) || next.isNumber { return true }
        // "C major", "A minor": a bare letter before a space is a key name.
        return next == " " && (i + 2 < c.count) && c[i + 2].isLowercase
    }
}

extension Text {
    /// Text with note names typeset nicely. Size/weight match `Font.vf`.
    init(notes s: String, size: CGFloat, weight: Font.Weight = .heavy) {
        self.init(NoteStyle.attributed(s, size: size, weight: weight))
    }
}
