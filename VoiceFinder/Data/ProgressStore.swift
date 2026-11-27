import Foundation
import SwiftData
import VoiceCore

struct LessonOutcome {
    let lesson: Lesson
    let average: Int
    let passed: Bool
    let xpGained: Int
    let streakBefore: Int
    let streakAfter: Int
    let isNewBest: Bool
}

@MainActor
enum ProgressStore {
    static func profile(_ ctx: ModelContext) -> UserProfile {
        if let p = try? ctx.fetch(FetchDescriptor<UserProfile>()).first { return p }
        let p = UserProfile()
        ctx.insert(p)
        try? ctx.save()
        return p
    }

    static func latestVoice(_ ctx: ModelContext) -> VoiceResult? {
        var d = FetchDescriptor<VoiceResult>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        d.fetchLimit = 1
        return try? ctx.fetch(d).first
    }

    @discardableResult
    static func saveVoice(_ p: VoiceProfile, _ ctx: ModelContext) -> VoiceResult {
        let r = VoiceResult(profile: p, estimate: VoiceAnalysis.estimateType(p))
        ctx.insert(r)
        profile(ctx).hasOnboarded = true
        try? ctx.save()
        return r
    }

    static func record(lesson: Lesson, results: [(ExerciseKind, Int)], _ ctx: ModelContext) -> LessonOutcome {
        let avg = results.isEmpty ? 0 : results.map(\.1).reduce(0, +) / results.count
        let passed = avg >= lesson.passThreshold
        let user = profile(ctx)

        var isNewBest = false
        if lesson.id != "review" {
            let id = lesson.id
            let rec = (try? ctx.fetch(FetchDescriptor<LessonRecord>(predicate: #Predicate { $0.lessonID == id })).first)
                ?? { let r = LessonRecord(lessonID: id); ctx.insert(r); return r }()
            isNewBest = avg > rec.bestScore && rec.attempts > 0
            rec.attempts += 1
            rec.lastScore = avg
            rec.bestScore = max(rec.bestScore, avg)
            rec.lastPlayed = .now
            if passed && !rec.passed { rec.passed = true; user.lessonsCompleted += 1 }
        }

        for (kind, score) in results {
            let raw = kind.rawValue
            let stat = (try? ctx.fetch(FetchDescriptor<SkillStat>(predicate: #Predicate { $0.kindRaw == raw })).first)
                ?? { let s = SkillStat(kind: kind); ctx.insert(s); return s }()
            stat.average = stat.count == 0 ? Double(score) : stat.average * 0.7 + Double(score) * 0.3
            stat.count += 1
        }

        let before = user.currentStreak
        user.streak = Streak.updated(streak: user.streak, lastDay: user.lastPracticeDay, now: .now)
        user.bestStreak = max(user.bestStreak, user.streak)
        user.lastPracticeDay = .now
        let xp = Scoring.xp(forLessonScore: avg, passed: passed)
        user.xp += xp
        try? ctx.save()
        return LessonOutcome(lesson: lesson, average: avg, passed: passed, xpGained: xp,
                             streakBefore: before, streakAfter: user.streak, isNewBest: isNewBest)
    }

    static func weakestKinds(_ ctx: ModelContext) -> [ExerciseKind] {
        let stats = (try? ctx.fetch(FetchDescriptor<SkillStat>())) ?? []
        return stats.filter { $0.count >= 1 }.sorted { $0.average < $1.average }.compactMap(\.kind)
    }

    static func resetProgress(_ ctx: ModelContext) {
        try? ctx.delete(model: LessonRecord.self)
        try? ctx.delete(model: SkillStat.self)
        let p = profile(ctx)
        p.xp = 0; p.streak = 0; p.bestStreak = 0; p.lastPracticeDay = nil; p.lessonsCompleted = 0
        try? ctx.save()
    }

    static func resetEverything(_ ctx: ModelContext) {
        resetProgress(ctx)
        try? ctx.delete(model: VoiceResult.self)
        profile(ctx).hasOnboarded = false
        try? ctx.save()
    }

    #if DEBUG
    /// `-demoData` launch argument: realistic sample data for screenshots and UI work.
    static func seedDemo(_ ctx: ModelContext) {
        resetEverything(ctx)
        let cal = Calendar.current
        let older = VoiceAnalysis.makeProfile(speakingHz: 112, comfortable: 51, lowest: 44, highest: 63)
        ctx.insert(VoiceResult(profile: older, estimate: VoiceAnalysis.estimateType(older),
                               date: cal.date(byAdding: .day, value: -12, to: .now)!))
        let now = VoiceAnalysis.makeProfile(speakingHz: 110, comfortable: 52, lowest: 43, highest: 66)
        ctx.insert(VoiceResult(profile: now, estimate: VoiceAnalysis.estimateType(now)))
        let done: [(String, Int)] = [("u1l1", 92), ("u1l2", 84), ("u1l3", 78), ("u1l4", 81), ("u2l1", 74)]
        for (id, s) in done {
            let r = LessonRecord(lessonID: id); r.bestScore = s; r.lastScore = s; r.passed = true; r.attempts = 1
            ctx.insert(r)
        }
        for (k, a) in [(ExerciseKind.matchNote, 88.0), (.holdNote, 80), (.slide, 66), (.interval, 61)] {
            let s = SkillStat(kind: k); s.average = a; s.count = 3; ctx.insert(s)
        }
        let p = profile(ctx)
        p.hasOnboarded = true; p.xp = 135; p.streak = 6; p.bestStreak = 9; p.lessonsCompleted = 5
        p.lastPracticeDay = cal.date(byAdding: .day, value: -1, to: .now)
        try? ctx.save()
    }
    #endif
}
