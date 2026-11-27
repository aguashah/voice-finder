import XCTest
@testable import VoiceCore

final class VoiceAnalysisTests: XCTestCase {
    func testSustainedExtremeIgnoresGlitch() {
        // Held at 45 (A2) for a while with a single 38 glitch.
        let track: [Double] = [50, 49, 48, 47, 46, 45, 45, 45, 45, 38, 45, 45, 45, 45, 46, 47]
        XCTAssertEqual(VoiceAnalysis.sustainedExtreme(track, lowest: true) ?? 0, 45, accuracy: 0.6)
        XCTAssertNil(VoiceAnalysis.sustainedExtreme([50, 51], lowest: true))
    }

    func testVocalFryIsNotCountedAsLowestNote() throws {
        var gen = SeededGenerator(seed: 11)
        var samples: [VoiceAnalysis.Sample] = []
        // Slide down, hold a clean E2 (40)…
        for m in stride(from: 50.0, through: 40.5, by: -0.5) { samples.append(.init(midi: m, raw: m, confidence: 0.95)) }
        for _ in 0..<20 { let r = 40 + 0.05 * gen.unit(); samples.append(.init(midi: 40, raw: r, confidence: 0.94)) }
        // …then drop into creaky fry around B1 (35): jumpy raw pitch, shaky confidence. The smoother output looks steady.
        for _ in 0..<30 { samples.append(.init(midi: 35, raw: 35 + 1.2 * gen.unit(), confidence: 0.6 + 0.15 * gen.unit())) }
        let r = try XCTUnwrap(VoiceAnalysis.cleanLowest(samples))
        XCTAssertEqual(r.midi, 40, accuracy: 0.5)
        XCTAssertTrue(r.skippedFry)
    }

    func testCleanLowNoteStillCounts() throws {
        // A real, clean low note (even below E2) must not be thrown away.
        let samples = (0..<30).map { i in VoiceAnalysis.Sample(midi: 38, raw: 38 + (i % 2 == 0 ? 0.04 : -0.04), confidence: 0.93) }
        let r = try XCTUnwrap(VoiceAnalysis.cleanLowest(samples))
        XCTAssertEqual(r.midi, 38, accuracy: 0.1)
        XCTAssertFalse(r.skippedFry)
    }

    func testTessituraInsideRange() {
        let t = VoiceAnalysis.tessitura(lowest: 43, highest: 67, comfortable: 52, speakingMidi: 45)
        XCTAssertGreaterThanOrEqual(t.lowerBound, 45)
        XCTAssertLessThanOrEqual(t.upperBound, 65)
        XCTAssertGreaterThanOrEqual(t.count, 8)
        // A G2–G4 baritone's comfortable zone should be roughly C3–C4, not down at the bottom.
        XCTAssertGreaterThanOrEqual(t.lowerBound, 47)
        XCTAssertGreaterThanOrEqual(t.upperBound, 59)
    }

    func testTessituraNarrowRange() {
        let t = VoiceAnalysis.tessitura(lowest: 55, highest: 59, comfortable: nil, speakingMidi: nil)
        XCTAssertEqual(t, 55...59)
    }

    func testVoiceTypes() {
        let baritone = VoiceAnalysis.makeProfile(speakingHz: 110, comfortable: 52, lowest: 43, highest: 66)
        XCTAssertEqual(VoiceAnalysis.estimateType(baritone).type, .baritone)
        let soprano = VoiceAnalysis.makeProfile(speakingHz: 220, comfortable: 69, lowest: 60, highest: 84)
        XCTAssertEqual(VoiceAnalysis.estimateType(soprano).type, .soprano)
        let bass = VoiceAnalysis.makeProfile(speakingHz: 92, comfortable: 48, lowest: 39, highest: 62)
        XCTAssertEqual(VoiceAnalysis.estimateType(bass).type, .bass)
        let alto = VoiceAnalysis.makeProfile(speakingHz: 180, comfortable: 60, lowest: 53, highest: 76)
        XCTAssertEqual(VoiceAnalysis.estimateType(alto).type, .alto)
    }
}

final class ExerciseTests: XCTestCase {
    let profiles = [
        VoiceAnalysis.makeProfile(speakingHz: 100, comfortable: 50, lowest: 40, highest: 64),
        VoiceAnalysis.makeProfile(speakingHz: 210, comfortable: 67, lowest: 58, highest: 82),
        VoiceAnalysis.makeProfile(speakingHz: nil, comfortable: nil, lowest: 52, highest: 66), // narrow
    ]

