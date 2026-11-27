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

    var body: some View {
        VStack(spacing: 0) {
            if let outcome {
                CelebrationView(outcome: outcome, onContinue: { dismiss() }, onRetry: restart, suggestBreak: suggestBreak)
            } else {
                HStack(spacing: 14) {
                    Button { confirmQuit = true } label: {
                        Image(systemName: "xmark").font(.vf(20, .heavy)).foregroundStyle(Color.vfTextDim)
                            .frame(width: 36, height: 36)
                    }
                    ChunkyProgressBar(value: exercises.isEmpty ? 0 : Double(index) / Double(exercises.count))
                }
                .padding(.horizontal, Metrics.gutter).padding(.vertical, 10)

                if index < exercises.count {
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
            PitchEngine.shared.start()
        }
        .onDisappear {
            PitchEngine.shared.cancelReference()
            PitchEngine.shared.stop()
        }
        .confirmationDialog("Quit this lesson? Progress in it will be lost.", isPresented: $confirmQuit, titleVisibility: .visible) {
            Button("Quit", role: .destructive) { dismiss() }
            Button("Keep going", role: .cancel) {}
        }
    }

    private func finish() {
        outcome = ProgressStore.record(lesson: lesson, results: results, ctx)
        suggestBreak = PracticeSession.shared.lessonFinished()
        if outcome?.passed == true { Haptics.success() } else { Haptics.warning() }
    }

    private func restart() {
        outcome = nil
        results = []
        index = 0
    }
}
