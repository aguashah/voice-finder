import Foundation
import SwiftData
import VoiceCore

/// One singer. Everyone on the phone gets their own range, progress and stats.
@Model
final class UserProfile {
    var name: String = ""
    var isActive: Bool = false
    var colorIndex: Int = 0
    var createdAt: Date = Date()
    var hasOnboarded: Bool = false
    var xp: Int = 0
    var streak: Int = 0
    var bestStreak: Int = 0
    var lastPracticeDay: Date?
    var lessonsCompleted: Int = 0
    /// Tier whose colours the app currently wears. Catches up with `rank` once a lesson closes,
    /// so a promotion never yanks the screen away mid-celebration.
    var themeTierRaw: Int = 0

    @Relationship(deleteRule: .cascade, inverse: \VoiceResult.owner) var voiceResults: [VoiceResult]? = []
    @Relationship(deleteRule: .cascade, inverse: \LessonRecord.owner) var lessonRecords: [LessonRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \SkillStat.owner) var skillStats: [SkillStat]? = []

    init(name: String = "") { self.name = name }

    var results: [VoiceResult] { (voiceResults ?? []).sorted { $0.date > $1.date } }
    var latestVoice: VoiceResult? { results.first }
    var records: [LessonRecord] { lessonRecords ?? [] }
    var skills: [SkillStat] { skillStats ?? [] }
    var passedLessons: Set<String> { Set(records.filter(\.passed).map(\.lessonID)) }
    var rank: Rank { Rank.forXP(xp) }
    var themeTier: Tier { Tier(rawValue: themeTierRaw) ?? .beginner }
    var initial: String { name.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "?" }

    var currentStreak: Int { Streak.current(streak: streak, lastDay: lastPracticeDay, now: .now) }
    var practisedToday: Bool { lastPracticeDay.map { Calendar.current.isDateInToday($0) } ?? false }
}

@Model
final class VoiceResult {
    var date: Date = Date()
    var lowest: Int = 48
    var highest: Int = 67
    var tessituraLow: Int = 52
    var tessituraHigh: Int = 62
    var speakingHz: Double?
    var comfortable: Int?
    var voiceTypeRaw: String = VoiceType.baritone.rawValue
    var runnerUpRaw: String = VoiceType.tenor.rawValue
    var confidenceRaw: String = "leaning"
    var owner: UserProfile?

    init(profile p: VoiceProfile, estimate e: VoiceTypeEstimate, date: Date = .now) {
        self.date = date
        lowest = p.lowest; highest = p.highest
        tessituraLow = p.tessituraLow; tessituraHigh = p.tessituraHigh
        speakingHz = p.speakingHz; comfortable = p.comfortable
        voiceTypeRaw = e.type.rawValue
        runnerUpRaw = e.runnerUp.rawValue
        confidenceRaw = e.confidence.rawValue
    }

    var profile: VoiceProfile {
        VoiceProfile(lowest: lowest, highest: highest, tessituraLow: tessituraLow, tessituraHigh: tessituraHigh,
                     speakingHz: speakingHz, comfortable: comfortable)
    }
    var voiceType: VoiceType { VoiceType(rawValue: voiceTypeRaw) ?? .baritone }
    var runnerUp: VoiceType { VoiceType(rawValue: runnerUpRaw) ?? .tenor }
    var isLikely: Bool { confidenceRaw == "likely" }
}

@Model
final class LessonRecord {
    var lessonID: String = ""
    var bestScore: Int = 0
    var lastScore: Int = 0
    var passed: Bool = false
    var attempts: Int = 0
    var lastPlayed: Date = Date()
    var owner: UserProfile?

    init(lessonID: String) { self.lessonID = lessonID }
}

/// Running average per exercise kind; the weakest kinds feed review lessons.
@Model
final class SkillStat {
    var kindRaw: String = ""
    var average: Double = 0
    var count: Int = 0
    var owner: UserProfile?

    init(kind: ExerciseKind) { kindRaw = kind.rawValue }

    var kind: ExerciseKind? { ExerciseKind(rawValue: kindRaw) }
}

enum ModelSchema {
    static let all: [any PersistentModel.Type] = [UserProfile.self, VoiceResult.self, LessonRecord.self, SkillStat.self]
}