    func testEveryExerciseStaysInsideUserRange() {
        for p in profiles {
            for lesson in Curriculum.allLessons {
                for ex in lesson.exercises(for: p) {
                    XCTAssertGreaterThanOrEqual(ex.lowestTarget, Double(p.lowest), "\(lesson.id)/\(ex.id) too low")
                    XCTAssertLessThanOrEqual(ex.highestTarget, Double(p.highest), "\(lesson.id)/\(ex.id) too high")
                    XCTAssertGreaterThan(ex.totalDuration, 1)
                }
            }
        }
    }

    func testCurriculumIdsUniqueAndUnlocking() {
        let ids = Curriculum.allLessons.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count)
        XCTAssertTrue(Curriculum.isUnlocked(ids[0], passed: []))
        XCTAssertFalse(Curriculum.isUnlocked(ids[1], passed: []))
        XCTAssertTrue(Curriculum.isUnlocked(ids[1], passed: [ids[0]]))
    }

    func testStarterUnitsComeFirstAndAreGentle() {
        let starters = Curriculum.units.prefix(3).flatMap(\.lessons)
        XCTAssertTrue(starters.allSatisfy { $0.level == .starter })
        XCTAssertEqual(Curriculum.allLessons.first?.items.first?.kind, .freeNote)
        XCTAssertEqual(Curriculum.units.map(\.id), Array(1...Curriculum.units.count))
        let p = profiles[0]
        for l in starters {
            for e in l.exercises(for: p) {
                XCTAssertEqual(e.tolerance, .gentle)
                // Starter notes stay well inside the comfortable zone.
                XCTAssertGreaterThanOrEqual(e.lowestTarget, Double(p.tessituraLow))
                XCTAssertLessThanOrEqual(e.highestTarget, Double(p.tessituraHigh))
            }
        }
    }

    func testEveryUnitHasSixLessonsWithGoals() {
        for u in Curriculum.units {
            XCTAssertEqual(u.lessons.count, 6, "unit \(u.id)")
            XCTAssertTrue(u.lessons.last?.isCheckpoint ?? false)
            XCTAssertTrue(u.lessons.allSatisfy { !$0.goal.isEmpty })
        }
        XCTAssertEqual(Curriculum.unit(of: "u1l5")?.id, 4)
        XCTAssertEqual(Curriculum.units.count, 14)
        XCTAssertEqual(Curriculum.allLessons.count, 84)
    }

    func testNewVariantsAreDistinct() {
        let p = profiles[0]
        let fast = ExerciseFactory.make(.init(.fullScale, 3), profile: p)
        let slow = ExerciseFactory.make(.init(.fullScale, 0), profile: p)
        XCTAssertLessThan(fast.totalDuration, slow.totalDuration)
        XCTAssertTrue(fast.title.hasPrefix("Fast"))
        XCTAssertEqual(ExerciseFactory.make(.init(.interval, 9), profile: p).title, "Major 7th")
        XCTAssertGreaterThan(ExerciseFactory.make(.init(.holdNote, 7), profile: p).totalDuration, 10)
        XCTAssertEqual(ExerciseFactory.make(.init(.melody, 9), profile: p).title, "The long road")
        // Old variants keep their meaning (progress and reviews rely on it).
        XCTAssertEqual(ExerciseFactory.make(.init(.interval, 6), profile: p).title, "Octave")
        XCTAssertEqual(ExerciseFactory.make(.init(.fiveNoteScale, 1), profile: p).title, "Minor 5-note scale")
    }

    func testHoldsAreLonger() {
        let e = ExerciseFactory.make(.init(.matchNote, 0), profile: profiles[0])
        XCTAssertEqual(e.totalDuration, 2.5 * ExerciseFactory.holdFactor, accuracy: 1e-9)
    }

    func testReviewLesson() {
        let l = Curriculum.review(weakest: [.slide, .interval], seed: 1)
        XCTAssertEqual(l.items.count, 4)
        XCTAssertEqual(Set(l.items.map(\.kind)), [.slide, .interval])
    }
}

final class ScoringTests: XCTestCase {
    let steps = [ExerciseStep(57, 2)]

    func frames(_ f: (Double) -> Double?) -> [PitchFrame] {
        stride(from: 0.0, to: 2.0, by: 1 / 30).map { PitchFrame(t: $0, midi: f($0)) }
    }

