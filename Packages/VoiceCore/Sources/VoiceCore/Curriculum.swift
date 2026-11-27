import Foundation

public struct Lesson: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let isCheckpoint: Bool
    /// One line shown before the lesson starts: what it trains.
    public var goal: String = ""
    public let items: [ExerciseRef]
    public var level: Level = .standard
    public var passThreshold: Int { level == .starter ? 60 : (isCheckpoint ? 75 : 70) }

    public func exercises(for profile: VoiceProfile) -> [Exercise] {
        items.map { ExerciseFactory.make($0, profile: profile, level: level) }
    }
}

public struct LessonUnit: Identifiable, Equatable, Sendable {
    public let id: Int
    public let title: String
    public let subtitle: String
    public let lessons: [Lesson]
}

/// The lesson path. Order = difficulty. Add units at the end to extend it.
public enum Curriculum {
    public static let xpPerLesson = 10

    public static let units: [LessonUnit] = [
        // Starter units: gentle scoring, notes near the middle of your zone, slower.
        LessonUnit(id: 1, title: "Warm Up", subtitle: "Get used to making a steady sound. Pitch doesn't matter yet.", lessons: [
            S("w1l1", "Hello, voice", "Hum any easy note and keep it going. There are no wrong notes here.",
              [.init(.freeNote, 0), .init(.freeNote, 1)]),
            S("w1l2", "Keep it going", "Make each hum last a little longer, without wobbling.",
              [.init(.freeNote, 1), .init(.freeNote, 2), .init(.freeNote, 0)]),
            S("w1l5", "Steady hum", "Long, even hums. Breathe in low before each one.",
              [.init(.freeNote, 2), .init(.freeNote, 2), .init(.freeNote, 1)]),
            S("w1l3", "Gentle sirens", "Slide up and down like a siren and follow the line.",
              [.init(.freeNote, 0), .init(.slide, 0), .init(.slide, 1)]),
            S("w1l6", "Siren practice", "More sirens. Keep the slide smooth, with no steps.",
              [.init(.slide, 1), .init(.slide, 0), .init(.freeNote, 1), .init(.slide, 1)]),
            S("w1l4", "Warm-up check", "Show steady hums and smooth slides to finish the unit.",
              [.init(.freeNote, 2), .init(.slide, 1), .init(.freeNote, 1), .init(.slide, 0)], checkpoint: true),
        ]),
        LessonUnit(id: 2, title: "Echo", subtitle: "Hear one note, sing it back. Close counts for now.", lessons: [
            S("w2l1", "Copy me", "Listen to one note and sing it back. Close is good enough.",
              [.init(.matchNote, 0), .init(.freeNote, 0), .init(.matchNote, 0)]),
            S("w2l2", "A bit lower", "Echo notes a little lower in your range. Relax your throat.",
              [.init(.matchNote, 1), .init(.matchNote, 0), .init(.matchNote, 1)]),
            S("w2l5", "Echo again", "Repeat the echoes. The more you do, the faster your ear locks on.",
              [.init(.matchNote, 0), .init(.matchNote, 1), .init(.matchNote, 0), .init(.matchNote, 1)]),
            S("w2l3", "A bit higher", "Echo notes a little higher. Stay light and don't push.",
              [.init(.matchNote, 2), .init(.matchNote, 0), .init(.matchNote, 2)]),
            S("w2l6", "Low and high", "Mix low and high echoes. Listen first, then sing.",
              [.init(.matchNote, 1), .init(.matchNote, 2), .init(.matchNote, 0), .init(.matchNote, 2)]),
            S("w2l4", "Echo check", "Echo low, middle and high notes, then hold one steady.",
              [.init(.matchNote, 1), .init(.matchNote, 2), .init(.matchNote, 0), .init(.holdNote, 0)], checkpoint: true),
        ]),
        LessonUnit(id: 3, title: "Little Steps", subtitle: "Hold notes steady and take your first small moves.", lessons: [
            S("w3l1", "Short holds", "Sing a note and keep it as flat as a ruler.",
              [.init(.holdNote, 0), .init(.matchNote, 3), .init(.holdNote, 1)]),
            S("w3l5", "Hold it", "More holds. Steady air makes a steady note.",
              [.init(.holdNote, 1), .init(.holdNote, 0), .init(.holdNote, 2)]),
            S("w3l2", "One step up", "Step from one note to the next one up.",
              [.init(.interval, 0), .init(.matchNote, 4), .init(.interval, 0)]),
            S("w3l3", "Step and back", "Step up, then come back home to the first note.",
              [.init(.interval, 1), .init(.interval, 4), .init(.slide, 3)]),
            S("w3l6", "Small moves", "Mix holds and small steps until they feel easy.",
              [.init(.interval, 0), .init(.holdNote, 2), .init(.interval, 4), .init(.interval, 1)]),
            S("w3l4", "Steps check", "Holds and small steps together.",
              [.init(.interval, 0), .init(.holdNote, 2), .init(.interval, 1), .init(.matchNote, 2)], checkpoint: true),
        ]),
        LessonUnit(id: 4, title: "First Notes", subtitle: "Exact notes now: stricter scoring, same simple tasks.", lessons: [
            L("u1l1", "Find the note", "Like Echo, but scored strictly. Aim for the middle of the bar.",
              [.init(.matchNote, 0), .init(.matchNote, 1), .init(.matchNote, 2)]),
            L("u1l2", "Steady does it", "Hold notes longer and keep them on the line.",
              [.init(.holdNote, 0), .init(.matchNote, 3), .init(.holdNote, 1)]),
            L("u1l5", "Match marathon", "Four echoes across your whole comfortable zone.",
              [.init(.matchNote, 3), .init(.matchNote, 4), .init(.matchNote, 0), .init(.matchNote, 2)]),
            L("u1l3", "Sirens", "Wider slides across your comfortable zone.",
              [.init(.slide, 0), .init(.slide, 1), .init(.matchNote, 4)]),
            L("u1l6", "Long holds", "Three long holds. Keep the line flat right to the end.",
              [.init(.holdNote, 2), .init(.holdNote, 3), .init(.holdNote, 4)]),
            L("u1l4", "Checkpoint", "Holds, slides and echoes, scored strictly.",
              [.init(.holdNote, 2), .init(.slide, 2), .init(.matchNote, 1), .init(.holdNote, 3)], checkpoint: true),
        ]),
        LessonUnit(id: 5, title: "Steps & Leaps", subtitle: "Jump between notes and land them cleanly.", lessons: [
            L("u2l1", "Small steps", "Small intervals. Land each note straight away.",
              [.init(.interval, 0), .init(.interval, 1), .init(.interval, 4)]),
            L("u2l2", "Bigger jumps", "Fourths and fifths. Hear the jump in your head before you sing it.",
              [.init(.interval, 2), .init(.interval, 3), .init(.holdNote, 4)]),
            L("u2l5", "Jump practice", "Repeat the jumps until they feel automatic.",
              [.init(.interval, 3), .init(.interval, 2), .init(.interval, 1), .init(.interval, 4)]),
            L("u2l3", "Five notes", "Walk up five notes, one step at a time.",
              [.init(.fiveNoteScale, 0), .init(.fiveNoteScale, 1), .init(.interval, 5)]),
            L("u2l6", "Up and down five", "Five notes up and back down again.",
              [.init(.fiveNoteScale, 2), .init(.fiveNoteScale, 3), .init(.interval, 5)]),
            L("u2l4", "Checkpoint", "Scales and jumps together.",
              [.init(.fiveNoteScale, 2), .init(.interval, 6), .init(.slide, 3), .init(.fiveNoteScale, 3)], checkpoint: true),
        ]),
        LessonUnit(id: 6, title: "Scales & Arpeggios", subtitle: "Full octave scales and chord shapes.", lessons: [
            L("u3l1", "The full scale", "Do-re-mi all the way up the octave.",
              [.init(.fullScale, 0), .init(.fiveNoteScale, 3), .init(.fullScale, 0)]),
            L("u3l2", "Chord jumps", "Jump between the notes of a chord.",
              [.init(.arpeggio, 2), .init(.arpeggio, 0), .init(.arpeggio, 1)]),
            L("u3l5", "Scale practice", "Up and back down the scale, evenly.",
              [.init(.fullScale, 1), .init(.fullScale, 0), .init(.fiveNoteScale, 2)]),
            L("u3l3", "Up and back", "Long scales, chord jumps and a full octave leap.",
              [.init(.fullScale, 1), .init(.arpeggio, 3), .init(.interval, 6)]),
            L("u3l6", "Minor colours", "Minor scales and chords: a darker sound.",
              [.init(.fullScale, 2), .init(.arpeggio, 1), .init(.fiveNoteScale, 1)]),
            L("u3l4", "Checkpoint", "Scales and arpeggios, major and minor.",
              [.init(.fullScale, 2), .init(.arpeggio, 1), .init(.fullScale, 1), .init(.arpeggio, 3)], checkpoint: true),
        ]),
        LessonUnit(id: 7, title: "Melodies", subtitle: "Sing short phrases back from memory.", lessons: [
            L("u4l1", "First phrases", "Listen to the whole phrase, then sing it back.",
              [.init(.melody, 0), .init(.melody, 1)]),
            L("u4l2", "Shapes", "Phrases that rise and fall. Follow the shape.",
              [.init(.melody, 2), .init(.melody, 3), .init(.interval, 3)]),
            L("u4l5", "Phrase practice", "Repeat earlier phrases until they feel natural.",
              [.init(.melody, 0), .init(.melody, 2), .init(.melody, 1)]),
            L("u4l3", "Leaps in tunes", "Melodies with a big jump in them.",
              [.init(.melody, 4), .init(.fullScale, 1), .init(.melody, 0)]),
            L("u4l6", "Phrase mix", "A mix of every phrase so far.",
              [.init(.melody, 3), .init(.melody, 4), .init(.melody, 2)]),
            L("u4l4", "Checkpoint", "Sing four phrases back accurately.",
              [.init(.melody, 1), .init(.melody, 3), .init(.melody, 4), .init(.arpeggio, 0)], checkpoint: true),
        ]),
        LessonUnit(id: 8, title: "Expand Your Range", subtitle: "Gently stretch the edges of your voice.", lessons: [
            L("u5l1", "The edges", "Visit your lowest and highest comfortable notes.",
              [.init(.rangeEdge, 0), .init(.rangeEdge, 1), .init(.holdNote, 2)]),
            L("u5l2", "Reach", "Glide past your comfort zone and come back.",
              [.init(.rangeEdge, 2), .init(.rangeEdge, 3), .init(.slide, 2)]),
            L("u5l5", "Edge holds", "Short, relaxed holds at your edges. Never strain.",
              [.init(.rangeEdge, 1), .init(.rangeEdge, 0), .init(.rangeEdge, 1)]),
            L("u5l3", "Edge scales", "Scales and arpeggios that touch your edges.",
              [.init(.fullScale, 1), .init(.rangeEdge, 1), .init(.arpeggio, 0), .init(.rangeEdge, 0)]),
            L("u5l6", "Big sirens", "Big slides across your whole range.",
              [.init(.slide, 2), .init(.rangeEdge, 2), .init(.slide, 3), .init(.rangeEdge, 3)]),
            L("u5l4", "Final checkpoint", "Everything together, from your edges to full phrases.",
              [.init(.rangeEdge, 2), .init(.melody, 4), .init(.fullScale, 2), .init(.rangeEdge, 3), .init(.arpeggio, 3)], checkpoint: true),
        ]),
    ]

