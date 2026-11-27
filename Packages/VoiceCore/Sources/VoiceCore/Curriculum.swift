import Foundation

public struct Lesson: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let isCheckpoint: Bool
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
        LessonUnit(id: 1, title: "Warm Up", subtitle: "Just make some sound", lessons: [
            S("w1l1", "Hello, voice", [.init(.freeNote, 0), .init(.freeNote, 1)]),
            S("w1l2", "Keep it going", [.init(.freeNote, 1), .init(.freeNote, 2), .init(.freeNote, 0)]),
            S("w1l3", "Gentle sirens", [.init(.freeNote, 0), .init(.slide, 0), .init(.slide, 1)]),
            S("w1l4", "Warm-up check", [.init(.freeNote, 2), .init(.slide, 1), .init(.freeNote, 1)], checkpoint: true),
        ]),
        LessonUnit(id: 2, title: "Echo", subtitle: "Copy one note at a time", lessons: [
            S("w2l1", "Copy me", [.init(.matchNote, 0), .init(.freeNote, 0), .init(.matchNote, 0)]),
            S("w2l2", "A bit lower", [.init(.matchNote, 1), .init(.matchNote, 0), .init(.matchNote, 1)]),
            S("w2l3", "A bit higher", [.init(.matchNote, 2), .init(.matchNote, 0), .init(.matchNote, 2)]),
            S("w2l4", "Echo check", [.init(.matchNote, 1), .init(.matchNote, 2), .init(.matchNote, 0), .init(.holdNote, 0)], checkpoint: true),
        ]),
        LessonUnit(id: 3, title: "Little Steps", subtitle: "Short holds and tiny moves", lessons: [
            S("w3l1", "Short holds", [.init(.holdNote, 0), .init(.matchNote, 3), .init(.holdNote, 1)]),
            S("w3l2", "One step up", [.init(.interval, 0), .init(.matchNote, 4), .init(.interval, 0)]),
            S("w3l3", "Step and back", [.init(.interval, 1), .init(.interval, 4), .init(.slide, 3)]),
            S("w3l4", "Steps check", [.init(.interval, 0), .init(.holdNote, 2), .init(.interval, 1), .init(.matchNote, 2)], checkpoint: true),
        ]),
        LessonUnit(id: 4, title: "First Notes", subtitle: "Match and hold single notes", lessons: [
            L("u1l1", "Find the note", [.init(.matchNote, 0), .init(.matchNote, 1), .init(.matchNote, 2)]),
            L("u1l2", "Steady does it", [.init(.holdNote, 0), .init(.matchNote, 3), .init(.holdNote, 1)]),
            L("u1l3", "Sirens", [.init(.slide, 0), .init(.slide, 1), .init(.matchNote, 4)]),
            L("u1l4", "Checkpoint", [.init(.holdNote, 2), .init(.slide, 2), .init(.matchNote, 1), .init(.holdNote, 3)], checkpoint: true),
        ]),
        LessonUnit(id: 5, title: "Steps & Leaps", subtitle: "Intervals and 5-note scales", lessons: [
            L("u2l1", "Small steps", [.init(.interval, 0), .init(.interval, 1), .init(.interval, 4)]),
            L("u2l2", "Bigger jumps", [.init(.interval, 2), .init(.interval, 3), .init(.holdNote, 4)]),
            L("u2l3", "Five notes", [.init(.fiveNoteScale, 0), .init(.fiveNoteScale, 1), .init(.interval, 5)]),
            L("u2l4", "Checkpoint", [.init(.fiveNoteScale, 2), .init(.interval, 6), .init(.slide, 3), .init(.fiveNoteScale, 3)], checkpoint: true),
        ]),
        LessonUnit(id: 6, title: "Scales & Arpeggios", subtitle: "Octave scales and chord shapes", lessons: [
            L("u3l1", "The full scale", [.init(.fullScale, 0), .init(.fiveNoteScale, 3), .init(.fullScale, 0)]),
            L("u3l2", "Chord jumps", [.init(.arpeggio, 2), .init(.arpeggio, 0), .init(.arpeggio, 1)]),
            L("u3l3", "Up and back", [.init(.fullScale, 1), .init(.arpeggio, 3), .init(.interval, 6)]),
            L("u3l4", "Checkpoint", [.init(.fullScale, 2), .init(.arpeggio, 1), .init(.fullScale, 1), .init(.arpeggio, 3)], checkpoint: true),
        ]),
        LessonUnit(id: 7, title: "Melodies", subtitle: "Short phrases to sing back", lessons: [
            L("u4l1", "First phrases", [.init(.melody, 0), .init(.melody, 1)]),
            L("u4l2", "Shapes", [.init(.melody, 2), .init(.melody, 3), .init(.interval, 3)]),
            L("u4l3", "Leaps in tunes", [.init(.melody, 4), .init(.fullScale, 1), .init(.melody, 0)]),
            L("u4l4", "Checkpoint", [.init(.melody, 1), .init(.melody, 3), .init(.melody, 4), .init(.arpeggio, 0)], checkpoint: true),
        ]),
        LessonUnit(id: 8, title: "Expand Your Range", subtitle: "Gently widen the edges", lessons: [
            L("u5l1", "The edges", [.init(.rangeEdge, 0), .init(.rangeEdge, 1), .init(.holdNote, 2)]),
            L("u5l2", "Reach", [.init(.rangeEdge, 2), .init(.rangeEdge, 3), .init(.slide, 2)]),
            L("u5l3", "Edge scales", [.init(.fullScale, 1), .init(.rangeEdge, 1), .init(.arpeggio, 0), .init(.rangeEdge, 0)]),
            L("u5l4", "Final checkpoint", [.init(.rangeEdge, 2), .init(.melody, 4), .init(.fullScale, 2), .init(.rangeEdge, 3), .init(.arpeggio, 3)], checkpoint: true),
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
        return Lesson(id: "review", title: "Practice weak spots", isCheckpoint: false, items: Array(items.prefix(4)))
    }

    private static func S(_ id: String, _ title: String, _ items: [ExerciseRef], checkpoint: Bool = false) -> Lesson {
        Lesson(id: id, title: title, isCheckpoint: checkpoint, items: items, level: .starter)
    }

    private static func L(_ id: String, _ title: String, _ items: [ExerciseRef], checkpoint: Bool = false) -> Lesson {
        Lesson(id: id, title: title, isCheckpoint: checkpoint, items: items)
    }
}