    func testPerfectAndOff() {
        XCTAssertEqual(Scoring.score(frames: frames { _ in 57 }, steps: steps, kind: .matchNote).overall, 100)
        XCTAssertEqual(Scoring.score(frames: frames { _ in 58.5 }, steps: steps, kind: .matchNote).overall, 0)
        XCTAssertEqual(Scoring.score(frames: frames { _ in nil }, steps: steps, kind: .matchNote).overall, 0)
        // Standard: full credit to 20¢, zero at 120¢ → 70¢ off is half credit.
        let half = Scoring.score(frames: frames { _ in 57.7 }, steps: steps, kind: .matchNote)
        XCTAssertEqual(half.accuracy, 50, accuracy: 2)
        XCTAssertEqual(half.meanCents ?? 0, 70, accuracy: 0.1)
    }

    func testLateStartForgiven() {
        // Silent for the first second, then spot on: shouldn't be punished for reacting slowly.
        let f = stride(from: 0.0, to: 3.2, by: 1 / 30).map { PitchFrame(t: $0, midi: $0 < 1 ? nil : 57) }
        XCTAssertGreaterThanOrEqual(Scoring.score(frames: f, steps: steps, kind: .matchNote).overall, 95)
    }

    func testOctaveAwayStillCounts() {
        let low = Scoring.score(frames: frames { _ in 45 }, steps: steps, kind: .matchNote)
        XCTAssertEqual(low.overall, 90)
        XCTAssertEqual(low.octaveShift, -1)
        let gentle = Scoring.score(frames: frames { _ in 69 }, steps: steps, kind: .matchNote, tolerance: .gentle)
        XCTAssertEqual(gentle.overall, 100)
        XCTAssertEqual(gentle.octaveShift, 1)
        // A fifth off is not an octave error.
        XCTAssertEqual(Scoring.score(frames: frames { _ in 50 }, steps: steps, kind: .matchNote).overall, 0)
    }

    func testGentleIsKinder() {
        let std = Scoring.score(frames: frames { _ in 57.8 }, steps: steps, kind: .matchNote)
        let gen = Scoring.score(frames: frames { _ in 57.8 }, steps: steps, kind: .matchNote, tolerance: .gentle)
        XCTAssertGreaterThan(gen.overall, std.overall + 20)
        XCTAssertGreaterThanOrEqual(gen.overall, 70)
    }

    func testFreeNoteAnyPitch() {
        // Any steady note passes, wherever it is; silence doesn't.
        let s = Scoring.score(frames: frames { _ in 49.1 }, steps: steps, kind: .freeNote, tolerance: .gentle)
        XCTAssertGreaterThanOrEqual(s.overall, 95)
        XCTAssertEqual(Scoring.score(frames: frames { _ in nil }, steps: steps, kind: .freeNote, tolerance: .gentle).overall, 0)
        let patchy = Scoring.score(frames: frames { $0.truncatingRemainder(dividingBy: 0.5) < 0.25 ? 52 : nil },
                                   steps: steps, kind: .freeNote, tolerance: .gentle)
        XCTAssertLessThan(patchy.overall, s.overall)
    }

    func testAttackIgnored() {
        let s = Scoring.score(frames: frames { $0 < 0.2 ? 50 : 57 }, steps: steps, kind: .matchNote)
        XCTAssertEqual(s.overall, 100)
    }

    func testStabilityPenalisesWobble() {
        let steady = Scoring.score(frames: frames { _ in 57.05 }, steps: steps, kind: .holdNote)
        let wobbly = Scoring.score(frames: frames { 57 + 0.3 * sin($0 * 30) }, steps: steps, kind: .holdNote)
        XCTAssertEqual(steady.stability, 100)
        XCTAssertLessThan(wobbly.stability ?? 100, 60)
        XCTAssertGreaterThan(steady.overall, wobbly.overall)
    }

    func testGlideTarget() {
        let g = [ExerciseStep(50, 2, glideTo: 60)]
        XCTAssertEqual(Scoring.target(at: 1, steps: g)?.midi ?? 0, 55, accuracy: 1e-9)
        let s = Scoring.score(frames: stride(from: 0.0, to: 2, by: 0.05).map { PitchFrame(t: $0, midi: 50 + 5 * $0) },
                              steps: g, kind: .slide)
        XCTAssertEqual(s.overall, 100)
    }

    func testStreak() {
        let cal = Calendar(identifier: .gregorian)
        let d0 = cal.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 22))!
        let sameDay = cal.date(byAdding: .hour, value: 1, to: d0)!
        let nextDay = cal.date(byAdding: .hour, value: 4, to: d0)!
        let later = cal.date(byAdding: .day, value: 3, to: d0)!
        XCTAssertEqual(Streak.updated(streak: 3, lastDay: d0, now: sameDay, calendar: cal), 3)
        XCTAssertEqual(Streak.updated(streak: 3, lastDay: d0, now: nextDay, calendar: cal), 4)
        XCTAssertEqual(Streak.updated(streak: 3, lastDay: d0, now: later, calendar: cal), 1)
        XCTAssertEqual(Streak.current(streak: 3, lastDay: d0, now: later, calendar: cal), 0)
        XCTAssertEqual(Streak.updated(streak: 0, lastDay: nil, now: d0, calendar: cal), 1)
    }
}

