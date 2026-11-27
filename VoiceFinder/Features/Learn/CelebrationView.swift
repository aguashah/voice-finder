import SwiftUI
import VoiceCore

struct CelebrationView: View {
    let outcome: LessonOutcome
    let onContinue: () -> Void
    let onRetry: () -> Void

    @State private var shownScore = 0
    @State private var pop = false

    var body: some View {
        ZStack {
            VStack(spacing: 26) {
                Spacer()
                HeroIcon(symbol: outcome.passed ? (outcome.lesson.isCheckpoint ? "trophy.fill" : "star.fill") : "arrow.clockwise",
                         color: outcome.passed ? .vfGold : .vfBlue, size: 110)
                    .scaleEffect(pop ? 1 : 0.4)

                VStack(spacing: 8) {
                    Text(outcome.passed ? "Lesson complete!" : "Almost there")
                        .font(.vf(34, .heavy)).foregroundStyle(.white)
                    Text(outcome.passed
                         ? (outcome.isNewBest ? "New personal best." : "Your voice is getting stronger.")
                         : "Score \(outcome.lesson.passThreshold)+ to unlock the next lesson.")
                        .font(.vf(17, .semibold)).foregroundStyle(Color.vfTextDim)
                }

                HStack(spacing: 12) {
                    tile("Score", "\(shownScore)", .vfBlue, "target")
                    tile("XP", "+\(outcome.xpGained)", .vfGold, "bolt.fill")
                    tile("Streak", "\(outcome.streakAfter)", .vfOrange, "flame.fill")
                }
                .padding(.horizontal, Metrics.gutter)

                if outcome.streakAfter > outcome.streakBefore && outcome.streakAfter > 1 {
                    Text("🔥 \(outcome.streakAfter)-day streak!").font(.vf(18, .heavy)).foregroundStyle(Color.vfOrange)
                }
                Spacer()
                VStack(spacing: 10) {
                    if !outcome.passed {
                        Button("Try again", action: onRetry).buttonStyle(.chunky)
                    }
                    Button("Continue", action: onContinue).buttonStyle(.chunky(outcome.passed ? .primary : .secondary))
                }
                .padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
            }
            if outcome.passed { ConfettiView() }
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { pop = true }
            withAnimation(.easeOut(duration: 0.9).delay(0.2)) { shownScore = outcome.average }
        }
    }

    private func tile(_ title: String, _ value: String, _ color: Color, _ icon: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.vf(12, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(.black.opacity(0.7))
            HStack(spacing: 4) {
                Image(systemName: icon).font(.vf(18, .heavy))
                Text(value).font(.vf(24, .heavy)).contentTransition(.numericText())
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.vfBackground))
            .padding(.horizontal, 3).padding(.bottom, 3)
        }
        .padding(.top, 6)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(color))
    }
}
