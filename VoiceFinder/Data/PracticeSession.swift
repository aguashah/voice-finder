import Foundation

/// Tracks lessons in this sitting so we can suggest a breather. It never blocks anything.
@MainActor
final class PracticeSession {
    static let shared = PracticeSession()

    /// Lessons within this window count as one sitting.
    static let window: TimeInterval = 40 * 60
    static let lessonsBeforeNudge = 4
    /// Don't nag: at most one nudge per this interval.
    static let quietPeriod: TimeInterval = 20 * 60

    private var finishes: [Date] = []
    private var lastNudge: Date?

    /// Call when a lesson ends. Returns true if this is a good moment to suggest a break.
    func lessonFinished(now: Date = .now) -> Bool {
        finishes.append(now)
        finishes.removeAll { now.timeIntervalSince($0) > Self.window }
        guard finishes.count >= Self.lessonsBeforeNudge else { return false }
        if let last = lastNudge, now.timeIntervalSince(last) < Self.quietPeriod { return false }
        lastNudge = now
        return true
    }
}