final class SongTests: XCTestCase {
    func song(_ low: String, _ high: String) -> Song {
        Song(id: "x", title: "T", artist: "A", genre: "pop", key: "C major", low: low, high: high,
             difficulty: 1, verified: false, source: nil)
    }

    let p = VoiceProfile(lowest: 43, highest: 67, tessituraLow: 48, tessituraHigh: 60)

    func testPerfectFitNoTranspose() {
        let f = SongMatcher.fit(song("C3", "A3"), to: p)
        XCTAssertEqual(f.transpose, 0)
        XCTAssertEqual(f.score, 100)
        XCTAssertEqual(f.semitonesOutsideTessitura, 0)
    }

    func testSuggestsTransposeDown() {
        let f = SongMatcher.fit(song("E3", "E4"), to: p) // 52–64, 4 too high
        XCTAssertLessThan(f.transpose, 0)
        XCTAssertTrue(f.reason.contains("down"))
        XCTAssertGreaterThan(f.score, SongMatcher.fit(song("E3", "E4"), to: p, allowTranspose: false).score)
    }

    func testTypicalSongSpanStillScoresHigh() {
        // A 17-semitone melody can't sit inside a 12-semitone comfort zone, but it's a great fit if it's in range.
        let f = SongMatcher.fit(song("A2", "D4"), to: p)
        XCTAssertGreaterThanOrEqual(f.score, 95)
        XCTAssertEqual(f.semitonesOutsideRange, 0)
    }

    func testRankingPrefersFits() {
        let songs = [song("C5", "C6"), song("C3", "A3")]
        let r = SongMatcher.ranked(songs, for: p)
        XCTAssertEqual(r.first?.song.highMidi, 57)
    }

    func testBundledCatalogIsValid() throws {
        // The app's dataset lives outside the package; validate it if present.
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("VoiceFinder/Resources/songs.json")
        guard let data = try? Data(contentsOf: url) else { throw XCTSkip("songs.json not found at \(url.path)") }
        let catalog = try SongCatalog.decode(data)
        XCTAssertEqual(catalog.validate(), [])
        XCTAssertGreaterThan(catalog.songs.count, 30)
        for g in catalog.genres {
            let ids = Set([g.id] + catalog.genres.filter { $0.parent == g.id }.map(\.id))
            XCTAssertFalse(catalog.songs.filter { ids.contains($0.genre) }.isEmpty, "empty genre \(g.id)")
        }
        // Every Latin section has a real choice.
        for g in catalog.genres where g.parent == "latin" {
            XCTAssertGreaterThanOrEqual(catalog.songs.filter { $0.genre == g.id }.count, 40, g.id)
        }
    }

    func testWomansSongAnOctaveDownForALowVoice() {
        let bass = VoiceProfile(lowest: 35, highest: 63, tessituraLow: 40, tessituraHigh: 54)
        let f = SongMatcher.fit(song("A3", "D5"), to: bass) // 57–74: far too high as recorded
        XCTAssertEqual(f.octave, -1)
        XCTAssertGreaterThanOrEqual(f.score, 85)
        XCTAssertTrue(f.reason.contains("an octave down"))
        XCTAssertLessThanOrEqual(f.score, 95) // an octave swap never beats singing it as written
    }

    func testOctaveOnlyWhenNeeded() {
        XCTAssertEqual(SongMatcher.fit(song("C3", "A3"), to: p).octave, 0)
        XCTAssertEqual(SongMatcher.fit(song("E3", "E4"), to: p).octave, 0)
    }
}

final class RankTests: XCTestCase {
    func testTiersAndDivisions() {
        XCTAssertEqual(Rank.forXP(0).title, "Beginner I")
        XCTAssertEqual(Rank.forXP(40).title, "Beginner II")
        XCTAssertEqual(Rank.forXP(99).title, "Beginner III")
        XCTAssertEqual(Rank.forXP(100).title, "Rising Voice I")
        XCTAssertEqual(Rank.forXP(2799).tier, .virtuoso)
        let top = Rank.forXP(9999)
        XCTAssertEqual(top.title, "Vocal Legend")
        XCTAssertNil(top.xpToNext)
        XCTAssertEqual(top.progress, 1)
    }

