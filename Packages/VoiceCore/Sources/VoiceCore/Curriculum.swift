import Foundation

public struct Lesson: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let isCheckpoint: Bool
    public let items: [ExerciseRef]
    public var passThreshold: Int { isCheckpoint ? 75 : 70 }

    public func exercises(for profile: VoiceProfile) -> [Exercise] {
        items.map { ExerciseFactory.make($0, profile: profile) }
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
        LessonUnit(id: 1, title: "First Notes", subtitle: "Match and hold single notes", lessons: [
            L("u1l1", "Find the note", [.init(.matchNote, 0), .init(.matchNote, 1), .init(.matchNote, 2)]),
            L("u1l2", "Steady does it", [.init(.holdNote, 0), .init(.matchNote, 3), .init(.holdNote, 1)]),
            L("u1l3", "Sirens", [.init(.slide, 0), .init(.slide, 1), .init(.matchNote, 4)]),
            L("u1l4", "Checkpoint", [.init(.holdNote, 2), .init(.slide, 2), .init(.matchNote, 1), .init(.holdNote, 3)], checkpoint: true),
        ]),
        LessonUnit(id: 2, title: "Steps & Leaps", subtitle: "Intervals and 5-note scales", lessons: [
            L("u2l1", "Small steps", [.init(.interval, 0), .init(.interval, 1), .init(.interval, 4)]),
            L("u2l2", "Bigger jumps", [.init(.interval, 2), .init(.interval, 3), .init(.holdNote, 4)]),
            L("u2l3", "Five notes", [.init(.fiveNoteScale, 0), .init(.fiveNoteScale, 1), .init(.interval, 5)]),
            L("u2l4", "Checkpoint", [.init(.fiveNoteScale, 2), .init(.interval, 6), .init(.slide, 3), .init(.fiveNoteScale, 3)], checkpoint: true),
        ]),
        LessonUnit(id: 3, title: "Scales & Arpeggios", subtitle: "Octave scales and chord shapes", lessons: [
            L("u3l1", "The full scale", [.init(.fullScale, 0), .init(.fiveNoteScale, 3), .init(.fullScale, 0)]),
            L("u3l2", "Chord jumps", [.init(.arpeggio, 2), .init(.arpeggio, 0), .init(.arpeggio, 1)]),
            L("u3l3", "Up and back", [.init(.fullScale, 1), .init(.arpeggio, 3), .init(.interval, 6)]),
            L("u3l4", "Checkpoint", [.init(.fullScale, 2), .init(.arpeggio, 1), .init(.fullScale, 1), .init(.arpeggio, 3)], checkpoint: true),
        ]),
        LessonUnit(id: 4, title: "Melodies", subtitle: "Short phrases to sing back", lessons: [
            L("u4l1", "First phrases", [.init(.melody, 0), .init(.melody, 1)]),
            L("u4l2", "Shapes", [.init(.melody, 2), .init(.melody, 3), .init(.interval, 3)]),
            L("u4l3", "Leaps in tunes", [.init(.melody, 4), .init(.fullScale, 1), .init(.melody, 0)]),
            L("u4l4", "Checkpoint", [.init(.melody, 1), .init(.melody, 3), .init(.melody, 4), .init(.arpeggio, 0)], checkpoint: true),
        ]),
        LessonUnit(id: 5, title: "Expand Your Range", subtitle: "Gently widen the edges", lessons: [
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

    private static func L(_ id: String, _ title: String, _ items: [ExerciseRef], checkpoint: Bool = false) -> Lesson {
        Lesson(id: id, title: title, isCheckpoint: checkpoint, items: items)
    }
}