    public static var allLessons: [Lesson] { units.flatMap(\.lessons) }

    public static func lesson(id: String) -> Lesson? { allLessons.first { $0.id == id } }

    /// A lesson is open if it is the first one or the one before it was passed.
    public static func isUnlocked(_ lessonID: String, passed: Set<String>) -> Bool {
        let all = allLessons
        guard let i = all.firstIndex(where: { $0.id == lessonID }) else { return false }
        return i == 0 || passed.contains(all[i - 1].id)
    }

    /// Review lesson built from the user's weakest skills (lowest average score).
    public static func review(weakest kinds: [ExerciseKind], seed: Int) -> Lesson {
        let picks = kinds.isEmpty ? [ExerciseKind.matchNote, .holdNote] : Array(kinds.prefix(3))
        var items: [ExerciseRef] = []
        for (i, k) in picks.enumerated() {
            items.append(.init(k, seed + i))
            if items.count < 4 { items.append(.init(k, seed + i + 2)) }
        }
        return Lesson(id: "review", title: "Practice weak spots", isCheckpoint: false,
                      goal: "A mix of the skills you've scored lowest on. Repetition is how they get easy.",
                      items: Array(items.prefix(4)))
    }

    private static func S(_ id: String, _ title: String, _ goal: String, _ items: [ExerciseRef], checkpoint: Bool = false) -> Lesson {
        Lesson(id: id, title: title, isCheckpoint: checkpoint, goal: goal, items: items, level: .starter)
    }

    private static func L(_ id: String, _ title: String, _ goal: String, _ items: [ExerciseRef], checkpoint: Bool = false) -> Lesson {
        Lesson(id: id, title: title, isCheckpoint: checkpoint, goal: goal, items: items)
    }

    public static func unit(of lessonID: String) -> LessonUnit? {
        units.first { $0.lessons.contains { $0.id == lessonID } }
    }
}