    func testProgressAndOrdering() {
        let r = Rank.forXP(50) // Beginner: 0–100, divisions every 33.3 XP
        XCTAssertEqual(r.division, 2)
        XCTAssertGreaterThan(r.progress, 0.4)
        XCTAssertLessThan(r.progress, 0.6)
        XCTAssertEqual(r.xpToNext, 17)
        var last = 0
        for xp in stride(from: 0, through: 3000, by: 7) {
            let l = Rank.forXP(xp).level
            XCTAssertGreaterThanOrEqual(l, last); last = l
        }
        XCTAssertEqual(Rank.forXP(-5).title, "Beginner I")
        // Division thresholds match what Rank reports.
        for t in Tier.allCases where t.hasDivisions {
            for d in 1...3 {
                XCTAssertEqual(Rank.forXP(t.divisionXP(d)).division, d, "\(t) \(d)")
                XCTAssertEqual(Rank.forXP(t.divisionXP(d)).tier, t)
            }
        }
    }
}

final class ExpressionTests: XCTestCase {
    /// 60 frames/s like the app.
    func frames(_ secs: Double, _ f: (Double) -> Double?, db: ((Double) -> Float)? = nil) -> [PitchFrame] {
        stride(from: 0.0, to: secs, by: 1 / 60).map { PitchFrame(t: $0, midi: f($0), db: db?($0)) }
    }

    func testVibratoDetected() throws {
        let v = try XCTUnwrap(VocalExpression.vibrato(frames(3) { 57 + 0.4 * sin(2 * .pi * 5.5 * $0) }))
        XCTAssertEqual(v.rate, 5.5, accuracy: 0.6)
        XCTAssertEqual(v.width, 40, accuracy: 10)
        XCTAssertGreaterThan(VocalExpression.vibratoScore(rate: v.rate, width: v.width), 0.9)
    }

    func testStraightAndSlowWobbleAreNotVibrato() {
        let straight = VocalExpression.vibrato(frames(3) { _ in 57.02 })
        XCTAssertLessThan(straight.map { VocalExpression.vibratoScore(rate: $0.rate, width: $0.width) } ?? 0, 0.2)
        let slow = VocalExpression.vibrato(frames(3) { 57 + 0.5 * sin(2 * .pi * 1.2 * $0) })
        XCTAssertLessThan(slow.map { VocalExpression.vibratoScore(rate: $0.rate, width: $0.width) } ?? 0, 0.3)
    }

    func testVibratoExerciseScoring() {
        let steps = [ExerciseStep(57, 1), ExerciseStep(57, 3, style: .vibrato)]
        let good = Scoring.score(frames: frames(4) { $0 < 1 ? 57 : 57 + 0.4 * sin(2 * .pi * 5.5 * $0) },
                                 steps: steps, kind: .vibrato)
        let flat = Scoring.score(frames: frames(4) { _ in 57 }, steps: steps, kind: .vibrato)
        XCTAssertGreaterThanOrEqual(good.overall, 85)
        XCTAssertGreaterThanOrEqual(good.accuracy, 90, "the centre of the wobble is on pitch")
        XCTAssertLessThan(flat.overall, 50)
        XCTAssertEqual(flat.accuracy, 100)
    }

    func testDynamicsScoring() {
        let steps = [ExerciseStep(57, 2, style: .soft), ExerciseStep(57, 2, style: .loud)]
        let good = Scoring.score(frames: frames(4, { _ in 57 }, db: { $0 < 2 ? -38 : -24 }), steps: steps, kind: .dynamics)
        XCTAssertEqual(good.contrastDB ?? 0, 14, accuracy: 0.5)
        XCTAssertEqual(good.overall, 100)
        let same = Scoring.score(frames: frames(4, { _ in 57 }, db: { _ in -30 }), steps: steps, kind: .dynamics)
        XCTAssertEqual(same.dynamics, 0)
        XCTAssertEqual(same.overall, 50)
        // Loud and soft swapped = negative contrast = no dynamics credit.
        let wrong = Scoring.score(frames: frames(4, { _ in 57 }, db: { $0 < 2 ? -24 : -38 }), steps: steps, kind: .dynamics)
        XCTAssertEqual(wrong.dynamics, 0)
    }

    func testStyleSurvivesHoldFactor() {
        let p = VoiceAnalysis.makeProfile(speakingHz: 110, comfortable: 52, lowest: 43, highest: 66)
        let e = ExerciseFactory.make(.init(.dynamics, 2), profile: p)
        XCTAssertEqual(e.steps.map(\.style), [.soft, .loud, .soft])
        XCTAssertEqual(ExerciseFactory.make(.init(.vibrato, 0), profile: p).steps.last?.style, .vibrato)
    }
}
