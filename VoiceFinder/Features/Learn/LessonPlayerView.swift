import SwiftData
import SwiftUI
import VoiceCore

struct LessonPlayerView: View {
    let lesson: Lesson
    let profile: VoiceProfile

    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    @State private var results: [(ExerciseKind, Int)] = []
    @State private var outcome: LessonOutcome?
    @State private var confirmQuit = false
    @State private var exercises: [Exercise] = []
    @State private var suggestBreak = false
    @State private var started = false

    var body: some View {
        VStack(spacing: 0) {
            if let outcome {
                CelebrationView(outcome: outcome, onContinue: { dismiss() }, onRetry: restart, suggestBreak: suggestBreak)
            } else {
                HStack(spacing: 14) {
                    Button { if started { confirmQuit = true } else { dismiss() } } label: {
                        Image(systemName: "xmark").font(.vf(20, .heavy)).foregroundStyle(Color.vfTextDim)
                            .frame(width: 36, height: 36)
                    }
                    ChunkyProgressBar(value: exercises.isEmpty ? 0 : Double(index) / Double(exercises.count))
                }
                .padding(.horizontal, Metrics.gutter).padding(.vertical, 10)

                if !started {
                    intro.transition(.opacity)
                } else if index < exercises.count {
                    ExerciseView(exercise: exercises[index], number: index + 1, of: exercises.count) { score in
                        results.append((exercises[index].kind, score))
                        if index + 1 < exercises.count {
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { index += 1 }
                        } else {
                            finish()
                        }
                    }
                    .id(index)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
        }
        .screenBackground()
        .onAppear {
            if exercises.isEmpty { exercises = lesson.exercises(for: profile) }
            #if DEBUG
            if DebugArgs.has("-skipIntro") { started = true }
            #endif
            PitchEngine.shared.start()
        }
        .onDisappear {
            PitchEngine.shared.cancelReference()
            PitchEngine.shared.stop()
            ProgressStore.syncTheme(ctx) // new tier colours apply once you're back on the path
        }
        .confirmationDialog("Quit this lesson? Progress in it will be lost.", isPresented: $confirmQuit, titleVisibility: .visible) {
            Button("Quit", role: .destructive) { dismiss() }
            Button("Keep going", role: .cancel) {}
        }
    }

    /// Small "what this lesson is for" card before the first exercise.
    private var intro: some View {
        let unit = Curriculum.unit(of: lesson.id)
        let minutes = max(1, Int((exercises.reduce(0) { $0 + $1.totalDuration * 2 + 4 } / 60).rounded()))
        return VStack(alignment: .leading, spacing: 18) {
            Spacer()
            if let unit {
                Text("Unit \(unit.id) · \(unit.title)").font(.vf(14, .heavy)).textCase(.uppercase).tracking(1)
                    .foregroundStyle(Color.vfBlueLight)
            }
            Text(lesson.title).font(.vf(34, .heavy)).foregroundStyle(.white)
            Card(fill: .vfBlueDeep) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Goal", systemImage: "scope").font(.vf(13, .heavy)).textCase(.uppercase).tracking(1)
                        .foregroundStyle(Color.vfGold)
                    Text(lesson.goal).font(.vf(18, .bold)).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                Pill(text: "\(exercises.count) exercises", icon: "list.bullet")
                Pill(text: "~\(minutes) min", icon: "clock")
                Pill(text: "Pass \(lesson.passThreshold)+", icon: "flag.checkered", color: .vfGold)
            }
            if lesson.level == .starter {
                Text("Starter lesson: close counts, and an octave up or down is fine.")
                    .font(.vf(14, .semibold)).foregroundStyle(Color.vfTextDim)
            }
            Spacer()
            Spacer()
            Button("Start") {
                Haptics.tap()
                SoundFX.play(.start)
                withAnimation(.easeInOut(duration: 0.25)) { started = true }
            }
            .buttonStyle(.chunky)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 12)
    }

    private func finish() {
        outcome = ProgressStore.record(lesson: lesson, results: results, ctx)
        suggestBreak = PracticeSession.shared.lessonFinished()
        if outcome?.passed == true { Haptics.success() } else { Haptics.warning() }
    }

    private func restart() {
        started = true
        outcome = nil
        results = []
        index = 0
    }
}
