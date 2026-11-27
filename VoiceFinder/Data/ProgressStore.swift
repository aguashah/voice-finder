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
    var rankBefore: Rank = .forXP(0)
    var rankAfter: Rank = .forXP(0)
    var promoted: Bool { rankAfter.level > rankBefore.level }
    var newTier: Bool { rankAfter.tier > rankBefore.tier }
}

@MainActor
enum ProgressStore {
    // MARK: Profiles

    static func allProfiles(_ ctx: ModelContext) -> [UserProfile] {
        (try? ctx.fetch(FetchDescriptor<UserProfile>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    }

    /// The person currently singing. Creates an unnamed one on first launch.
    static func profile(_ ctx: ModelContext) -> UserProfile {
        let all = allProfiles(ctx)
        if let p = all.first(where: \.isActive) { return p }
        if let p = all.first { p.isActive = true; try? ctx.save(); return p }
        let p = UserProfile()
        p.isActive = true
        ctx.insert(p)
        try? ctx.save()
        return p
    }

    static func switchTo(_ p: UserProfile, _ ctx: ModelContext) {
        for other in allProfiles(ctx) { other.isActive = other === p }
        try? ctx.save()
    }

    @discardableResult
    static func addProfile(named name: String, _ ctx: ModelContext) -> UserProfile {
        let p = UserProfile(name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        p.colorIndex = allProfiles(ctx).count
        ctx.insert(p)
        switchTo(p, ctx)
        return p
    }

    /// Deletes a person and everything they recorded. Never deletes the last one.
    static func delete(_ p: UserProfile, _ ctx: ModelContext) {
        let all = allProfiles(ctx)
        guard all.count > 1 else { return }
        let wasActive = p.isActive
        ctx.delete(p)
        if wasActive, let next = all.first(where: { $0 !== p }) { next.isActive = true }
        try? ctx.save()
    }

    /// Data saved before profiles existed belongs to the first person.
    static func adoptOrphans(_ ctx: ModelContext) {
        let owner = profile(ctx)
        var changed = false
        for r in (try? ctx.fetch(FetchDescriptor<VoiceResult>())) ?? [] where r.owner == nil { r.owner = owner; changed = true }
        for r in (try? ctx.fetch(FetchDescriptor<LessonRecord>())) ?? [] where r.owner == nil { r.owner = owner; changed = true }
        for r in (try? ctx.fetch(FetchDescriptor<SkillStat>())) ?? [] where r.owner == nil { r.owner = owner; changed = true }
        if changed { try? ctx.save() }
    }

    /// Let the app's colours catch up with the active person's rank (call when no lesson is on screen).
    static func syncTheme(_ ctx: ModelContext) {
        let p = profile(ctx)
        if p.themeTierRaw != p.rank.tier.rawValue {
            p.themeTierRaw = p.rank.tier.rawValue
            try? ctx.save()
        }
    }

    // MARK: Voice + lessons (always for the active person)

    static func latestVoice(_ ctx: ModelContext) -> VoiceResult? { profile(ctx).latestVoice }

    @discardableResult
    static func saveVoice(_ p: VoiceProfile, _ ctx: ModelContext) -> VoiceResult {
        let r = VoiceResult(profile: p, estimate: VoiceAnalysis.estimateType(p))
        ctx.insert(r)
        r.owner = profile(ctx)
        try? ctx.save()
        return r
    }

    static func record(lesson: Lesson, results: [(ExerciseKind, Int)], _ ctx: ModelContext) -> LessonOutcome {
        let avg = results.isEmpty ? 0 : results.map(\.1).reduce(0, +) / results.count
        let passed = avg >= lesson.passThreshold
        let user = profile(ctx)

        var isNewBest = false
        if lesson.id != "review" {
            let rec = user.records.first { $0.lessonID == lesson.id }
                ?? { let r = LessonRecord(lessonID: lesson.id); ctx.insert(r); r.owner = user; return r }()
            isNewBest = avg > rec.bestScore && rec.attempts > 0
            rec.attempts += 1
            rec.lastScore = avg
            rec.bestScore = max(rec.bestScore, avg)
            rec.lastPlayed = .now
            if passed && !rec.passed { rec.passed = true; user.lessonsCompleted += 1 }
        }

        for (kind, score) in results {
            let stat = user.skills.first { $0.kindRaw == kind.rawValue }
                ?? { let s = SkillStat(kind: kind); ctx.insert(s); s.owner = user; return s }()
            stat.average = stat.count == 0 ? Double(score) : stat.average * 0.7 + Double(score) * 0.3
            stat.count += 1
        }

        let before = user.currentStreak
        user.streak = Streak.updated(streak: user.streak, lastDay: user.lastPracticeDay, now: .now)
        user.bestStreak = max(user.bestStreak, user.streak)
        user.lastPracticeDay = .now
        let xp = Scoring.xp(forLessonScore: avg, passed: passed)
        let rankBefore = user.rank
        user.xp += xp
        try? ctx.save()
        return LessonOutcome(lesson: lesson, average: avg, passed: passed, xpGained: xp,
                             streakBefore: before, streakAfter: user.streak, isNewBest: isNewBest,
                             rankBefore: rankBefore, rankAfter: user.rank)
    }

    static func weakestKinds(_ user: UserProfile) -> [ExerciseKind] {
        user.skills.filter { $0.count >= 1 }.sorted { $0.average < $1.average }.compactMap(\.kind)
    }

    static func resetProgress(_ ctx: ModelContext) {
        let p = profile(ctx)
        for r in p.records { ctx.delete(r) }
        for s in p.skills { ctx.delete(s) }
        p.xp = 0; p.streak = 0; p.bestStreak = 0; p.lastPracticeDay = nil; p.lessonsCompleted = 0; p.themeTierRaw = 0
        try? ctx.save()
    }

    #if DEBUG
    /// `-demoData` launch argument: realistic sample data for screenshots and UI work.
    static func seedDemo(_ ctx: ModelContext) {
        try? ctx.delete(model: UserProfile.self)
        try? ctx.delete(model: VoiceResult.self)
        try? ctx.delete(model: LessonRecord.self)
        try? ctx.delete(model: SkillStat.self)
        let p = UserProfile(name: "Alex")
        p.isActive = true
        ctx.insert(p)
        ctx.insert(UserProfile(name: "Sam"))
        let cal = Calendar.current
        let older = VoiceAnalysis.makeProfile(speakingHz: 112, comfortable: 51, lowest: 44, highest: 63)
        let r1 = VoiceResult(profile: older, estimate: VoiceAnalysis.estimateType(older),
                             date: cal.date(byAdding: .day, value: -12, to: .now)!)
        ctx.insert(r1); r1.owner = p
        let now = VoiceAnalysis.makeProfile(speakingHz: 110, comfortable: 52, lowest: 43, highest: 66)
        let r2 = VoiceResult(profile: now, estimate: VoiceAnalysis.estimateType(now))
        ctx.insert(r2); r2.owner = p
        let done = Curriculum.allLessons.prefix(13).map(\.id).enumerated().map { ($1, [92, 84, 78, 81, 74][$0 % 5]) }
        for (id, s) in done {
            let r = LessonRecord(lessonID: id); r.bestScore = s; r.lastScore = s; r.passed = true; r.attempts = 1
            ctx.insert(r); r.owner = p
        }
        for (k, a) in [(ExerciseKind.matchNote, 88.0), (.holdNote, 80), (.slide, 66), (.interval, 61)] {
            let s = SkillStat(kind: k); s.average = a; s.count = 3; ctx.insert(s); s.owner = p
        }
        p.hasOnboarded = true; p.xp = Int(DebugArgs.value("-demoXP") ?? "") ?? 315; p.streak = 6; p.bestStreak = 9; p.lessonsCompleted = 13; p.themeTierRaw = p.rank.tier.rawValue
        p.lastPracticeDay = cal.date(byAdding: .day, value: -1, to: .now)
        try? ctx.save()
    }
    #endif
}
